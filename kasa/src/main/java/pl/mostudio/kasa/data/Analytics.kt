package pl.mostudio.kasa.data

import java.util.Calendar
import kotlin.math.roundToInt

/** Raporty dla panelu. Wszystkie liczą tylko prawdziwą sprzedaż (bez trybu demo i szkoleniowego). */
object Analytics {

    private fun real(sales: List<SaleRecord>) = sales.filter { !it.demo && !it.training }

    data class Kpi(val revenue: Grosze, val count: Int, val avgBasket: Grosze, val itemsPerBasket: Double)

    private fun kpi(list: List<SaleRecord>): Kpi {
        val revenue = list.sumOf { it.toPay }
        val items = list.sumOf { s -> s.items.sumOf { if (it.isWeighed) 1.0 else it.amount } }
        return Kpi(revenue, list.size, if (list.isEmpty()) 0 else revenue / list.size, if (list.isEmpty()) 0.0 else items / list.size)
    }

    data class WeekCompare(val thisWeek: Kpi, val lastWeek: Kpi, val days: Int) {
        fun change(now: Int, before: Int): Double? = if (before == 0) null else (now - before) * 100.0 / before
        val revenueChange: Double? get() = change(thisWeek.revenue, lastWeek.revenue)
        val countChange: Double? get() = change(thisWeek.count, lastWeek.count)
        val avgChange: Double? get() = change(thisWeek.avgBasket, lastWeek.avgBasket)
    }

    /** Ten tydzień (od poniedziałku do teraz) i ten sam odcinek poprzedniego tygodnia. */
    fun weekCompare(sales: List<SaleRecord>, now: Long): WeekCompare {
        val start = startOfWeek(now)
        val elapsed = now - start
        val prevStart = Dates.addDays(start, -7)
        val r = real(sales)
        val days = ((elapsed / 86_400_000L) + 1).toInt()
        return WeekCompare(
            kpi(r.filter { it.timestamp in start..now }),
            kpi(r.filter { it.timestamp >= prevStart && it.timestamp <= prevStart + elapsed }),
            days,
        )
    }

    fun startOfWeek(t: Long): Long {
        val day = Dates.startOfDay(t)
        return Dates.addDays(day, -(Loyalty.weekday(t) - 1))
    }

    /** Mapa ciepła: [dzień tygodnia 0 = pn][godzina] = liczba transakcji z ostatnich [weeks] tygodni. */
    fun heatmap(sales: List<SaleRecord>, now: Long, weeks: Int = 4): List<List<Int>> {
        val from = Dates.addDays(Dates.startOfDay(now), -7 * weeks + 1)
        val grid = Array(7) { IntArray(24) }
        real(sales).filter { it.timestamp >= from }.forEach {
            grid[Loyalty.weekday(it.timestamp) - 1][Dates.hour(it.timestamp)]++
        }
        return grid.map { it.toList() }
    }

    data class CategoryRow(val category: String, val revenue: Grosze, val items: Double, val share: Double)

    /** Sprzedaż według kategorii (kategoria z obecnej listy produktów; nieznane = „Inne”). */
    fun byCategory(sales: List<SaleRecord>, products: List<Product>, from: Long, to: Long): List<CategoryRow> {
        val cat = products.associate { it.code to it.category.ifBlank { "Inne" } }
        val rows = real(sales).filter { it.timestamp in from until to }.flatMap { it.items }
            .groupBy { cat[it.code] ?: "Inne" }
            .map { (c, items) -> c to (items.sumOf { it.paid } to items.sumOf { if (it.isWeighed) 1.0 else it.amount }) }
        val total = rows.sumOf { it.second.first }.coerceAtLeast(1)
        return rows.map { (c, v) -> CategoryRow(c, v.first, v.second, v.first * 100.0 / total) }.sortedByDescending { it.revenue }
    }

    data class DayBasket(val day: String, val count: Int, val avgBasket: Grosze, val itemsPerBasket: Double)

    /** Średni koszyk i liczba pozycji dzień po dniu (ostatnie [days] dni, także dni bez sprzedaży). */
    fun basketTrend(sales: List<SaleRecord>, now: Long, days: Int = 30): List<DayBasket> {
        val byDay = real(sales).groupBy { Dates.dayKey(it.timestamp) }
        return (days - 1 downTo 0).map { back ->
            val day = Dates.dayKey(Dates.addDays(now, -back))
            val k = kpi(byDay[day] ?: emptyList())
            DayBasket(day, k.count, k.avgBasket, k.itemsPerBasket)
        }
    }

    data class MarginRow(val code: String, val name: String, val revenue: Grosze, val cost: Grosze?, val margin: Grosze?, val percent: Double?)

    /** Marża na produktach: przychód minus koszt zakupu (cena zakupu z karty produktu × sprzedana ilość). */
    fun margin(sales: List<SaleRecord>, products: List<Product>, from: Long, to: Long): List<MarginRow> {
        val byCode = products.associateBy { it.code }
        return real(sales).filter { it.timestamp in from until to }.flatMap { it.items }.groupBy { it.code }
            .map { (code, items) ->
                val revenue = items.sumOf { it.paid }
                val purchase = byCode[code]?.purchasePrice
                val cost = purchase?.let { (it * items.sumOf { i -> i.amount }).roundToInt() }
                val margin = cost?.let { revenue - it }
                MarginRow(code, items.first().name, revenue, cost, margin, margin?.let { m -> if (revenue == 0) null else m * 100.0 / revenue })
            }.sortedByDescending { it.margin ?: Int.MIN_VALUE }
    }

    data class CashierRow(val name: String, val receipts: Int, val items: Double, val revenue: Grosze, val avgDurationMs: Long,
                          val voids: Int, val itemsPerMinute: Double)

    fun cashiers(sales: List<SaleRecord>, from: Long, to: Long): List<CashierRow> =
        real(sales).filter { it.timestamp in from until to }.groupBy { it.cashier.ifBlank { "Kasa samoobsługowa" } }
            .map { (name, list) ->
                val items = list.sumOf { s -> s.items.sumOf { if (it.isWeighed) 1.0 else it.amount } }
                val time = list.sumOf { it.durationMs }
                CashierRow(name, list.size, items, list.sumOf { it.toPay }, if (list.isEmpty()) 0 else time / list.size,
                    list.sumOf { it.voids }, if (time <= 0) 0.0 else items / (time / 60_000.0))
            }.sortedByDescending { it.revenue }

    data class LossRow(val reason: String, val count: Int, val value: Grosze)

    fun losses(writeOffs: List<WriteOff>, from: Long, to: Long): List<LossRow> =
        writeOffs.filter { it.time in from until to }.groupBy { it.reason }
            .map { (r, l) -> LossRow(r, l.size, l.sumOf { it.value }) }.sortedByDescending { it.value }

    data class AbcRow(val code: String, val name: String, val revenue: Grosze, val share: Double, val cumulative: Double, val klass: Char)

    /** Analiza ABC: A = produkty dające 80% przychodu, B = kolejne 15%, C = reszta. */
    fun abc(sales: List<SaleRecord>, from: Long, to: Long): List<AbcRow> {
        val rows = real(sales).filter { it.timestamp in from until to }.flatMap { it.items }.groupBy { it.code }
            .map { (code, items) -> Triple(code, items.first().name, items.sumOf { it.paid }) }
            .filter { it.third > 0 }.sortedByDescending { it.third }
        val total = rows.sumOf { it.third }.toDouble().coerceAtLeast(1.0)
        var cum = 0.0
        return rows.map { (code, name, rev) ->
            val before = cum
            cum += rev * 100.0 / total
            AbcRow(code, name, rev, rev * 100.0 / total, cum, when {
                before < 80.0 -> 'A'
                before < 95.0 -> 'B'
                else -> 'C'
            })
        }
    }

    data class SlowRow(val code: String, val name: String, val stock: Double, val weighed: Boolean, val lastSale: Long?)

    /** Produkty bez sprzedaży od [days] dni (a są na stanie). */
    fun slowMovers(sales: List<SaleRecord>, products: List<Product>, now: Long, days: Int = 14): List<SlowRow> {
        val last = HashMap<String, Long>()
        real(sales).forEach { s -> s.items.forEach { i -> if ((last[i.code] ?: 0L) < s.timestamp) last[i.code] = s.timestamp } }
        val limit = Dates.addDays(now, -days)
        return products.filter { !it.isBag && !it.withdrawn && it.stock > 0 && (last[it.code] ?: 0L) < limit }
            .map { SlowRow(it.code, it.name, it.stock, it.isWeighed, last[it.code]) }
            .sortedBy { it.lastSale ?: 0L }
    }

    data class ForecastRow(val code: String, val name: String, val stock: Double, val weighed: Boolean, val perDay: Double, val daysLeft: Double)

    /** Na ile dni wystarczy towaru przy średniej sprzedaży z ostatnich [days] dni (najpilniejsze pierwsze). */
    fun forecast(sales: List<SaleRecord>, products: List<Product>, now: Long, days: Int = 14): List<ForecastRow> {
        val from = Dates.addDays(now, -days)
        val sold = HashMap<String, Double>()
        real(sales).filter { it.timestamp >= from }.forEach { s -> s.items.forEach { sold[it.code] = (sold[it.code] ?: 0.0) + it.amount } }
        return products.filter { !it.isBag && !it.withdrawn }.mapNotNull { p ->
            val perDay = (sold[p.code] ?: 0.0) / days
            if (perDay <= 0) null else ForecastRow(p.code, p.name, p.stock, p.isWeighed, perDay, p.stock.coerceAtLeast(0.0) / perDay)
        }.sortedBy { it.daysLeft }
    }

    /** Najczęściej kupowane produkty bez kodu (kafelki „Popularne” na kasie). */
    fun popularNoBarcode(sales: List<SaleRecord>, products: List<Product>, now: Long, limit: Int = 6): List<Product> {
        val from = Dates.addDays(now, -30)
        val noCode = products.filter { !it.hasBarcode && !it.isBag && !it.withdrawn }.associateBy { it.code }
        val counts = HashMap<String, Int>()
        real(sales).filter { it.timestamp >= from }.forEach { s -> s.items.forEach { if (it.code in noCode) counts[it.code] = (counts[it.code] ?: 0) + 1 } }
        val ranked = counts.entries.sortedByDescending { it.value }.mapNotNull { noCode[it.key] }
        // Na początku (bez historii) — pieczywo i owoce z listy
        return (ranked + noCode.values.sortedBy { it.name }).distinct().take(limit)
    }

    /** Dzień tygodnia po polsku (1 = poniedziałek). */
    val WEEKDAYS = listOf("pn", "wt", "śr", "cz", "pt", "sb", "nd")

    fun monthStart(now: Long): Long = Calendar.getInstance().apply {
        timeInMillis = Dates.startOfDay(now); set(Calendar.DAY_OF_MONTH, 1)
    }.timeInMillis
}
