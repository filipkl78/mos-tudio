package pl.mostudio.kasa.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import org.json.JSONObject
import java.io.File
import kotlin.math.abs
import kotlin.math.roundToInt

// ---------------------------------------------------------------- Partie z datą ważności

/** Dostawa z datą ważności („partia”). */
data class Batch(val id: Int, val code: String, val quantity: Double, val expiry: String, val receivedAt: Long)

/** Partia, której część jeszcze leży na półce. */
data class BatchLeft(val batch: Batch, val left: Double, val daysLeft: Int)

class BatchStore(file: File) : ListStore<Batch>(file) {
    init { load() }

    override fun encode(item: Batch) = JSONObject().put("id", item.id).put("code", item.code).put("quantity", item.quantity)
        .put("expiry", item.expiry).put("receivedAt", item.receivedAt)

    override fun decode(o: JSONObject) = Batch(o.getInt("id"), o.getString("code"), o.getDouble("quantity"),
        o.getString("expiry"), o.getLong("receivedAt"))

    fun add(code: String, quantity: Double, expiry: String, now: Long): Batch {
        val b = Batch((items.maxOfOrNull { it.id } ?: 0) + 1, code, quantity, expiry, now)
        items += b
        save()
        return b
    }

    fun delete(id: Int): Boolean = items.removeAll { it.id == id }.also { if (it) save() }

    /** Zostawia tylko partie, które jeszcze mogą leżeć na półce (porządek po starych dostawach). */
    fun prune(products: List<Product>) {
        val keep = Warehouse.remaining(items.toList(), products).map { it.batch.id }.toSet()
        if (items.removeAll { it.id !in keep }) save()
    }
}

/** Ruch w magazynie (dostawa, odpis, inwentaryzacja, zwrot…) — do karty magazynowej produktu. */
data class StockMove(val time: Long, val code: String, val delta: Double, val kind: String, val note: String, val who: String)

/** Odpis straty: uszkodzony, przeterminowany, zgubiony towar. */
data class WriteOff(val id: Int, val time: Long, val code: String, val name: String, val amount: Double, val weighed: Boolean,
                    val reason: String, val value: Grosze, val who: String)

/** Zmiana ceny produktu (historia cen). */
data class PriceChange(val time: Long, val code: String, val oldPrice: Grosze, val newPrice: Grosze, val who: String, val source: String)

/** Zmiana ceny zaplanowana na dzień. */
data class ScheduledPrice(val id: Int, val code: String, val price: Grosze, val day: String, val createdBy: String,
                          val applied: Boolean = false, val appliedAt: Long? = null)

/** Plik „dopisywany” (jedna linia JSON = jeden wpis) — historia ruchów i cen. */
abstract class JsonLines<T>(private val file: File) {
    private val list = mutableListOf<T>()
    var version by mutableIntStateOf(0)
        private set
    val all: List<T> get() = list

    protected abstract fun encode(item: T): JSONObject
    protected abstract fun decode(o: JSONObject): T

    fun load() {
        list.clear()
        runCatching {
            if (file.exists()) file.readLines().filter { it.isNotBlank() }.forEach { line ->
                runCatching { list += decode(JSONObject(line)) }
            }
        }
        version++
    }

    fun add(item: T) {
        list += item
        runCatching { file.parentFile?.mkdirs(); file.appendText(encode(item).toString() + "\n") }
        version++
    }

    fun clear() {
        list.clear()
        file.delete()
        version++
    }
}

class StockMoveLog(file: File) : JsonLines<StockMove>(file) {
    init { load() }
    override fun encode(item: StockMove) = JSONObject().put("t", item.time).put("c", item.code).put("d", item.delta)
        .put("k", item.kind).put("n", item.note).put("w", item.who)
    override fun decode(o: JSONObject) = StockMove(o.getLong("t"), o.getString("c"), o.getDouble("d"), o.optString("k"),
        o.optString("n"), o.optString("w"))
}

class PriceLog(file: File) : JsonLines<PriceChange>(file) {
    init { load() }
    override fun encode(item: PriceChange) = JSONObject().put("t", item.time).put("c", item.code).put("o", item.oldPrice)
        .put("n", item.newPrice).put("w", item.who).put("s", item.source)
    override fun decode(o: JSONObject) = PriceChange(o.getLong("t"), o.getString("c"), o.getInt("o"), o.getInt("n"),
        o.optString("w"), o.optString("s"))
}

class WriteOffStore(file: File) : ListStore<WriteOff>(file) {
    init { load() }

    override fun encode(item: WriteOff) = JSONObject().put("id", item.id).put("time", item.time).put("code", item.code)
        .put("name", item.name).put("amount", item.amount).put("weighed", item.weighed).put("reason", item.reason)
        .put("value", item.value).put("who", item.who)

    override fun decode(o: JSONObject) = WriteOff(o.getInt("id"), o.getLong("time"), o.getString("code"), o.optString("name"),
        o.getDouble("amount"), o.optBoolean("weighed"), o.optString("reason"), o.optInt("value"), o.optString("who"))

    fun add(w: WriteOff): WriteOff {
        val item = w.copy(id = (items.maxOfOrNull { it.id } ?: 0) + 1)
        items += item
        save()
        return item
    }

    fun clear() {
        items.clear()
        save()
    }
}

class ScheduledPriceStore(file: File) : ListStore<ScheduledPrice>(file) {
    init { load() }

    override fun encode(item: ScheduledPrice) = JSONObject().put("id", item.id).put("code", item.code).put("price", item.price)
        .put("day", item.day).put("createdBy", item.createdBy).put("applied", item.applied).put("appliedAt", item.appliedAt ?: JSONObject.NULL)

    override fun decode(o: JSONObject) = ScheduledPrice(o.getInt("id"), o.getString("code"), o.getInt("price"), o.getString("day"),
        o.optString("createdBy"), o.optBoolean("applied"), o.longOrNull("appliedAt"))

    fun add(code: String, price: Grosze, day: String, who: String): ScheduledPrice {
        val s = ScheduledPrice((items.maxOfOrNull { it.id } ?: 0) + 1, code, price, day, who)
        items += s
        save()
        return s
    }

    fun delete(id: Int): Boolean = items.removeAll { it.id == id && !it.applied }.also { if (it) save() }

    /** Zmiany, które dziś (albo wcześniej) powinny wejść w życie. */
    fun due(today: String): List<ScheduledPrice> = items.filter { !it.applied && it.day <= today }

    fun markApplied(id: Int, now: Long) {
        val i = items.indexOfFirst { it.id == id }
        if (i >= 0) {
            items[i] = items[i].copy(applied = true, appliedAt = now)
            save()
        }
    }
}

/** Obliczenia magazynowe (bez zapisu) — łatwe do sprawdzenia testami. */
object Warehouse {
    val WRITE_OFF_REASONS = listOf("Uszkodzony", "Przeterminowany", "Zepsuty", "Kradzież", "Do degustacji", "Inny")

    /**
     * Które partie leżą jeszcze na półce. Sprzedajemy od najstarszych, więc obecny stan to najnowsze dostawy:
     * idziemy od najnowszej partii w tył, aż „rozdamy” cały stan.
     */
    fun remaining(batches: List<Batch>, products: List<Product>): List<BatchLeft> {
        val stock = products.associate { it.code to it.stock }
        return batches.groupBy { it.code }.flatMap { (code, list) ->
            var left = (stock[code] ?: 0.0).coerceAtLeast(0.0)
            list.sortedByDescending { it.receivedAt }.mapNotNull { b ->
                if (left <= 1e-9) return@mapNotNull null
                val here = minOf(left, b.quantity)
                left -= here
                BatchLeft(b, here, 0)
            }
        }
    }

    /** Partie z datą ważności w ciągu [days] dni (także przeterminowane), najpilniejsze pierwsze. */
    fun expiring(batches: List<Batch>, products: List<Product>, today: String, days: Int): List<BatchLeft> {
        val t = Dates.parseDay(today) ?: return emptyList()
        return remaining(batches, products).mapNotNull { bl ->
            val e = Dates.parseDay(bl.batch.expiry) ?: return@mapNotNull null
            val d = ((e - t) / 86_400_000.0).roundToInt()
            if (d <= days) bl.copy(daysLeft = d) else null
        }.sortedBy { it.daysLeft }
    }

    /** Masowa zmiana ceny o [percent] (np. -10 = taniej o 10%). [nines]: końcówka ,99 jak w sklepie. */
    fun changedPrice(price: Grosze, percent: Int, nines: Boolean): Grosze {
        val raw = (price * (100 + percent) / 100.0).roundToInt().coerceAtLeast(1)
        if (!nines || raw < 100) return raw
        val zl = raw / 100
        val candidate = zl * 100 + 99
        // ,99 bliżej nowej ceny: albo w tej złotówce, albo złotówkę niżej
        return if (abs(candidate - raw) <= abs(candidate - 100 - raw)) candidate else (candidate - 100).coerceAtLeast(99)
    }

    /** Karta magazynowa: ruchy z dziennika + sprzedaż i zwroty z historii, od najnowszych. */
    fun stockCard(code: String, moves: List<StockMove>, sales: List<SaleRecord>, returns: List<ReturnRecord>, limit: Int = 200): List<StockMove> {
        val fromSales = sales.filter { !it.demo && !it.training }.flatMap { s ->
            s.items.filter { it.code == code }.map { StockMove(s.timestamp, code, -it.amount, "Sprzedaż", "paragon nr ${s.number}", s.cashier) }
        }
        val fromReturns = returns.flatMap { r ->
            r.items.filter { it.code == code }.map { StockMove(r.timestamp, code, it.amount, "Zwrot", "do paragonu nr ${r.saleNumber}", r.employee) }
        }
        return (moves.filter { it.code == code } + fromSales + fromReturns).sortedByDescending { it.time }.take(limit)
    }
}
