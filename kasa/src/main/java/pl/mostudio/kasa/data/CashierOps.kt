package pl.mostudio.kasa.data

import org.json.JSONArray
import org.json.JSONObject
import java.io.File

// ---------------------------------------------------------------- Odłożone paragony

/** Pozycja odłożonego paragonu (wystarczy, żeby odtworzyć koszyk). */
data class ParkedLine(val code: String, val quantity: Int, val grams: Int, val price: Grosze?, val manualPercent: Int,
                      val manualAmount: Grosze, val manualReason: String)

data class ParkedReceipt(val id: Int, val time: Long, val cashier: String, val lines: List<ParkedLine>, val loyaltyPhone: String?,
                         val total: Grosze, val note: String)

class ParkedStore(file: File) : ListStore<ParkedReceipt>(file) {
    init { load() }

    override fun encode(item: ParkedReceipt) = JSONObject().apply {
        put("id", item.id); put("time", item.time); put("cashier", item.cashier); put("total", item.total); put("note", item.note)
        put("loyaltyPhone", item.loyaltyPhone ?: JSONObject.NULL)
        put("lines", JSONArray().apply {
            item.lines.forEach { l ->
                put(JSONObject().put("code", l.code).put("q", l.quantity).put("g", l.grams).put("price", l.price ?: JSONObject.NULL)
                    .put("mp", l.manualPercent).put("ma", l.manualAmount).put("mr", l.manualReason))
            }
        })
    }

    override fun decode(o: JSONObject) = ParkedReceipt(
        o.getInt("id"), o.getLong("time"), o.optString("cashier"),
        o.getJSONArray("lines").objects().map {
            ParkedLine(it.getString("code"), it.optInt("q"), it.optInt("g"), it.intOrNull("price"), it.optInt("mp"),
                it.optInt("ma"), it.optString("mr"))
        },
        o.stringOrNull("loyaltyPhone"), o.optInt("total"), o.optString("note"),
    )

    fun park(cashier: String, lines: List<ParkedLine>, phone: String?, total: Grosze, note: String, now: Long): Result<ParkedReceipt> {
        if (lines.isEmpty()) return Result.failure(IllegalStateException("Paragon jest pusty"))
        if (items.size >= MAX) return Result.failure(IllegalStateException("Odłożonych paragonów może być najwyżej $MAX"))
        val r = ParkedReceipt((items.maxOfOrNull { it.id } ?: 0) + 1, now, cashier, lines, phone, total, note)
        items += r
        save()
        return Result.success(r)
    }

    fun take(id: Int): ParkedReceipt? {
        val r = items.firstOrNull { it.id == id } ?: return null
        items.remove(r)
        save()
        return r
    }

    companion object { const val MAX = 5 }
}

// ---------------------------------------------------------------- Wpłaty, wypłaty, zmiany, storna

/** KP (wpłata) albo KW (wypłata) z kasety. */
data class CashMove(val id: Int, val time: Long, val payIn: Boolean, val amount: Grosze, val reason: String, val who: String)

/** Zmiana kasjera: od otwarcia do zamknięcia z przeliczeniem kasety. */
data class Shift(
    val id: Int,
    val cashier: String,
    val openedAt: Long,
    val openingCash: Grosze,
    val closedAt: Long? = null,
    /** Ile powinno być w kasecie (wg kasy). */
    val expected: Grosze = 0,
    /** Ile policzono. */
    val counted: Grosze = 0,
    val countedPieces: Map<Denomination, Int> = emptyMap(),
) {
    val difference: Grosze get() = counted - expected
    val isOpen: Boolean get() = closedAt == null
}

/** Storno pozycji albo anulowanie paragonu (kto, co, dlaczego). */
data class VoidEntry(val time: Long, val cashier: String, val wholeReceipt: Boolean, val name: String, val value: Grosze,
                     val reason: String, val approvedBy: String)

class CashMoveStore(file: File) : ListStore<CashMove>(file) {
    init { load() }
    override fun encode(item: CashMove) = JSONObject().put("id", item.id).put("time", item.time).put("in", item.payIn)
        .put("amount", item.amount).put("reason", item.reason).put("who", item.who)
    override fun decode(o: JSONObject) = CashMove(o.getInt("id"), o.getLong("time"), o.getBoolean("in"), o.getInt("amount"),
        o.optString("reason"), o.optString("who"))

    fun add(payIn: Boolean, amount: Grosze, reason: String, who: String, now: Long): CashMove {
        val m = CashMove((items.maxOfOrNull { it.id } ?: 0) + 1, now, payIn, amount, reason, who)
        items += m
        save()
        return m
    }
}

class ShiftStore(file: File) : ListStore<Shift>(file) {
    init { load() }

    override fun encode(item: Shift) = JSONObject().apply {
        put("id", item.id); put("cashier", item.cashier); put("openedAt", item.openedAt); put("openingCash", item.openingCash)
        put("closedAt", item.closedAt ?: JSONObject.NULL); put("expected", item.expected); put("counted", item.counted)
        put("pieces", JSONObject().apply { item.countedPieces.forEach { (d, n) -> put(d.name, n) } })
    }

    override fun decode(o: JSONObject) = Shift(o.getInt("id"), o.optString("cashier"), o.getLong("openedAt"), o.optInt("openingCash"),
        o.longOrNull("closedAt"), o.optInt("expected"), o.optInt("counted"),
        o.optJSONObject("pieces")?.let { p -> Denomination.entries.associateWith { p.optInt(it.name) }.filterValues { it > 0 } } ?: emptyMap())

    fun open(cashier: String, cash: Grosze, now: Long): Shift {
        current(cashier)?.let { return it }
        val s = Shift((items.maxOfOrNull { it.id } ?: 0) + 1, cashier, now, cash)
        items += s
        save()
        return s
    }

    fun current(cashier: String): Shift? = items.lastOrNull { it.cashier == cashier && it.isOpen }

    fun close(id: Int, expected: Grosze, pieces: Map<Denomination, Int>, now: Long): Shift? {
        val i = items.indexOfFirst { it.id == id }
        if (i < 0) return null
        items[i] = items[i].copy(closedAt = now, expected = expected, counted = pieces.cashTotal(), countedPieces = pieces.filterValues { it > 0 })
        save()
        return items[i]
    }
}

class VoidLog(file: File) : JsonLines<VoidEntry>(file) {
    init { load() }
    override fun encode(item: VoidEntry) = JSONObject().put("t", item.time).put("c", item.cashier).put("all", item.wholeReceipt)
        .put("n", item.name).put("v", item.value).put("r", item.reason).put("a", item.approvedBy)
    override fun decode(o: JSONObject) = VoidEntry(o.getLong("t"), o.optString("c"), o.optBoolean("all"), o.optString("n"),
        o.optInt("v"), o.optString("r"), o.optString("a"))

    /** Ile storn i anulowań było w ostatniej godzinie. */
    fun lastHour(now: Long): Int = all.count { it.time > now - 3_600_000L }
}

/** Raport zmiany: co sprzedał kasjer od otwarcia zmiany i ile powinno być w kasecie. */
object ShiftReport {
    data class Data(
        val shift: Shift,
        val receipts: Int,
        val revenue: Grosze,
        val cash: Grosze,
        val card: Grosze,
        val other: Grosze,
        val cashback: Grosze,
        val payIns: Grosze,
        val payOuts: Grosze,
        val voids: Int,
        val expectedCash: Grosze,
    )

    fun build(shift: Shift, sales: List<SaleRecord>, moves: List<CashMove>, voids: List<VoidEntry>, now: Long): Data {
        val end = shift.closedAt ?: now
        val mine = sales.filter { it.cashier == shift.cashier && it.timestamp in shift.openedAt..end && !it.demo && !it.training }
        val parts = mine.flatMap { s -> s.payments.ifEmpty { listOf(Amount(s.method, s.toPay)) } }
        val cash = parts.filter { it.label == PaymentMethod.Cash.label }.sumOf { it.value }
        val card = parts.filter { it.label == PaymentMethod.Card.label }.sumOf { it.value }
        val myMoves = moves.filter { it.who == shift.cashier && it.time in shift.openedAt..end }
        val payIns = myMoves.filter { it.payIn }.sumOf { it.amount }
        val payOuts = myMoves.filter { !it.payIn }.sumOf { it.amount }
        val cashback = mine.sumOf { it.cashback }
        return Data(
            shift = shift,
            receipts = mine.size,
            revenue = mine.sumOf { it.toPay },
            cash = cash,
            card = card,
            other = parts.sumOf { it.value } - cash - card,
            cashback = cashback,
            payIns = payIns,
            payOuts = payOuts,
            voids = voids.count { it.cashier == shift.cashier && it.time in shift.openedAt..end },
            // bon zamiast reszty: ta część reszty została w kasecie
            expectedCash = shift.openingCash + cash + mine.sumOf { it.changeVoucherAmount } - cashback + payIns - payOuts,
        )
    }
}
