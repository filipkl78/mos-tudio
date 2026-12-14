package pl.mostudio.kasa.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/** Numerek z kolejki (jak w urzędzie albo przy stoisku): wydany na kasie, wzywany z panelu. */
data class QueueTicket(val number: Int, val issuedAt: Long, val calledAt: Long? = null, val counter: Int = 0) {
    fun label(prefix: String): String = prefix + number.toString().padStart(3, '0')
}

/** Numerki z bieżącego dnia — każdego dnia liczymy od 1. */
class QueueStore(private val file: File) {
    var day by mutableStateOf("")
        private set
    var tickets by mutableStateOf<List<QueueTicket>>(emptyList())
        private set

    init { load() }

    fun load() {
        val o = runCatching { JSONObject(file.readText()) }.getOrNull()
        day = o?.optString("day").orEmpty()
        tickets = o?.optJSONArray("tickets")?.objects()?.map {
            QueueTicket(it.getInt("n"), it.getLong("t"), it.longOrNull("c"), it.optInt("k"))
        } ?: emptyList()
    }

    private fun save() {
        file.writeAtomically(JSONObject().apply {
            put("day", day)
            put("tickets", JSONArray().apply {
                tickets.forEach { put(JSONObject().put("n", it.number).put("t", it.issuedAt).put("c", it.calledAt ?: JSONObject.NULL).put("k", it.counter)) }
            })
        }.toString())
    }

    private fun rollDay(now: Long) {
        val today = Dates.dayKey(now)
        if (day != today) {
            day = today
            tickets = emptyList()
        }
    }

    val waiting: List<QueueTicket> get() = tickets.filter { it.calledAt == null }
    val lastCalled: QueueTicket? get() = tickets.filter { it.calledAt != null }.maxByOrNull { it.calledAt!! }

    /** Wydaje następny numerek. */
    fun take(now: Long): QueueTicket {
        rollDay(now)
        val t = QueueTicket((tickets.maxOfOrNull { it.number } ?: 0) + 1, now)
        tickets = tickets + t
        save()
        return t
    }

    /** Wzywa pierwszy czekający numerek do stanowiska [counter]. Null, gdy nikt nie czeka. */
    fun callNext(counter: Int, now: Long): QueueTicket? {
        rollDay(now)
        val next = tickets.firstOrNull { it.calledAt == null } ?: return null
        val called = next.copy(calledAt = now, counter = counter)
        tickets = tickets.map { if (it.number == next.number) called else it }
        save()
        return called
    }

    fun clear(now: Long) {
        day = Dates.dayKey(now)
        tickets = emptyList()
        save()
    }

    /** Ile osób czeka przed numerkiem [number]. */
    fun ahead(number: Int): Int = tickets.count { it.calledAt == null && it.number < number }
}
