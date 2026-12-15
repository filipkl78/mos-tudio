package pl.mostudio.kasa.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import org.json.JSONObject
import java.io.File

/** Nominały złotówki (w groszach). Na kasie to pieniądze na niby — rysowane, nie prawdziwe banknoty. */
enum class Denomination(val value: Grosze, val isNote: Boolean, val accepted: Boolean = true) {
    N500(50000, true, accepted = false), N200(20000, true), N100(10000, true), N50(5000, true), N20(2000, true), N10(1000, true),
    C5(500, false), C2(200, false), C1(100, false), C50(50, false), C20(20, false), C10(10, false),
    C5g(5, false), C2g(2, false), C1g(1, false);

    val label: String get() = if (value >= 100) "${value / 100} zł" else "$value gr"

    companion object {
        fun byValue(value: Int): Denomination? = entries.firstOrNull { it.value == value }
    }
}

fun Map<Denomination, Int>.cashTotal(): Grosze = entries.sumOf { (d, n) -> d.value * n }

/** Suma dwóch garści pieniędzy (zwykłe `+` na mapach nadpisuje, a nie dodaje). */
fun Map<Denomination, Int>.withCash(other: Map<Denomination, Int>): Map<Denomination, Int> =
    (keys + other.keys).associateWith { (this[it] ?: 0) + (other[it] ?: 0) }.filterValues { it != 0 }

/** Opis sztuk, np. „1 × 10 zł, 2 × 20 gr”. */
fun Map<Denomination, Int>.describe(): String =
    entries.filter { it.value > 0 }.sortedByDescending { it.key.value }.joinToString(", ") { "${it.value} × ${it.key.label}" }

object Change {
    /**
     * Reszta z dostępnych nominałów: najpierw największe (jak kasjer), a gdy czegoś brakuje — szuka innego układu.
     * Zwraca null, gdy z tego, co jest w kasecie, nie da się wydać dokładnie tej kwoty.
     */
    fun make(amount: Grosze, available: Map<Denomination, Int>): Map<Denomination, Int>? {
        if (amount < 0) return null
        if (amount == 0) return emptyMap()
        val denoms = Denomination.entries.sortedByDescending { it.value }
        val counts = IntArray(denoms.size) { maxOf(0, available[denoms[it]] ?: 0) }
        val supply = LongArray(denoms.size + 1)
        for (i in denoms.indices.reversed()) supply[i] = supply[i + 1] + denoms[i].value.toLong() * counts[i]
        if (supply[0] < amount) return null
        val take = IntArray(denoms.size)
        var steps = 0
        fun search(i: Int, left: Int): Boolean {
            if (left == 0) return true
            if (i == denoms.size || supply[i] < left || ++steps > 200_000) return false
            val v = denoms[i].value
            for (k in minOf(counts[i], left / v) downTo 0) {
                take[i] = k
                if (search(i + 1, left - k * v)) return true
            }
            take[i] = 0
            return false
        }
        if (!search(0, amount)) return null
        val result = denoms.indices.filter { take[it] > 0 }.associate { denoms[it] to take[it] }
        return result.takeIf { it.cashTotal() == amount }
    }
}

/** Kaseta kasy: ile jest w niej monet i banknotów (na niby). Zapisywana na tablecie. */
class CashDrawer(private val file: File) {
    var counts by mutableStateOf<Map<Denomination, Int>>(emptyMap())
        private set

    val total: Grosze get() = counts.cashTotal()

    init { load() }

    fun load() {
        counts = runCatching {
            val o = JSONObject(file.readText())
            Denomination.entries.associateWith { o.optInt(it.name) }.filterValues { it > 0 }
        }.getOrElse { FLOAT }
        if (!file.exists()) save()
    }

    private fun save() {
        file.writeAtomically(JSONObject().apply { counts.forEach { (d, n) -> put(d.name, n) } }.toString())
    }

    /** Czy z kasety (razem z właśnie wrzuconymi sztukami) da się wydać taką resztę. */
    fun changeFor(amount: Grosze, inserted: Map<Denomination, Int>): Map<Denomination, Int>? =
        Change.make(amount, counts.withCash(inserted))

    /** Zapłata gotówką: wrzucone sztuki trafiają do kasety, reszta z niej wychodzi. */
    fun settle(inserted: Map<Denomination, Int>, change: Map<Denomination, Int>) {
        val after = counts.withCash(inserted)
        counts = after.mapValues { (d, n) -> n - (change[d] ?: 0) }.filterValues { it > 0 }
        save()
    }

    /** Odbiór utargu: w kasecie zostaje pogotowie kasowe, reszta jest „wyjmowana”. Zwraca wyjętą kwotę. */
    fun collect(): Grosze {
        val keep = Denomination.entries.associateWith { minOf(counts[it] ?: 0, FLOAT[it] ?: 0) }.filterValues { it > 0 }
        val taken = total - keep.cashTotal()
        counts = keep
        save()
        return taken
    }

    /** Uzupełnienie kasety do pełnego pogotowia kasowego. Zwraca dołożoną kwotę. */
    fun refill(): Grosze {
        val before = total
        counts = Denomination.entries.associateWith { maxOf(counts[it] ?: 0, FLOAT[it] ?: 0) }.filterValues { it > 0 }
        save()
        return total - before
    }

    /** Wpłata do kasety (KP): kwota trafia do kasety w banknotach i monetach (najpierw największe). */
    fun payIn(amount: Grosze) {
        if (amount <= 0) return
        counts = counts.withCash(CashierMath.pieces(amount))
        save()
    }

    /** Wypłata z kasety (KW). Zwraca wyjęte sztuki albo null, gdy nie da się wyjąć dokładnie tej kwoty. */
    fun payOut(amount: Grosze): Map<Denomination, Int>? {
        if (amount <= 0 || amount > total) return null
        val taken = Change.make(amount, counts) ?: return null
        counts = counts.mapValues { (d, n) -> n - (taken[d] ?: 0) }.filterValues { it > 0 }
        save()
        return taken
    }

    /** Po przeliczeniu kasety przy zamknięciu zmiany: kaseta ma dokładnie to, co policzono. */
    fun replaceWithCounted(counted: Map<Denomination, Int>) {
        counts = counted.filterValues { it > 0 }
        save()
    }

    companion object {
        /** Pogotowie kasowe na start: 627,60 zł w monetach i drobnych banknotach. */
        val FLOAT: Map<Denomination, Int> = mapOf(
            Denomination.N50 to 4, Denomination.N20 to 10, Denomination.N10 to 10,
            Denomination.C5 to 10, Denomination.C2 to 20, Denomination.C1 to 20,
            Denomination.C50 to 20, Denomination.C20 to 20, Denomination.C10 to 20,
            Denomination.C5g to 20, Denomination.C2g to 20, Denomination.C1g to 20,
        )
    }
}
