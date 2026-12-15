package pl.mostudio.kasa.ui.icons

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.unit.dp

/** Ikona liniowa 24×24 (styl Lucide). Kolor nadaje `Icon(tint = …)`. */
internal fun lineIcon(name: String, vararg paths: String, stroke: Float = 2f): ImageVector =
    ImageVector.Builder(name = name, defaultWidth = 24.dp, defaultHeight = 24.dp, viewportWidth = 24f, viewportHeight = 24f)
        .apply {
            paths.forEach { d ->
                addPath(
                    pathData = addPathNodes(d),
                    fill = null,
                    stroke = SolidColor(Color.Black),
                    strokeLineWidth = stroke,
                    strokeLineCap = StrokeCap.Round,
                    strokeLineJoin = StrokeJoin.Round,
                )
            }
        }
        .build()

data class PictogramData(val key: String, val label: String, val emoji: String, val paths: List<String>)

/**
 * Piktogramy produktów zamiast emoji. Produkt ma w danych pole `emoji` (z poprzednich wersji) albo klucz piktogramu
 * (`milk`, `bread`…). Gdy nie pasuje nic, piktogram dobieramy po nazwie i kategorii.
 */
object Pictograms {
    val all: List<PictogramData> get() = PICTOGRAM_DATA
    private val byKey = PICTOGRAM_DATA.associateBy { it.key }
    private val byEmoji = buildMap {
        PICTOGRAM_DATA.filter { it.emoji.isNotEmpty() }.forEach { put(norm(it.emoji), it.key) }
        // inne emoji, które mogły trafić do danych w poprzednich wersjach
        put(norm("🥖"), "baguette"); put(norm("🥣"), "yogurt"); put(norm("🥔"), "potato")
        put(norm("🧃"), "juice"); put(norm("🥤"), "soda"); put(norm("💧"), "water"); put(norm("🧂"), "sugar")
        put(norm("🍊"), "lemon"); put(norm("🍐"), "apple"); put(norm("🍑"), "apple"); put(norm("🫐"), "grape")
        put(norm("🍓"), "cherry"); put(norm("🥩"), "meat"); put(norm("🍗"), "chicken"); put(norm("🧻"), "toiletPaper")
        put(norm("🧼"), "spray"); put(norm("🧽"), "dishSoap"); put(norm("🍼"), "baby"); put(norm("🛒"), "groceries")
        put(norm("🎁"), "giftCard"); put(norm("🎟️"), "giftCard"); put(norm("🧸"), "toy"); put(norm("🍯"), "can")
    }
    private val cache = HashMap<String, ImageVector>()

    private fun norm(s: String) = s.replace("️", "").trim()

    /** Słowa w nazwie produktu -> piktogram (dla produktów dodanych w panelu bez obrazka). */
    private val byWord = listOf(
        "mleko" to "milk", "ser" to "cheese", "jaj" to "egg", "masło" to "butter", "jogurt" to "yogurt",
        "makaron" to "pasta", "spaghetti" to "pasta", "ryż" to "rice", "mąka" to "flour", "cukier" to "sugar",
        "kawa" to "coffee", "herbat" to "tea", "czekolad" to "chocolate", "woda" to "water", "sok" to "juice",
        "cola" to "soda", "napój" to "soda", "piwo" to "beer", "wino" to "wine", "chips" to "chips",
        "płatki" to "oats", "pasta do zębów" to "toothpaste", "szampon" to "shampoo", "papier" to "toiletPaper",
        "płyn" to "dishSoap", "torba" to "bag", "banan" to "banana", "jabłk" to "apple", "pomidor" to "tomato",
        "ziemniak" to "potato", "marchew" to "carrot", "cebul" to "onion", "ogór" to "cucumber", "cytryn" to "lemon",
        "bułk" to "bun", "chleb" to "bread", "rogal" to "croissant", "bagiet" to "baguette", "winogron" to "grape",
        "wiśni" to "cherry", "czereśni" to "cherry", "brokuł" to "broccoli", "sałat" to "lettuce", "awokado" to "avocado",
        "mango" to "mango", "pizza" to "pizza", "kanapk" to "sandwich", "ciastk" to "cookie", "cukierk" to "candy",
        "lizak" to "lollipop", "pączek" to "donut", "babeczk" to "cupcake", "ciasto" to "cake", "lody" to "iceCream",
        "popcorn" to "popcorn", "ryba" to "fish", "łosoś" to "fish", "mięso" to "meat", "wołow" to "meat",
        "kurczak" to "chicken", "szynk" to "ham", "boczek" to "bacon", "orzech" to "nut", "fasol" to "bean",
        "zupa" to "soup", "konserw" to "can", "kwiat" to "flower", "bateri" to "battery", "zabawk" to "toy",
        "książk" to "book", "długopis" to "pen", "zeszyt" to "pen",
    )

    private val byCategory = mapOf(
        "nabiał" to "milk", "pieczywo" to "bread", "owoce i warzywa" to "apple", "napoje" to "water",
        "alkohol" to "wine", "chemia" to "spray", "słodycze i przekąski" to "candy", "produkty sypkie" to "flour",
        "kawa i herbata" to "coffee", "torby" to "bag", "mięso" to "meat", "ryby" to "fish", "mrożonki" to "iceCream",
        "dla dzieci" to "baby", "zabawki" to "toy",
    )

    /** Klucz piktogramu dla produktu. */
    fun keyFor(emojiOrKey: String, name: String = "", category: String = ""): String {
        byKey[emojiOrKey]?.let { return it.key }
        byEmoji[norm(emojiOrKey)]?.let { return it }
        val n = name.lowercase()
        byWord.firstOrNull { (w, _) -> n.contains(w) }?.let { return it.second }
        byCategory[category.lowercase().trim()]?.let { return it }
        return "other"
    }

    fun label(key: String): String = byKey[key]?.label ?: key

    fun exists(key: String): Boolean = key in byKey

    /** Piktogram jako wektor (cieńsza linia niż ikony — piktogramy są duże). */
    fun vector(key: String): ImageVector = synchronized(cache) {
        cache.getOrPut(key) {
            val data = byKey[key] ?: byKey.getValue("other")
            lineIcon("pic_$key", *data.paths.toTypedArray(), stroke = 1.5f)
        }
    }
}
