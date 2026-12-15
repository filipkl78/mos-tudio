package pl.mostudio.kasa.data

import kotlin.math.roundToInt

/** 14 alergenów, które w UE trzeba podawać na etykiecie. */
enum class Allergen(val pl: String, val en: String, val uk: String) {
    Gluten("gluten", "gluten", "глютен"),
    Crustaceans("skorupiaki", "crustaceans", "ракоподібні"),
    Eggs("jaja", "eggs", "яйця"),
    Fish("ryby", "fish", "риба"),
    Peanuts("orzeszki ziemne", "peanuts", "арахіс"),
    Soy("soja", "soy", "соя"),
    Milk("mleko", "milk", "молоко"),
    Nuts("orzechy", "tree nuts", "горіхи"),
    Celery("seler", "celery", "селера"),
    Mustard("gorczyca", "mustard", "гірчиця"),
    Sesame("sezam", "sesame", "кунжут"),
    Sulphites("siarczyny", "sulphites", "сульфіти"),
    Lupin("łubin", "lupin", "люпин"),
    Molluscs("mięczaki", "molluscs", "молюски"),
    ;

    companion object {
        fun parse(list: Iterable<String>): Set<Allergen> = list.mapNotNull { n -> entries.firstOrNull { it.name == n } }.toSet()
    }
}

/** Zawartość opakowania i cena za kg / l / szt. (cena jednostkowa, jak na etykietach w sklepie). */
object UnitPrice {
    enum class Base(val label: String) { Kg("kg"), L("l"), Piece("szt.") }

    data class Content(val amount: Double, val base: Base)

    private val pattern = Regex("""(\d+(?:[.,]\d+)?)\s*(kg|g|ml|l|szt\.?|rolek|rolki|torebek|torebki|sztuk)(?![\p{L}])""", RegexOption.IGNORE_CASE)

    /** Zawartość z pola „zawartość” albo z nazwy („Mleko 3,2% 1 l” → 1 l, „Jaja L 10 szt.” → 10 szt.). */
    fun content(p: Product): Content? {
        if (p.isWeighed) return Content(1.0, Base.Kg)
        val source = p.content.ifBlank { p.name }
        val m = pattern.findAll(source).lastOrNull() ?: return null
        val n = m.groupValues[1].replace(',', '.').toDoubleOrNull() ?: return null
        if (n <= 0) return null
        return when (m.groupValues[2].lowercase().trimEnd('.')) {
            "kg" -> Content(n, Base.Kg)
            "g" -> Content(n / 1000.0, Base.Kg)
            "l" -> Content(n, Base.L)
            "ml" -> Content(n / 1000.0, Base.L)
            else -> Content(n, Base.Piece)
        }
    }

    /** Cena za 1 kg / 1 l / 1 szt. albo null, gdy nie wiadomo, ile jest w opakowaniu (albo to 1 sztuka). */
    fun of(p: Product, price: Grosze = p.price): Pair<Grosze, Base>? {
        if (p.isBag) return null
        val c = content(p) ?: return null
        if (c.base == Base.Piece && c.amount <= 1.0) return null
        return (price / c.amount).roundToInt() to c.base
    }

    fun format(p: Product, price: Grosze = p.price): String? = of(p, price)?.let { (v, b) -> "${formatPrice(v)}/${b.label}" }
}

/** Dodatkowe informacje o produktach startowych (alergeny, miejsce na półce, cena zakupu). */
object CatalogExtras {
    data class Extra(val allergens: Set<Allergen> = emptySet(), val location: String = "", val purchase: Grosze? = null)

    private fun a(vararg x: Allergen) = x.toSet()

    val byCode: Map<String, Extra> = mapOf(
        "2000000000015" to Extra(a(Allergen.Milk), "Alejka 1, lodówka", 249),
        "2000000000022" to Extra(a(Allergen.Milk), "Alejka 1, lodówka", 589),
        "2000000000039" to Extra(a(Allergen.Milk), "Alejka 1, lodówka", 199),
        "2000000000046" to Extra(a(Allergen.Milk), "Alejka 1, lodówka", 389),
        "2000000000053" to Extra(a(Allergen.Eggs), "Alejka 1, regał C", 849),
        "2000000000060" to Extra(a(Allergen.Gluten, Allergen.Eggs), "Alejka 2, regał A", 289),
        "2000000000077" to Extra(emptySet(), "Alejka 2, regał A", 419),
        "2000000000084" to Extra(a(Allergen.Gluten), "Alejka 2, regał B", 219),
        "2000000000091" to Extra(emptySet(), "Alejka 2, regał B", 329),
        "2000000000107" to Extra(emptySet(), "Alejka 3, regał A", 1799),
        "2000000000114" to Extra(emptySet(), "Alejka 3, regał A", 899),
        "2000000000121" to Extra(a(Allergen.Milk, Allergen.Soy, Allergen.Nuts), "Alejka 3, regał C", 329),
        "2000000000138" to Extra(emptySet(), "Alejka 4, napoje", 119),
        "2000000000145" to Extra(emptySet(), "Alejka 4, napoje", 419),
        "2000000000152" to Extra(emptySet(), "Alejka 4, napoje", 449),
        "2000000000169" to Extra(a(Allergen.Gluten), "Alejka 4, alkohole", 279),
        "2000000000176" to Extra(a(Allergen.Sulphites), "Alejka 4, alkohole", 1699),
        "2000000000183" to Extra(emptySet(), "Alejka 3, regał C", 399),
        "2000000000190" to Extra(a(Allergen.Gluten), "Alejka 2, regał C", 229),
        "2000000000206" to Extra(emptySet(), "Alejka 5, chemia", 599),
        "2000000000213" to Extra(emptySet(), "Alejka 5, chemia", 849),
        "2000000000220" to Extra(emptySet(), "Alejka 5, chemia", 999),
        "2000000000237" to Extra(emptySet(), "Alejka 5, chemia", 449),
        "2000000000244" to Extra(emptySet(), "Przy kasie", 20),
        "2000000000251" to Extra(emptySet(), "Przy kasie", 149),
        "4011" to Extra(emptySet(), "Stoisko owoce i warzywa", 399),
        "4131" to Extra(emptySet(), "Stoisko owoce i warzywa", 219),
        "4087" to Extra(emptySet(), "Stoisko owoce i warzywa", 599),
        "4072" to Extra(emptySet(), "Stoisko owoce i warzywa", 149),
        "4562" to Extra(emptySet(), "Stoisko owoce i warzywa", 179),
        "4663" to Extra(emptySet(), "Stoisko owoce i warzywa", 179),
        "4062" to Extra(emptySet(), "Stoisko owoce i warzywa", 459),
        "4053" to Extra(emptySet(), "Stoisko owoce i warzywa", 689),
        "1001" to Extra(a(Allergen.Gluten), "Piekarnia", 29),
        "1002" to Extra(a(Allergen.Gluten), "Piekarnia", 329),
        "1003" to Extra(a(Allergen.Gluten, Allergen.Milk, Allergen.Eggs), "Piekarnia", 79),
        "1004" to Extra(a(Allergen.Gluten), "Piekarnia", 189),
    )
}
