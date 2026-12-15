package pl.mostudio.kasa.data

import org.json.JSONObject
import java.io.File
import java.util.Calendar

/** Podpowiedzi przy zakupach (jak w sklepie): zestaw, „weź jeszcze 1”, „brakuje do progu”, tańszy zamiennik. */
object Suggestions {

    /** Promocja „zestaw taniej”, do której pasuje ostatni produkt, i produkt, którego brakuje w koszyku. */
    fun crossSell(last: Product, lines: List<Line>, promotions: List<Promotion>, products: List<Product>, now: Long, loyalty: Boolean): Pair<Product, Promotion>? {
        val inBasket = lines.map { it.product.code }.toSet()
        for (p in promotions.filter { it.kind == PromoKind.Bundle && it.isActive(now, loyalty) && last.code in it.productCodes }) {
            val missing = p.productCodes.firstOrNull { it !in inBasket } ?: continue
            val product = products.firstOrNull { it.code == missing && !it.withdrawn } ?: continue
            return product to p
        }
        return null
    }

    /** „Weź jeszcze N — X za Y”: ile sztuk brakuje do następnej promocji wielosztukowej na pozycji. */
    fun multiBuyMissing(line: Line, promotions: List<Promotion>, now: Long, loyalty: Boolean): Pair<Int, Promotion>? {
        if (line.isWeighed || line.isSpecial) return null
        val p = promotions.firstOrNull { it.kind == PromoKind.MultiBuy && it.isActive(now, loyalty) && it.appliesTo(line.product) && it.buy > it.pay }
            ?: return null
        val rest = line.quantity % p.buy
        val missing = if (rest == 0) return null else p.buy - rest
        return missing to p
    }

    /** Ile brakuje do najbliższego progu kwotowego (próg i rabat). */
    fun thresholdMissing(base: Grosze, promotions: List<Promotion>, now: Long, loyalty: Boolean): Pair<Grosze, Promotion>? =
        promotions.filter { it.kind == PromoKind.Threshold && it.isActive(now, loyalty) && it.minBasket > base }
            .minByOrNull { it.minBasket }?.let { (it.minBasket - base) to it }
            ?.takeIf { (missing, _) -> missing <= 3000 }

    /** Tańszy zamiennik: ten sam dział, niższa cena za kg / l / szt. */
    fun cheaperAlternative(p: Product, products: List<Product>): Product? {
        val (unit, base) = UnitPrice.of(p) ?: return null
        return products.filter { it.code != p.code && it.category == p.category && !it.withdrawn && !it.isBag }
            .mapNotNull { o -> UnitPrice.of(o)?.takeIf { it.second == base && it.first < unit * 0.95 }?.let { o to it.first } }
            .minByOrNull { it.second }?.first
    }

    /** „Często kupowane razem”: produkt najczęściej obecny na tych samych paragonach (min. [minCount] razy, z ostatnich 500). */
    fun boughtTogether(code: String, sales: List<SaleRecord>, exclude: Set<String>, minCount: Int = 3): String? =
        sales.takeLast(500).filter { s -> !s.demo && s.items.any { it.code == code } }
            .flatMap { s -> s.items.map { it.code }.distinct() }
            .filter { it != code && it !in exclude }
            .groupingBy { it }.eachCount().filterValues { it >= minCount }
            .maxByOrNull { it.value }?.key

    /** Ostatnie paragony klienta z kartą (od najnowszego). */
    fun history(phone: String, sales: List<SaleRecord>, limit: Int = 5): List<SaleRecord> =
        sales.filter { it.customer == phone && !it.demo && !it.training }.sortedByDescending { it.timestamp }.take(limit)

    /** Ulubione produkty klienta: najczęściej kupowane (kody). */
    fun favorites(phone: String, sales: List<SaleRecord>, limit: Int = 6): List<String> =
        sales.filter { it.customer == phone && !it.demo }.flatMap { s -> s.items.map { it.code }.distinct() }
            .groupingBy { it }.eachCount().entries.sortedByDescending { it.value }.take(limit).map { it.key }

    /** Ile klient zaoszczędził w tym roku (rabaty na jego paragonach). */
    fun savedThisYear(phone: String, sales: List<SaleRecord>, now: Long): Grosze {
        val year = Calendar.getInstance().apply { timeInMillis = now }.get(Calendar.YEAR)
        return sales.filter { s -> s.customer == phone && !s.demo && Calendar.getInstance().apply { timeInMillis = s.timestamp }.get(Calendar.YEAR) == year }
            .sumOf { it.discount }
    }

    /** Cisza nocna „22-6”: czy teraz jest cicho. Błędny zapis = nigdy. */
    fun isQuiet(text: String, now: Long): Boolean {
        val m = Regex("""(\d{1,2})\s*-\s*(\d{1,2})""").matchEntire(text.trim()) ?: return false
        val a = m.groupValues[1].toInt()
        val b = m.groupValues[2].toInt()
        if (a !in 0..23 || b !in 0..24 || a == b) return false
        val h = Dates.hour(now)
        return if (a < b) h in a until b else h >= a || h < b
    }
}

// ---------------------------------------------------------------- Grafik pracy i dostawcy

/** Zmiana w grafiku: kto, którego dnia, w jakich godzinach. */
data class ScheduleEntry(val id: Int, val employee: String, val day: String, val from: String, val to: String, val note: String = "")

class ScheduleStore(file: File) : ListStore<ScheduleEntry>(file) {
    init { load() }

    override fun encode(item: ScheduleEntry) = JSONObject().put("id", item.id).put("employee", item.employee).put("day", item.day)
        .put("from", item.from).put("to", item.to).put("note", item.note)

    override fun decode(o: JSONObject) = ScheduleEntry(o.getInt("id"), o.getString("employee"), o.getString("day"), o.getString("from"),
        o.getString("to"), o.optString("note"))

    fun add(employee: String, day: String, from: String, to: String, note: String): String? {
        val hm = Regex("""([01]?\d|2[0-3]):[0-5]\d""")
        when {
            employee.isBlank() -> return "Wybierz pracownika"
            Dates.parseDay(day) == null -> return "Wybierz dzień"
            !hm.matches(from) || !hm.matches(to) -> return "Godziny w formacie 7:00"
            minutes(to) <= minutes(from) -> return "Koniec zmiany musi być po początku"
        }
        if (items.any { it.employee == employee && it.day == day && minutes(it.from) < minutes(to) && minutes(from) < minutes(it.to) }) {
            return "$employee ma już zmianę w tych godzinach"
        }
        items += ScheduleEntry((items.maxOfOrNull { it.id } ?: 0) + 1, employee, day, from, to, note.trim().take(60))
        // stare wpisy (ponad 60 dni) znikają
        val old = Dates.dayKey(Dates.addDays(System.currentTimeMillis(), -60))
        items.removeAll { it.day < old }
        save()
        return null
    }

    fun delete(id: Int): Boolean = items.removeAll { it.id == id }.also { if (it) save() }

    /** Kto pracuje dziś (do /grafik w Telegramie). */
    fun on(day: String): List<ScheduleEntry> = items.filter { it.day == day }.sortedBy { minutes(it.from) }

    companion object {
        fun minutes(t: String): Int = t.split(':').let { it[0].toInt() * 60 + it[1].toInt() }
    }
}

data class Supplier(val name: String, val phone: String, val email: String, val note: String)

class SupplierStore(file: File) : ListStore<Supplier>(file) {
    init { load() }

    override fun encode(item: Supplier) = JSONObject().put("name", item.name).put("phone", item.phone).put("email", item.email).put("note", item.note)
    override fun decode(o: JSONObject) = Supplier(o.getString("name"), o.optString("phone"), o.optString("email"), o.optString("note"))

    fun find(name: String): Supplier? = items.firstOrNull { it.name.equals(name, ignoreCase = true) }

    fun save(s: Supplier): String? {
        if (s.name.isBlank()) return "Podaj nazwę dostawcy"
        if (s.email.isNotBlank() && !Regex("""[^@\s]+@[^@\s]+\.[^@\s]+""").matches(s.email)) return "Nieprawidłowy e-mail"
        val i = items.indexOfFirst { it.name.equals(s.name, ignoreCase = true) }
        val clean = s.copy(name = s.name.trim(), phone = s.phone.trim(), email = s.email.trim(), note = s.note.trim().take(200))
        if (i >= 0) items[i] = clean else items += clean
        save()
        return null
    }

    fun delete(name: String): Boolean = items.removeAll { it.name == name }.also { if (it) save() }
}
