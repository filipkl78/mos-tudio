package pl.mostudio.kasa.data

import org.json.JSONObject
import java.io.File
import java.util.Calendar

// ---------------------------------------------------------------- Godziny otwarcia

/**
 * Godziny otwarcia zapisane po ludzku: „pn-pt 7-21, sb 8-20, nd -” albo „codziennie 6:30-22”.
 * Dzień bez godzin albo z „-” = zamknięte. Puste ustawienie = zawsze otwarte.
 */
object OpeningHours {
    private val dayNames = mapOf("pn" to 1, "wt" to 2, "śr" to 3, "sr" to 3, "cz" to 4, "pt" to 5, "sb" to 6, "so" to 6, "nd" to 7, "ni" to 7)

    /** dzień tygodnia (1–7) -> (od, do) w minutach od północy; brak klucza = zamknięte. Błąd = null. */
    fun parse(text: String): Map<Int, Pair<Int, Int>>? {
        if (text.isBlank()) return (1..7).associateWith { 0 to 24 * 60 }
        val result = HashMap<Int, Pair<Int, Int>>()
        for (part in text.lowercase().split(',', ';', '\n').map { it.trim() }.filter { it.isNotEmpty() }) {
            val m = Regex("""^(codziennie|[a-zśź]{2,}(?:\s*-\s*[a-zśź]{2,})?)\s+(-|\d{1,2}(?::\d{2})?\s*-\s*\d{1,2}(?::\d{2})?)$""").find(part) ?: return null
            val days = dayRange(m.groupValues[1]) ?: return null
            val hours = m.groupValues[2]
            if (hours == "-") { days.forEach { result.remove(it) }; continue }
            val (a, b) = hours.split('-').map { it.trim() }
            val from = minutes(a) ?: return null
            val to = minutes(b) ?: return null
            if (to <= from) return null
            days.forEach { result[it] = from to to }
        }
        return result
    }

    private fun dayRange(s: String): List<Int>? {
        if (s == "codziennie") return (1..7).toList()
        val parts = s.split('-').map { it.trim().take(2) }
        val a = dayNames[parts[0]] ?: return null
        val b = if (parts.size > 1) dayNames[parts[1]] ?: return null else a
        return if (a <= b) (a..b).toList() else ((a..7) + (1..b)).toList()
    }

    private fun minutes(s: String): Int? {
        val p = s.split(':')
        val h = p[0].toIntOrNull() ?: return null
        val m = if (p.size > 1) p[1].toIntOrNull() ?: return null else 0
        if (h !in 0..24 || m !in 0..59 || (h == 24 && m > 0)) return null
        return h * 60 + m
    }

    fun isOpen(text: String, now: Long): Boolean {
        val hours = parse(text) ?: return true // błędnie wpisane godziny nie zamykają sklepu
        val cal = Calendar.getInstance().apply { timeInMillis = now }
        val minute = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        val today = hours[Loyalty.weekday(now)] ?: return false
        return minute >= today.first && minute < today.second
    }

    fun format(min: Int) = "%d:%02d".format(min / 60, min % 60)

    /** Najbliższe otwarcie, np. „jutro 7:00” / „pn 7:00” (null = nigdy). */
    fun nextOpening(text: String, now: Long): String? {
        val hours = parse(text) ?: return null
        val cal = Calendar.getInstance().apply { timeInMillis = now }
        val minute = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        val wd = Loyalty.weekday(now)
        hours[wd]?.let { if (minute < it.first) return "dziś ${format(it.first)}" }
        for (i in 1..7) {
            val d = (wd - 1 + i) % 7 + 1
            val h = hours[d] ?: continue
            return (if (i == 1) "jutro" else Analytics.WEEKDAYS[d - 1]) + " " + format(h.first)
        }
        return null
    }
}

// ---------------------------------------------------------------- Zeszyt zmiany i zadania

data class ShiftNote(val id: Int, val time: Long, val who: String, val text: String)

class NoteStore(file: File) : ListStore<ShiftNote>(file) {
    init { load() }
    override fun encode(item: ShiftNote) = JSONObject().put("id", item.id).put("time", item.time).put("who", item.who).put("text", item.text)
    override fun decode(o: JSONObject) = ShiftNote(o.getInt("id"), o.getLong("time"), o.optString("who"), o.optString("text"))

    fun add(text: String, who: String, now: Long): String? {
        val t = text.trim()
        if (t.isEmpty()) return "Wpisz treść notatki"
        if (t.length > 1000) return "Notatka może mieć najwyżej 1000 znaków"
        items += ShiftNote((items.maxOfOrNull { it.id } ?: 0) + 1, now, who, t)
        while (items.size > 200) items.removeAt(0)
        save()
        return null
    }

    fun delete(id: Int): Boolean = items.removeAll { it.id == id }.also { if (it) save() }
}

/** Zadanie dla pracowników („Uzupełnij mleko”). [auto] — klucz zadania utworzonego przez kasę (żeby nie dublować). */
data class ShopTask(val id: Int, val text: String, val createdAt: Long, val createdBy: String, val done: Boolean = false,
                    val doneAt: Long? = null, val doneBy: String = "", val auto: String = "")

class TaskStore(file: File) : ListStore<ShopTask>(file) {
    init { load() }

    override fun encode(item: ShopTask) = JSONObject().put("id", item.id).put("text", item.text).put("createdAt", item.createdAt)
        .put("createdBy", item.createdBy).put("done", item.done).put("doneAt", item.doneAt ?: JSONObject.NULL)
        .put("doneBy", item.doneBy).put("auto", item.auto)

    override fun decode(o: JSONObject) = ShopTask(o.getInt("id"), o.getString("text"), o.getLong("createdAt"), o.optString("createdBy"),
        o.optBoolean("done"), o.longOrNull("doneAt"), o.optString("doneBy"), o.optString("auto"))

    fun add(text: String, who: String, now: Long, auto: String = ""): String? {
        val t = text.trim()
        if (t.isEmpty()) return "Wpisz, co trzeba zrobić"
        if (auto.isNotEmpty() && items.any { it.auto == auto }) return null
        items += ShopTask((items.maxOfOrNull { it.id } ?: 0) + 1, t.take(300), now, who, auto = auto)
        // stare wykonane zadania znikają
        val old = Dates.addDays(now, -14)
        items.removeAll { it.done && (it.doneAt ?: 0) < old }
        save()
        return null
    }

    fun setDone(id: Int, done: Boolean, who: String, now: Long): Boolean {
        val i = items.indexOfFirst { it.id == id }
        if (i < 0) return false
        items[i] = items[i].copy(done = done, doneAt = if (done) now else null, doneBy = if (done) who else "")
        save()
        return true
    }

    fun delete(id: Int): Boolean = items.removeAll { it.id == id }.also { if (it) save() }

    /** Zadania od kasy: braki na półce i krótkie daty (raz dziennie na produkt). */
    fun autoGenerate(products: List<Product>, expiring: List<BatchLeft>, now: Long): Int {
        val day = Dates.dayKey(now)
        var added = 0
        products.filter { it.isLowStock && !it.isBag && !it.withdrawn }.forEach { p ->
            val key = "low:${p.code}:$day"
            if (items.none { it.auto == key }) {
                add("Sprawdź półkę i zamów: ${p.name} (stan ${formatAmount(p.stock, p.isWeighed)})", "Kasa", now, key); added++
            }
        }
        expiring.forEach { e ->
            val name = products.firstOrNull { it.code == e.batch.code }?.name ?: e.batch.code
            val key = "exp:${e.batch.id}:$day"
            if (items.none { it.auto == key }) {
                val whenText = when {
                    e.daysLeft < 0 -> "przeterminowane"
                    e.daysLeft == 0 -> "ważne do dziś"
                    else -> "ważne do ${e.batch.expiry}"
                }
                add("Krótka data: $name — $whenText (zostało ok. ${formatAmount(e.left, false).removeSuffix(" szt.")})", "Kasa", now, key); added++
            }
        }
        return added
    }
}

// ---------------------------------------------------------------- Dziennik błędów

/** Błędy, przez które aplikacja się zamknęła — zapisane w pliku, widoczne w panelu (Diagnostyka). */
class CrashLog(private val file: File) {
    data class Entry(val time: Long, val text: String)

    fun install() {
        val previous = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, e ->
            runCatching { record(e, thread.name) }
            previous?.uncaughtException(thread, e)
        }
    }

    fun record(e: Throwable, where: String) {
        val trace = e.stackTraceToString().lines().take(25).joinToString("\n")
        val entry = JSONObject().put("time", System.currentTimeMillis()).put("text", "[$where] $trace")
        file.parentFile?.mkdirs()
        file.appendText(entry.toString() + "\n")
        // plik nie rośnie bez końca
        if (file.length() > 200_000) file.writeText(file.readLines().takeLast(40).joinToString("\n") + "\n")
    }

    fun entries(): List<Entry> = runCatching {
        if (!file.exists()) emptyList() else file.readLines().filter { it.isNotBlank() }.mapNotNull { line ->
            runCatching { JSONObject(line).let { Entry(it.getLong("time"), it.getString("text")) } }.getOrNull()
        }
    }.getOrDefault(emptyList())

    fun clear() { file.delete() }
}

// ---------------------------------------------------------------- Automatyczna kopia zapasowa

object AutoBackup {
    const val KEEP = 7

    fun name(day: String) = "kopia-$day.json"

    /** Zapisuje kopię z dziś (jeśli jeszcze jej nie ma) i usuwa starsze niż 7 ostatnich. Zwraca plik albo null. */
    fun run(dir: File, day: String, content: () -> String): File? {
        dir.mkdirs()
        val f = File(dir, name(day))
        if (f.exists()) return null
        f.writeAtomically(content())
        list(dir).drop(KEEP).forEach { it.delete() }
        return f
    }

    /** Kopie od najnowszej. */
    fun list(dir: File): List<File> =
        (dir.listFiles { f -> f.name.startsWith("kopia-") && f.name.endsWith(".json") }?.toList() ?: emptyList())
            .sortedByDescending { it.name }
}
