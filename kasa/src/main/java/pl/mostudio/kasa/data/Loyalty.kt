package pl.mostudio.kasa.data

import org.json.JSONObject
import java.io.File
import java.util.Calendar
import kotlin.math.roundToInt
import kotlin.random.Random

/** Poziom karty klienta — liczony z zakupów z ostatnich 90 dni. */
enum class Tier(val label: String, val from: Grosze, val multiplier: Double) {
    Bronze("Brąz", 0, 1.0),
    Silver("Srebro", 200_00, 1.5),
    Gold("Złoto", 500_00, 2.0),
}

/** Lojalność: poziomy, punkty (także podwójne dni), urodziny i pieczątki. */
object Loyalty {
    const val TIER_DAYS = 90

    fun validBirthday(s: String): Boolean {
        val m = Regex("""(\d{2})-(\d{2})""").matchEntire(s) ?: return false
        val month = m.groupValues[1].toInt()
        val day = m.groupValues[2].toInt()
        val max = intArrayOf(31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31)
        return month in 1..12 && day in 1..max[month - 1]
    }

    /** Ile klient wydał w ostatnich 90 dniach (bez zakupów demo). */
    fun spentRecently(phone: String, sales: List<SaleRecord>, now: Long): Grosze {
        val from = Dates.addDays(now, -TIER_DAYS)
        return sales.filter { it.customer == phone && !it.demo && it.timestamp >= from }.sumOf { it.toPay }
    }

    fun tierFor(spent: Grosze): Tier = Tier.entries.last { spent >= it.from }

    /** Ile brakuje do następnego poziomu (null = najwyższy). */
    fun toNextTier(spent: Grosze): Pair<Tier, Grosze>? =
        Tier.entries.firstOrNull { it.from > spent }?.let { it to (it.from - spent) }

    /** Dzień tygodnia 1 = poniedziałek … 7 = niedziela. */
    fun weekday(now: Long): Int {
        val d = Calendar.getInstance().apply { timeInMillis = now }.get(Calendar.DAY_OF_WEEK)
        return if (d == Calendar.SUNDAY) 7 else d - 1
    }

    /** Punkty za zakupy: złotówki × punkty za złotówkę × poziom karty × (2 w podwójne dni). */
    fun points(productsTotal: Grosze, perZloty: Int, tier: Tier?, doubleDay: Boolean): Int {
        val base = (productsTotal / 100).coerceAtLeast(0) * perZloty
        val m = (tier?.multiplier ?: 1.0) * (if (doubleDay) 2.0 else 1.0)
        return (base * m).roundToInt()
    }

    /** Czy dziś (± 3 dni) są urodziny „MM-dd” i rabat w tym roku jest jeszcze niewykorzystany. */
    fun birthdayActive(c: Customer, now: Long): Boolean {
        val b = c.birthday ?: return false
        if (!validBirthday(b)) return false
        val cal = Calendar.getInstance().apply { timeInMillis = now }
        val year = cal.get(Calendar.YEAR)
        if (c.birthdayUsedYear == year) return false
        val month = b.substring(0, 2).toInt() - 1
        val day = b.substring(3, 5).toInt()
        val bd = Calendar.getInstance().apply {
            timeInMillis = Dates.startOfDay(now)
            set(Calendar.MONTH, month)
            set(Calendar.DAY_OF_MONTH, minOf(day, getActualMaximum(Calendar.DAY_OF_MONTH)))
        }
        val diff = (Dates.startOfDay(now) - bd.timeInMillis) / 86_400_000L
        return diff in -3..3
    }

    fun birthdayCoupon(percent: Int) = Coupon(BIRTHDAY_CODE, "Urodzinowy rabat −$percent%", percent = percent, loyaltyOnly = true)

    /** Pieczątki za zakupy: sztuki produktów z kategorii (bez gratisów). */
    fun stampsEarned(lines: List<Line>, category: String): Int =
        if (category.isBlank()) 0
        else lines.filter { it.product.category.equals(category, ignoreCase = true) && it.rewardId == null && !it.isWeighed }
            .sumOf { it.quantity }

    /** Produkt gratis za pieczątki: najtańszy z kategorii, który jest na stanie. */
    fun stampReward(products: List<Product>, category: String): Product? =
        products.filter { it.category.equals(category, ignoreCase = true) && !it.isWeighed && !it.withdrawn && !it.isBag }
            .minByOrNull { it.price }

    const val BIRTHDAY_CODE = "URODZINY"
    const val STAMP_REWARD_ID = "stamps"
}

/**
 * Kupony wydane przez kasę: ze zdrapki, imienne (z panelu, dla jednego klienta), urodzinowe
 * i kody rabatowe do wpisania (np. „LATO10”, wielokrotne).
 */
data class IssuedCoupon(
    val code: String,
    val name: String,
    val percent: Int = 0,
    val amount: Grosze = 0,
    val minBasket: Grosze = 0,
    /** "scratch", "named", "promo" */
    val source: String,
    val createdAt: Long,
    val createdBy: String = "",
    /** Kupon tylko dla tego numeru karty. */
    val phone: String? = null,
    /** Ostatni dzień ważności „rrrr-mm-dd”. */
    val validTo: String? = null,
    /** Ile razy można użyć (0 = bez limitu). Kupony ze zdrapki i imienne: 1. */
    val maxUses: Int = 1,
    val uses: Int = 0,
    val usedInSales: List<Int> = emptyList(),
    val active: Boolean = true,
) {
    fun toCoupon() = Coupon(code, name, percent = percent, amount = amount, minBasket = minBasket, loyaltyOnly = phone != null)

    val usedUp: Boolean get() = maxUses in 1..uses

    /** Powód, dla którego nie można użyć kuponu (null = można). */
    fun problem(now: Long, phone: String?): String? = when {
        !active -> "Kupon jest wyłączony"
        usedUp -> "Kupon był już wykorzystany"
        validTo != null && Dates.dayKey(now) > validTo -> "Kupon stracił ważność ($validTo)"
        this.phone != null && this.phone != phone -> "Ten kupon jest na inną kartę klienta"
        else -> null
    }
}

class CouponStore(file: File) : ListStore<IssuedCoupon>(file) {
    init { load() }

    override fun encode(item: IssuedCoupon) = JSONObject().apply {
        put("code", item.code); put("name", item.name); put("percent", item.percent); put("amount", item.amount)
        put("minBasket", item.minBasket); put("source", item.source); put("createdAt", item.createdAt)
        put("createdBy", item.createdBy); put("phone", item.phone ?: JSONObject.NULL); put("validTo", item.validTo ?: JSONObject.NULL)
        put("maxUses", item.maxUses); put("uses", item.uses); put("usedInSales", org.json.JSONArray(item.usedInSales))
        put("active", item.active)
    }

    override fun decode(o: JSONObject) = IssuedCoupon(
        code = o.getString("code"), name = o.getString("name"), percent = o.optInt("percent"), amount = o.optInt("amount"),
        minBasket = o.optInt("minBasket"), source = o.optString("source"), createdAt = o.optLong("createdAt"),
        createdBy = o.optString("createdBy"), phone = o.stringOrNull("phone"), validTo = o.stringOrNull("validTo"),
        maxUses = o.optInt("maxUses", 1), uses = o.optInt("uses"),
        usedInSales = o.optJSONArray("usedInSales")?.let { a -> (0 until a.length()).map { a.getInt(it) } } ?: emptyList(),
        active = o.optBoolean("active", true),
    )

    /** Kupon po kodzie kreskowym albo wpisanym kodzie (wielkość liter bez znaczenia). */
    fun find(code: String): IssuedCoupon? {
        val c = code.trim()
        return items.firstOrNull { it.code.equals(c, ignoreCase = true) }
    }

    fun forCustomer(phone: String, now: Long): List<IssuedCoupon> =
        items.filter { it.phone == phone && it.problem(now, phone) == null }

    private fun newBarcode(): String {
        while (true) {
            val c = Barcodes.ean13("28" + (1..10).map { Random.nextInt(10) }.joinToString(""))
            // 2800000000xx to stałe kupony sklepu
            if (!c.startsWith("28000000000") && find(c) == null) return c
        }
    }

    fun issue(name: String, percent: Int, amount: Grosze, minBasket: Grosze, source: String, now: Long, by: String,
              phone: String? = null, validDays: Int = 30): IssuedCoupon {
        val c = IssuedCoupon(newBarcode(), name, percent, amount, minBasket, source, now, by, phone,
            Dates.dayKey(Dates.addDays(now, validDays)))
        items += c
        save()
        return c
    }

    /** Kod rabatowy do wpisania na kasie (np. „LATO10”). Zwraca błąd albo null. */
    fun addPromoCode(text: String, name: String, percent: Int, amount: Grosze, minBasket: Grosze, validTo: String?,
                     maxUses: Int, now: Long, by: String): String? {
        val code = text.trim().uppercase()
        when {
            !Regex("[A-Z0-9]{3,16}").matches(code) -> return "Kod: 3–16 liter A–Z i cyfr, bez spacji"
            code.all { it.isDigit() } -> return "Kod musi mieć choć jedną literę (same cyfry to kody kreskowe)"
            find(code) != null -> return "Taki kod już istnieje"
            percent !in 0..90 || (percent == 0 && amount <= 0) -> return "Podaj rabat w % (1–90) albo kwotę"
            validTo != null && Dates.parseDay(validTo) == null -> return "Nieprawidłowa data ważności"
            maxUses < 0 -> return "Limit użyć nie może być ujemny"
        }
        items += IssuedCoupon(code, name.ifBlank { "Kod $code" }, percent, if (percent > 0) 0 else amount, minBasket, "promo",
            now, by, null, validTo, maxUses)
        save()
        return null
    }

    fun markUsed(codes: Collection<String>, sale: Int) {
        var changed = false
        codes.forEach { code ->
            val i = items.indexOfFirst { it.code.equals(code, ignoreCase = true) }
            if (i >= 0) {
                items[i] = items[i].copy(uses = items[i].uses + 1, usedInSales = items[i].usedInSales + sale)
                changed = true
            }
        }
        if (changed) save()
    }

    fun setActive(code: String, active: Boolean): Boolean {
        val i = items.indexOfFirst { it.code == code }
        if (i < 0) return false
        items[i] = items[i].copy(active = active)
        save()
        return true
    }

    fun delete(code: String): Boolean = items.removeAll { it.code == code }.also { if (it) save() }
}

/** Zdrapka po zakupach: nagroda losowana raz na paragon (ten sam paragon = ta sama nagroda). */
object ScratchCard {
    data class Prize(val name: String, val percent: Int = 0, val amount: Grosze = 0, val minBasket: Grosze = 0) {
        val wins: Boolean get() = percent > 0 || amount > 0
    }

    val PRIZES = listOf(
        Prize("−5% na następne zakupy", percent = 5) to 30,
        Prize("−3 zł przy zakupach od 30 zł", amount = 300, minBasket = 3000) to 25,
        Prize("−10% na następne zakupy", percent = 10) to 8,
        Prize("−10 zł przy zakupach od 80 zł", amount = 1000, minBasket = 8000) to 7,
        Prize("Tym razem bez nagrody — dziękujemy za zakupy") to 30,
    )

    fun draw(seed: Long): Prize {
        val total = PRIZES.sumOf { it.second }
        var r = Random(seed).nextInt(total)
        for ((p, w) in PRIZES) {
            if (r < w) return p
            r -= w
        }
        return PRIZES.last().first
    }
}

/** Losowanie w loterii paragonowej (zapis w panelu). */
data class LotteryDraw(val id: Int, val time: Long, val from: String, val to: String, val saleNumber: Int, val ticket: String, val who: String, val tickets: Int)

class LotteryStore(file: File) : ListStore<LotteryDraw>(file) {
    init { load() }

    override fun encode(item: LotteryDraw) = JSONObject().put("id", item.id).put("time", item.time).put("from", item.from)
        .put("to", item.to).put("saleNumber", item.saleNumber).put("ticket", item.ticket).put("who", item.who).put("tickets", item.tickets)

    override fun decode(o: JSONObject) = LotteryDraw(o.getInt("id"), o.getLong("time"), o.optString("from"), o.optString("to"),
        o.getInt("saleNumber"), o.optString("ticket"), o.optString("who"), o.optInt("tickets"))

    /** Losuje jeden paragon z losem w dniach od–do (włącznie). Zwraca wynik albo błąd. */
    fun draw(sales: List<SaleRecord>, from: String, to: String, who: String, now: Long, random: Random = Random.Default): Result<LotteryDraw> {
        val tickets = sales.filter { it.lottery.isNotBlank() && !it.demo && Dates.dayKey(it.timestamp) in from..to }
        if (tickets.isEmpty()) return Result.failure(IllegalStateException("W tych dniach nie ma paragonów z losem"))
        val winner = tickets[random.nextInt(tickets.size)]
        val d = LotteryDraw((items.maxOfOrNull { it.id } ?: 0) + 1, now, from, to, winner.number, winner.lottery, who, tickets.size)
        items += d
        save()
        return Result.success(d)
    }
}
