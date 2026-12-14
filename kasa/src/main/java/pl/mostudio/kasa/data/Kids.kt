package pl.mostudio.kasa.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import kotlin.random.Random

/** Tryb dla dzieci: zadania zakupowe, portfel z kieszonkowym (na niby) i album naklejek. */
enum class KidsTaskKind { CategoryCount, Budget, Range, Categories, Promo, Exact, TwoCategories }

data class KidsTask(
    val kind: KidsTaskKind,
    val count: Int = 0,
    val category: String = "",
    val categories: List<String> = emptyList(),
    val min: Grosze = 0,
    val max: Grosze = 0,
)

data class KidsProgress(val done: Boolean, val current: Int, val target: Int)

data class Sticker(val emoji: String, val time: Long)

/** Ile sztuk w koszyku (produkt na wagę = 1), bez toreb. */
private fun kidsItems(lines: List<Line>): Int = lines.filter { !it.product.isBag }.sumOf { if (it.isWeighed) 1 else it.quantity }

/**
 * Jak idzie zadanie. [promoLines] — ile pozycji ma rabat (promocja, cena z kartą, krótka data).
 * Kwoty liczymy od tego, co jest do zapłaty.
 */
fun KidsTask.progress(lines: List<Line>, toPay: Grosze, promoLines: Int): KidsProgress {
    val goods = lines.filter { !it.product.isBag }
    val items = kidsItems(goods)
    val cats = goods.map { it.product.category }.filter { it.isNotBlank() }.toSet()
    return when (kind) {
        KidsTaskKind.CategoryCount -> {
            val n = kidsItems(goods.filter { it.product.category == category })
            KidsProgress(n >= count, minOf(n, count), count)
        }
        KidsTaskKind.Budget -> KidsProgress(items >= count && toPay <= max, minOf(items, count), count)
        KidsTaskKind.Range -> KidsProgress(items > 0 && toPay in min..max, toPay, max)
        KidsTaskKind.Categories -> KidsProgress(cats.size >= count, minOf(cats.size, count), count)
        KidsTaskKind.Promo -> KidsProgress(promoLines >= count, minOf(promoLines, count), count)
        KidsTaskKind.Exact -> KidsProgress(items == count, items, count)
        KidsTaskKind.TwoCategories -> {
            val n = categories.count { it in cats }
            KidsProgress(n == categories.size, n, categories.size)
        }
    }
}

object KidsTasks {
    val STICKERS = listOf(
        "🦁", "🐼", "🦊", "🐸", "🐙", "🦄", "🐢", "🦋", "🐝", "🐞", "🐬", "🦖", "🚀", "🌈", "⭐",
        "🍀", "🎈", "🎸", "⚽", "🏆", "🍩", "🧸", "🐧", "🦒", "🐳", "🦜", "🍓", "🌻", "🎨", "👑",
    )

    /** Nowe zadanie dopasowane do produktów w sklepie. [promoCodes] — produkty, które mają teraz rabat. */
    fun generate(products: List<Product>, promoCodes: Set<String>, random: Random = Random.Default, avoid: KidsTaskKind? = null): KidsTask {
        val goods = products.filter { !it.isBag && it.price > 0 }
        val byCategory = goods.filter { it.category.isNotBlank() }.groupBy { it.category }
        val categories = byCategory.keys.sorted()
        val pieceCats = byCategory.filterValues { list -> list.count { it.unit == SaleUnit.Piece } >= 2 }.keys.sorted()
        val options = buildList {
            if (pieceCats.isNotEmpty()) add(KidsTaskKind.CategoryCount)
            if (goods.size >= 3) add(KidsTaskKind.Budget)
            add(KidsTaskKind.Range)
            if (categories.size >= 3) add(KidsTaskKind.Categories)
            if (goods.any { it.code in promoCodes }) add(KidsTaskKind.Promo)
            add(KidsTaskKind.Exact)
            if (categories.size >= 2) add(KidsTaskKind.TwoCategories)
        }.let { all -> all.filter { it != avoid }.ifEmpty { all } }
        return when (options[random.nextInt(options.size)]) {
            KidsTaskKind.CategoryCount -> KidsTask(KidsTaskKind.CategoryCount, count = 2 + random.nextInt(2),
                category = pieceCats[random.nextInt(pieceCats.size)])
            KidsTaskKind.Budget -> {
                val count = 3 + random.nextInt(2)
                val cheapest = goods.filter { it.unit == SaleUnit.Piece }.map { it.price + it.deposit }.sorted().take(count).sum()
                // Najtańsze produkty mieszczą się z zapasem, ale trzeba uważać, co się bierze.
                val max = maxOf(500, ((cheapest * 1.6).toInt() + 99) / 100 * 100)
                KidsTask(KidsTaskKind.Budget, count = count, max = max)
            }
            KidsTaskKind.Range -> {
                val min = (5 + random.nextInt(16)) * 100
                KidsTask(KidsTaskKind.Range, min = min, max = min + 500)
            }
            KidsTaskKind.Categories -> KidsTask(KidsTaskKind.Categories, count = minOf(categories.size, 3 + random.nextInt(2)))
            KidsTaskKind.Promo -> KidsTask(KidsTaskKind.Promo, count = 1 + random.nextInt(2))
            KidsTaskKind.Exact -> KidsTask(KidsTaskKind.Exact, count = 4 + random.nextInt(4))
            KidsTaskKind.TwoCategories -> {
                val pick = categories.shuffled(random).take(2).sorted()
                KidsTask(KidsTaskKind.TwoCategories, categories = pick)
            }
        }
    }
}

/** Portfel, bieżące zadanie i album naklejek — zapisywane na tablecie. */
class KidsStore(private val file: File) {
    var wallet by mutableIntStateOf(0)
        private set
    var task by mutableStateOf<KidsTask?>(null)
        private set
    var stickers by mutableStateOf<List<Sticker>>(emptyList())
        private set
    var tasksDone by mutableIntStateOf(0)
        private set
    var tasksTried by mutableIntStateOf(0)
        private set

    init { load() }

    fun load() {
        val o = runCatching { JSONObject(file.readText()) }.getOrNull()
        wallet = o?.optInt("wallet", DEFAULT_WALLET) ?: DEFAULT_WALLET
        task = o?.optJSONObject("task")?.let { t ->
            runCatching {
                KidsTask(
                    kind = KidsTaskKind.valueOf(t.getString("kind")), count = t.optInt("count"),
                    category = t.optString("category"), categories = t.optJSONArray("categories")?.strings() ?: emptyList(),
                    min = t.optInt("min"), max = t.optInt("max"),
                )
            }.getOrNull()
        }
        stickers = o?.optJSONArray("stickers")?.objects()?.map { Sticker(it.getString("e"), it.optLong("t")) } ?: emptyList()
        tasksDone = o?.optInt("done") ?: 0
        tasksTried = o?.optInt("tried") ?: 0
    }

    private fun save() {
        file.writeAtomically(JSONObject().apply {
            put("wallet", wallet)
            task?.let { t ->
                put("task", JSONObject().put("kind", t.kind.name).put("count", t.count).put("category", t.category)
                    .put("categories", JSONArray(t.categories)).put("min", t.min).put("max", t.max))
            }
            put("stickers", JSONArray().apply { stickers.forEach { put(JSONObject().put("e", it.emoji).put("t", it.time)) } })
            put("done", tasksDone); put("tried", tasksTried)
        }.toString())
    }

    /** Zadanie na teraz — tworzy nowe, jeśli jeszcze nie ma. */
    fun currentTask(products: List<Product>, promoCodes: Set<String>): KidsTask =
        task ?: KidsTasks.generate(products, promoCodes).also { task = it; save() }

    fun newTask(products: List<Product>, promoCodes: Set<String>): KidsTask =
        KidsTasks.generate(products, promoCodes, avoid = task?.kind).also { task = it; save() }

    /** Płatność z portfela. Zwraca false, gdy brakuje pieniędzy. */
    fun pay(amount: Grosze): Boolean {
        if (amount < 0 || amount > wallet) return false
        wallet -= amount
        save()
        return true
    }

    fun fillWallet(amount: Grosze) {
        wallet = amount.coerceIn(0, MAX_WALLET)
        save()
    }

    /** Zakupy w trybie dla dzieci skończone: przy wykonanym zadaniu nowa naklejka i nowe zadanie. */
    fun finishShopping(taskDone: Boolean, products: List<Product>, promoCodes: Set<String>, now: Long, random: Random = Random.Default): String? {
        tasksTried++
        if (!taskDone) {
            save()
            return null
        }
        tasksDone++
        val owned = stickers.map { it.emoji }.toSet()
        val fresh = KidsTasks.STICKERS.filter { it !in owned }.ifEmpty { KidsTasks.STICKERS }
        val sticker = fresh[random.nextInt(fresh.size)]
        stickers = stickers + Sticker(sticker, now)
        task = KidsTasks.generate(products, promoCodes, random, avoid = task?.kind)
        save()
        return sticker
    }

    fun clearAlbum() {
        stickers = emptyList()
        tasksDone = 0
        tasksTried = 0
        save()
    }

    companion object {
        const val DEFAULT_WALLET: Grosze = 5000
        const val MAX_WALLET: Grosze = 100_000
    }
}
