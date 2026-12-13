package pl.mostudio.kasa.data

import kotlin.math.roundToInt

data class Amount(val label: String, val value: Grosze)
data class VatRow(val vat: Vat, val gross: Grosze, val tax: Grosze)

data class Totals(
    /** Produkty bez rabatów. */
    val regular: Grosze,
    /** Ceny z kartą i promocje na pozycjach. */
    val lineDiscount: Grosze,
    /** Naliczone kupony (wartość 0 = warunek kuponu niespełniony). */
    val coupons: List<Amount>,
    /** Doliczona kaucja za opakowania. */
    val deposits: Grosze,
    /** Wykorzystana kwota z każdego bonu. */
    val vouchers: List<Amount>,
    /** Część bonów ponad wartość zakupów — wydawana jako nowy bon. */
    val voucherRemainder: Grosze,
    val vat: List<VatRow>,
) {
    val couponDiscount: Grosze get() = coupons.sumOf { it.value }
    val discount: Grosze get() = lineDiscount + couponDiscount
    val productsTotal: Grosze get() = regular - discount
    val voucherTotal: Grosze get() = vouchers.sumOf { it.value }
    val toPay: Grosze get() = productsTotal + deposits - voucherTotal
}

fun computeTotals(lines: List<Line>, loyalty: Boolean, coupons: List<Coupon>, vouchers: List<Voucher>): Totals {
    val regular = lines.sumOf { it.regularTotal }
    val lineDiscount = lines.sumOf { l -> l.discounts(loyalty).sumOf { it.second } }
    val afterLines = regular - lineDiscount

    var left = afterLines
    val couponAmounts = coupons.map { c ->
        val d = minOf(c.discountFor(afterLines), left).coerceAtLeast(0)
        left -= d
        Amount(c.name, d)
    }
    val couponTotal = couponAmounts.sumOf { it.value }
    val deposits = lines.sumOf { it.depositTotal }

    var remaining = afterLines - couponTotal + deposits
    val voucherAmounts = vouchers.map { v ->
        val used = minOf(v.amount, remaining).coerceAtLeast(0)
        remaining -= used
        Amount("Bon kaucyjny nr ${v.number}", used)
    }
    val remainder = vouchers.sumOf { it.amount } - voucherAmounts.sumOf { it.value }

    // VAT liczymy od wartości po rabatach; kupony rozkładamy proporcjonalnie na stawki.
    val vat = lines.groupBy { it.product.vat }.toSortedMap().map { (rate, ls) ->
        val gross0 = ls.sumOf { it.total(loyalty) }
        val share = if (afterLines > 0) (couponTotal.toLong() * gross0 / afterLines).toInt() else 0
        val gross = gross0 - share
        VatRow(rate, gross, (gross * rate.percent / (100.0 + rate.percent)).roundToInt())
    }
    return Totals(regular, lineDiscount, couponAmounts, deposits, voucherAmounts, remainder, vat)
}

/** Ile faktycznie zapłacono za każdą pozycję (po rabatach i proporcjonalnym udziale kuponów) — do zwrotów. */
fun paidShares(lines: List<Line>, loyalty: Boolean, couponTotal: Grosze): List<Grosze> {
    val afterLines = lines.sumOf { it.total(loyalty) }
    return lines.map { l ->
        val t = l.total(loyalty)
        t - if (afterLines > 0) (couponTotal.toLong() * t / afterLines).toInt() else 0
    }
}
