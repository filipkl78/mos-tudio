package pl.mostudio.kasa.data

import kotlin.math.roundToInt

/** Obliczenia kasy pracownika: wpisywane ilości i kwoty, gotówka w kasecie, cashback, raport dobowy. */
object CashierMath {
    /** Ilość z klawiatury („3”, „1,236”). Null, gdy to nie jest liczba od 0,001 do 999. */
    fun parseQuantity(text: String): Double? {
        val t = text.trim().replace(',', '.')
        if (t.isEmpty() || t.count { it == '.' } > 1) return null
        val v = t.toDoubleOrNull() ?: return null
        return v.takeIf { it > 0.0 && it <= 999.0 }?.let { round3(it) }
    }

    /** Kwota gotówki od klienta w groszach („100” = 100 zł, „50,5” = 50,50 zł). Najwyżej dwa miejsca po przecinku. */
    fun parseCash(text: String): Grosze? {
        val t = text.trim().replace(',', '.')
        if (t.isEmpty() || t.count { it == '.' } > 1 || t.substringAfter('.', "").length > 2) return null
        val v = t.toDoubleOrNull() ?: return null
        return (v * 100).roundToInt().takeIf { it in 1..1_000_000 }
    }

    /** Banknoty i monety, z których kasjer składa kwotę od klienta (najpierw największe). */
    fun pieces(amount: Grosze): Map<Denomination, Int> {
        var left = amount
        val out = LinkedHashMap<Denomination, Int>()
        Denomination.entries.sortedByDescending { it.value }.forEach { d ->
            val n = left / d.value
            if (n > 0) {
                out[d] = n
                left -= n * d.value
            }
        }
        return out
    }

    /** Dozwolone kwoty wypłaty gotówki przy płatności kartą. */
    val CASHBACK_AMOUNTS: List<Grosze> = listOf(2000, 5000, 10000, 20000, 30000)

    fun validCashback(amount: Grosze): Boolean = amount == 0 || amount in CASHBACK_AMOUNTS

    /** Numer kasjera na ekranie, np. „0002”. */
    fun cashierNumber(employees: List<Employee>, e: Employee): String =
        (employees.indexOfFirst { it.id == e.id } + 1).coerceAtLeast(1).toString().padStart(4, '0')

    /** „Anna Kowalska” → „Anna K.” */
    fun shortName(name: String): String {
        val parts = name.trim().split(Regex("\\s+"))
        return if (parts.size < 2) name.trim() else parts.first() + " " + parts.last().first() + "."
    }

    /** Raport dobowy kasy (niefiskalny) jako wiersze paragonu — do podglądu i PDF. */
    fun dailyReport(day: String, s: Settings, sales: List<SaleRecord>, returns: List<ReturnRecord>, drawer: Grosze, now: Long): List<ReceiptRow> {
        val from = Dates.parseDay(day) ?: Dates.startOfDay(now)
        val to = Dates.addDays(from, 1)
        val real = sales.filter { it.timestamp in from until to && !it.demo }
        val rets = returns.filter { it.timestamp in from until to }
        return buildList {
            add(ReceiptRow(s.storeName, center = true, bold = true, big = true))
            add(ReceiptRow(s.storeAddress, center = true))
            add(ReceiptRow(""))
            add(ReceiptRow("RAPORT DOBOWY", center = true, bold = true, big = true))
            add(ReceiptRow("WYDRUK NIEFISKALNY — sklep do zabawy", center = true))
            add(ReceiptRow(""))
            add(ReceiptRow(Dates.date(from), s.kioskName))
            add(ReceiptRow("Wydrukowano", Dates.dateTime(now)))
            add(ReceiptRow("----------------------------------------"))
            add(ReceiptRow("Paragony", real.size.toString()))
            add(ReceiptRow("Sprzedaż brutto", formatPrice(real.sumOf { it.toPay }), bold = true))
            real.groupBy { it.method }.toSortedMap().forEach { (m, l) -> add(ReceiptRow("  $m (${l.size})", formatPrice(l.sumOf { it.toPay }))) }
            add(ReceiptRow("----------------------------------------"))
            real.flatMap { it.vat }.groupBy { it.vat }.toSortedMap().forEach { (v, rows) ->
                add(ReceiptRow("PTU ${v.letter} ${v.percent}%  brutto ${formatPrice(rows.sumOf { it.gross })}", formatPrice(rows.sumOf { it.tax })))
            }
            add(ReceiptRow("SUMA PTU", formatPrice(real.sumOf { r -> r.vat.sumOf { it.tax } })))
            add(ReceiptRow("----------------------------------------"))
            add(ReceiptRow("Rabaty", formatPrice(real.sumOf { it.discount })))
            add(ReceiptRow("Kaucja", formatPrice(real.sumOf { it.deposits })))
            add(ReceiptRow("Zwroty (${rets.size})", formatPrice(-rets.sumOf { it.total })))
            add(ReceiptRow("Wypłaty gotówki (cashback)", formatPrice(real.sumOf { it.cashback })))
            add(ReceiptRow("Gotówka w kasecie teraz", formatPrice(drawer), bold = true))
            val cashiers = real.map { it.cashier }.filter { it.isNotBlank() }.groupingBy { it }.eachCount()
            if (cashiers.isNotEmpty()) {
                add(ReceiptRow("----------------------------------------"))
                cashiers.toSortedMap().forEach { (c, n) -> add(ReceiptRow("Kasjer: $c", "$n parag.")) }
            }
        }
    }
}
