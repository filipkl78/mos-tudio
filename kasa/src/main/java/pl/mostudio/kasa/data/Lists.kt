package pl.mostudio.kasa.data

import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import kotlin.random.Random

// ---------------------------------------------------------------- Lista zakupów z telefonu

data class ListItem(val code: String, val name: String, val quantity: Int)

/** Lista zakupów zrobiona na telefonie; na kasie skanuje się jej kod (24…), a pozycje odhaczają się same. */
data class ShoppingList(val code: String, val items: List<ListItem>, val createdAt: Long)

class ShoppingListStore(file: File) : ListStore<ShoppingList>(file) {
    init { load() }

    override fun encode(item: ShoppingList) = JSONObject().apply {
        put("code", item.code); put("createdAt", item.createdAt)
        put("items", JSONArray().apply { item.items.forEach { put(JSONObject().put("code", it.code).put("name", it.name).put("q", it.quantity)) } })
    }

    override fun decode(o: JSONObject) = ShoppingList(o.getString("code"),
        o.getJSONArray("items").objects().map { ListItem(it.getString("code"), it.optString("name"), it.optInt("q", 1)) },
        o.getLong("createdAt"))

    /** Nowa lista z telefonu. Zwraca listę albo błąd. */
    fun create(lines: List<Pair<String, Int>>, products: List<Product>, now: Long): Result<ShoppingList> {
        if (lines.isEmpty()) return Result.failure(IllegalArgumentException("Lista jest pusta"))
        if (lines.size > 60) return Result.failure(IllegalArgumentException("Lista może mieć najwyżej 60 pozycji"))
        val items = lines.map { (code, q) ->
            val p = products.firstOrNull { it.code == code } ?: return Result.failure(IllegalArgumentException("Nie ma produktu $code"))
            if (q !in 1..99) return Result.failure(IllegalArgumentException("Ilość: od 1 do 99"))
            ListItem(p.code, p.name, q)
        }
        var code: String
        do { code = Barcodes.ean13("24" + (1..10).map { Random.nextInt(10) }.joinToString("")) } while (find(code) != null)
        val list = ShoppingList(code, items, now)
        this.items += list
        // listy starsze niż 30 dni znikają
        this.items.removeAll { now - it.createdAt > 30L * 86_400_000L }
        save()
        return Result.success(list)
    }

    fun find(code: String): ShoppingList? = items.firstOrNull { it.code == code.trim() }

    companion object {
        /** Ile z pozycji listy jest już w koszyku: kod -> ilość w koszyku. */
        fun progress(list: ShoppingList, lines: List<Line>): Map<String, Int> =
            list.items.associate { item ->
                item.code to lines.filter { it.product.code == item.code }.sumOf { if (it.isWeighed) 1 else it.quantity }
            }
    }
}

// ---------------------------------------------------------------- Koszyk po ponownym uruchomieniu

/**
 * Bieżący koszyk zapisany na tablecie po każdej zmianie. Gdy kasa uruchomi się ponownie (np. rozładowany tablet),
 * klient dostaje swoje zakupy z powrotem.
 */
object BasketSnapshot {
    data class Data(
        val lines: List<ParkedLine>,
        val loyaltyPhone: String?,
        val couponCodes: List<String>,
        val lang: String,
        val startedAt: Long,
        val savedAt: Long,
    )

    /** Koszyk starszy niż 2 godziny nie wraca (klienta na pewno już nie ma). */
    const val MAX_AGE_MS = 2 * 3_600_000L

    fun toJson(d: Data): String = JSONObject().apply {
        put("loyaltyPhone", d.loyaltyPhone ?: JSONObject.NULL); put("lang", d.lang); put("startedAt", d.startedAt); put("savedAt", d.savedAt)
        put("coupons", JSONArray(d.couponCodes))
        put("lines", JSONArray().apply {
            d.lines.forEach { l ->
                put(JSONObject().put("code", l.code).put("q", l.quantity).put("g", l.grams).put("price", l.price ?: JSONObject.NULL)
                    .put("mp", l.manualPercent).put("ma", l.manualAmount).put("mr", l.manualReason))
            }
        })
    }.toString()

    fun fromJson(text: String): Data? = runCatching {
        val o = JSONObject(text)
        Data(
            lines = o.getJSONArray("lines").objects().map {
                ParkedLine(it.getString("code"), it.optInt("q"), it.optInt("g"), it.intOrNull("price"), it.optInt("mp"), it.optInt("ma"), it.optString("mr"))
            },
            loyaltyPhone = o.stringOrNull("loyaltyPhone"),
            couponCodes = o.optJSONArray("coupons")?.strings() ?: emptyList(),
            lang = o.optString("lang", "PL"),
            startedAt = o.optLong("startedAt"),
            savedAt = o.optLong("savedAt"),
        )
    }.getOrNull()

    fun save(file: File, d: Data?) {
        if (d == null || d.lines.isEmpty()) { file.delete(); return }
        runCatching { file.writeAtomically(toJson(d)) }
    }

    /** Zapisany koszyk, jeśli jest świeży. Plik jest od razu usuwany (koszyk wraca tylko raz). */
    fun restore(file: File, now: Long): Data? {
        if (!file.exists()) return null
        val d = runCatching { fromJson(file.readText()) }.getOrNull()
        file.delete()
        return d?.takeIf { it.lines.isNotEmpty() && now - it.savedAt in 0..MAX_AGE_MS }
    }
}
