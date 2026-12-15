package pl.mostudio.kasa.data

import kotlin.math.roundToInt

data class Amount(val label: String, val value: Grosze)
data class VatRow(val vat: Vat, val gross: Grosze, val tax: Grosze)

/**
 * Ceny w danej chwili: karta klienta + aktywne promocje.
 * Na pozycję działa cena z kartą oraz jedna (najkorzystniejsza) promocja.
 */
class PriceContext(val loyalty: Boolean, promotions: List<Promotion>, val now: Long) {
    private val active = promotions.filter { it.isActive(now, loyalty) }

    fun discounts(line: Line): List<Pair<String, Grosze>> {
        val p = line.product
        val regular = line.regularTotal
        if (line.rewardId != null) {
            return listOf((if (line.rewardId == Loyalty.STAMP_REWARD_ID) "Gratis za pieczątki" else "Nagroda za punkty — gratis") to regular)
        }

        val list = mutableListOf<Pair<String, Grosze>>()
        var unit = p.price
        if (loyalty && p.loyaltyPrice != null && p.loyaltyPrice < p.price) {
            val d = regular - line.valueFor(p.loyaltyPrice)
            if (d > 0) list += "Cena z kartą" to d
            unit = p.loyaltyPrice
        }
        val base = regular - list.sumOf { it.second }

        line.shortDate?.let { sd ->
            list += "Krótka data −${sd.percent}%" to base * sd.percent / 100
            return list
        }

        val candidates = mutableListOf<Pair<String, Grosze>>()
        if (p.promo == Promo.SecondHalfPrice && !line.isWeighed && line.quantity >= 2) {
            candidates += Promo.SecondHalfPrice.label to (line.quantity / 2) * (unit / 2)
        }
        active.filter { it.appliesTo(p) }.forEach { promo ->
            when (promo.kind) {
                PromoKind.Percent -> candidates += promo.name to base * promo.percent / 100
                PromoKind.MultiBuy -> if (!line.isWeighed && promo.buy > promo.pay && promo.pay > 0 && line.quantity >= promo.buy) {
                    candidates += promo.name to (line.quantity / promo.buy) * (promo.buy - promo.pay) * unit
                }
                PromoKind.SecondHalf -> if (!line.isWeighed && line.quantity >= 2) {
                    candidates += promo.name to (line.quantity / 2) * (unit / 2)
                }
                PromoKind.Bundle, PromoKind.Threshold -> Unit // liczone dla całego koszyka
            }
        }
        candidates.filter { it.second > 0 }.maxByOrNull { it.second }?.let { (label, value) ->
            list += label to minOf(value, base)
        }
        manualDiscount(line, regular - list.sumOf { it.second })?.let { list += it }
        return list
    }

    /** Rabat ręczny kasjera na pozycję (liczony od ceny po innych rabatach). */
    private fun manualDiscount(line: Line, left: Grosze): Pair<String, Grosze>? {
        if (left <= 0) return null
        val value = when {
            line.manualPercent > 0 -> left * line.manualPercent / 100
            line.manualAmount > 0 -> minOf(line.manualAmount, left)
            else -> return null
        }
        val label = (if (line.manualPercent > 0) "Rabat ${line.manualPercent}%" else "Rabat") +
            (if (line.manualReason.isNotBlank()) " (${line.manualReason})" else "")
        return if (value > 0) label to value else null
    }

    /** Progi: „−X zł przy zakupach od Y zł” (od wartości po rabatach na pozycjach i zestawach). Działa najlepszy próg. */
    fun threshold(base: Grosze): Amount? =
        active.filter { it.kind == PromoKind.Threshold && it.minBasket > 0 && base >= it.minBasket }
            .maxByOrNull { it.bundleDiscount }?.let { Amount(it.name, minOf(it.bundleDiscount, base)) }

    fun total(line: Line): Grosze = line.regularTotal - discounts(line).sumOf { it.second }

    /** Zestawy: za każdy komplet produktów z promocji taniej o stałą kwotę. */
    fun bundles(lines: List<Line>): List<Amount> =
        active.filter { it.kind == PromoKind.Bundle && it.productCodes.distinct().size >= 2 && it.bundleDiscount > 0 }
            .mapNotNull { b ->
                val sets = b.productCodes.distinct().minOf { code ->
                    lines.filter { it.product.code == code && !it.isWeighed && !it.isSpecial }.sumOf { it.quantity }
                }
                if (sets > 0) Amount(b.name, sets * b.bundleDiscount) else null
            }
}

data class Totals(
    /** Produkty bez rabatów. */
    val regular: Grosze,
    /** Ceny z kartą, promocje, krótka data i nagrody na pozycjach. */
    val lineDiscount: Grosze,
    val bundles: List<Amount>,
    /** Naliczone kupony (wartość 0 = warunek kuponu niespełniony). */
    val coupons: List<Amount>,
    /** Nagrody kwotowe za punkty. */
    val rewards: List<Amount>,
    /** Doliczona kaucja za opakowania. */
    val deposits: Grosze,
    /** Wykorzystana kwota z każdego bonu. */
    val vouchers: List<Amount>,
    /** Część bonów ponad wartość zakupów — wydawana jako nowy bon. */
    val voucherRemainder: Grosze,
    val giftCards: List<Amount>,
    /** Zaokrąglenie na cel charytatywny. */
    val donation: Grosze,
    val vat: List<VatRow>,
) {
    val couponDiscount: Grosze get() = coupons.sumOf { it.value }
    val globalDiscount: Grosze get() = bundles.sumOf { it.value } + couponDiscount + rewards.sumOf { it.value }
    val discount: Grosze get() = lineDiscount + globalDiscount
    val productsTotal: Grosze get() = regular - discount
    val voucherTotal: Grosze get() = vouchers.sumOf { it.value }
    val giftCardTotal: Grosze get() = giftCards.sumOf { it.value }
    val beforeDonation: Grosze get() = productsTotal + deposits - voucherTotal - giftCardTotal
    val toPay: Grosze get() = beforeDonation + donation
}

/** Ile dorzucić, żeby zaokrąglić kwotę w górę do pełnych złotych (przy pełnej kwocie: +1 zł). */
fun roundUpDonation(amount: Grosze): Grosze = if (amount <= 0) 0 else (100 - amount % 100).let { if (it == 0) 100 else it }

fun computeTotals(
    lines: List<Line>,
    ctx: PriceContext,
    coupons: List<Coupon>,
    rewards: List<Reward>,
    vouchers: List<Voucher>,
    giftCards: List<GiftCard>,
    roundUp: Boolean,
): Totals {
    val regular = lines.sumOf { it.regularTotal }
    val lineTotals = lines.map { ctx.total(it) }
    val afterLines = lineTotals.sum()

    var left = afterLines
    val bundleAmounts = ctx.bundles(lines).map { b ->
        val d = minOf(b.value, left).coerceAtLeast(0)
        left -= d
        Amount(b.label, d)
    }
    val thresholdAmounts = listOfNotNull(ctx.threshold(left)).map { t ->
        val d = minOf(t.value, left).coerceAtLeast(0)
        left -= d
        Amount(t.label, d)
    }
    val couponBase = left
    val couponAmounts = coupons.map { c ->
        val d = minOf(c.discountFor(couponBase), left).coerceAtLeast(0)
        left -= d
        Amount(c.name, d)
    }
    val rewardAmounts = rewards.filter { it.amount > 0 }.map { r ->
        val d = minOf(r.amount, left).coerceAtLeast(0)
        left -= d
        Amount("Nagroda: ${r.name}", d)
    }
    val globalDiscount = afterLines - left
    val deposits = lines.sumOf { it.depositTotal }

    var remaining = left + deposits
    val voucherAmounts = vouchers.map { v ->
        val used = minOf(v.amount, remaining).coerceAtLeast(0)
        remaining -= used
        Amount("Bon kaucyjny nr ${v.number}", used)
    }
    val voucherRemainder = vouchers.sumOf { it.amount } - voucherAmounts.sumOf { it.value }
    val giftAmounts = giftCards.map { g ->
        val used = minOf(g.balance, remaining).coerceAtLeast(0)
        remaining -= used
        Amount("Karta podarunkowa nr ${g.number}", used)
    }
    val donation = if (roundUp) roundUpDonation(remaining) else 0

    // VAT od wartości po rabatach; rabaty na cały koszyk rozkładamy proporcjonalnie na stawki (co do grosza).
    val byRate = lines.indices.groupBy { lines[it].product.vat }.toSortedMap()
    val rateGross = byRate.values.map { idx -> idx.sumOf { lineTotals[it] } }
    val rateShares = splitProportionally(globalDiscount, rateGross)
    val vat = byRate.keys.mapIndexed { i, rate ->
        val gross = rateGross[i] - rateShares[i]
        VatRow(rate, gross, (gross * rate.percent / (100.0 + rate.percent)).roundToInt())
    }
    return Totals(regular, regular - afterLines, bundleAmounts + thresholdAmounts, couponAmounts, rewardAmounts, deposits,
        voucherAmounts, voucherRemainder, giftAmounts, donation, vat)
}

/** Ile faktycznie zapłacono za każdą pozycję (po rabatach i proporcjonalnym udziale rabatów na koszyk) — do zwrotów. */
fun paidShares(lines: List<Line>, ctx: PriceContext, globalDiscount: Grosze): List<Grosze> {
    val totals = lines.map { ctx.total(it) }
    val shares = splitProportionally(globalDiscount, totals)
    return totals.mapIndexed { i, t -> t - shares[i] }
}

/**
 * Dzieli [total] proporcjonalnie do [weights] tak, żeby części sumowały się dokładnie do [total]
 * (grosze z zaokrągleń trafiają do pozycji z największą resztą).
 */
fun splitProportionally(total: Grosze, weights: List<Grosze>): List<Grosze> {
    val sum = weights.sumOf { it.toLong() }
    if (total == 0 || sum <= 0) return weights.map { 0 }
    val result = weights.map { (total.toLong() * it / sum).toInt() }.toMutableList()
    var left = total - result.sum()
    val order = weights.indices.sortedByDescending { (total.toLong() * weights[it]) % sum }
    var i = 0
    while (left > 0 && order.isNotEmpty()) {
        result[order[i % order.size]]++
        left--
        i++
    }
    return result
}
