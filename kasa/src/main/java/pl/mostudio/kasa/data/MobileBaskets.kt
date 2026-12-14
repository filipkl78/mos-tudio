package pl.mostudio.kasa.data

import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import kotlin.random.Random

/** Koszyk zeskanowany telefonem („Skanuj i kupuj”), opłacany potem na kasie po kodzie 25…. */
data class MobileBasket(
    val code: String,
    /** Kod produktu -> liczba sztuk. */
    val lines: List<Pair<String, Int>>,
    val createdAt: Long,
    val usedInSale: Int? = null,
) {
    val itemCount: Int get() = lines.sumOf { it.second }
}

class MobileBasketStore(file: File) : ListStore<MobileBasket>(file) {
    init { load() }

    override fun encode(item: MobileBasket) = JSONObject().apply {
        put("code", item.code); put("createdAt", item.createdAt); put("usedInSale", item.usedInSale ?: JSONObject.NULL)
        put("lines", JSONArray().apply { item.lines.forEach { (c, q) -> put(JSONObject().put("code", c).put("qty", q)) } })
    }

    override fun decode(o: JSONObject) = MobileBasket(
        code = o.getString("code"),
        lines = o.getJSONArray("lines").objects().map { it.getString("code") to it.getInt("qty") },
        createdAt = o.getLong("createdAt"),
        usedInSale = o.intOrNull("usedInSale"),
    )

    /** Starsze niż doba i już opłacone sprzed tygodnia nie są potrzebne. */
    override fun afterLoad() {
        val now = System.currentTimeMillis()
        val keep = items.filter { now - it.createdAt < 7 * DAY }
        if (keep.size != items.size) {
            items.clear(); items.addAll(keep); save()
        }
    }

    /** Koszyk do opłacenia (nieopłacony, nie starszy niż doba). */
    fun find(code: String, now: Long = System.currentTimeMillis()): MobileBasket? =
        items.firstOrNull { it.code == code.trim() && it.usedInSale == null && now - it.createdAt < DAY }

    /**
     * Zapisuje koszyk z telefonu. Sprawdza produkty: muszą istnieć, nie mogą być na wagę, 1–99 sztuk.
     * Zwraca koszyk albo opis błędu.
     */
    fun create(lines: List<Pair<String, Int>>, products: ProductStore, now: Long, random: Random = Random.Default): Result<MobileBasket> {
        val merged = lines.groupBy { it.first.trim() }.map { (c, l) -> c to l.sumOf { it.second } }.filter { it.first.isNotEmpty() }
        if (merged.isEmpty()) return Result.failure(IllegalArgumentException("Koszyk jest pusty"))
        if (merged.size > 100) return Result.failure(IllegalArgumentException("Za dużo produktów w koszyku"))
        val resolved = merged.map { (c, q) ->
            val p = products.find(c) ?: return Result.failure(IllegalArgumentException("Nie znamy kodu $c"))
            if (p.unit == SaleUnit.Kilogram) return Result.failure(IllegalArgumentException("${p.name} trzeba zważyć na kasie"))
            if (q !in 1..99) return Result.failure(IllegalArgumentException("${p.name}: od 1 do 99 sztuk"))
            p.code to q
        }
        var code: String
        do {
            code = Barcodes.ean13("25" + (1..10).joinToString("") { random.nextInt(10).toString() })
        } while (items.any { it.code == code })
        val basket = MobileBasket(code, resolved, now)
        items += basket
        save()
        return Result.success(basket)
    }

    fun markUsed(code: String, saleNumber: Int) {
        val i = items.indexOfFirst { it.code == code }
        if (i >= 0) {
            items[i] = items[i].copy(usedInSale = saleNumber)
            save()
        }
    }

    private companion object {
        const val DAY = 24 * 60 * 60 * 1000L
    }
}
