package pl.mostudio.kasa.data

import kotlin.math.roundToInt
import kotlin.random.Random

/** Gry dla dzieci przy kasie: „Policz resztę”, „Ile razem?”, „Co jest tańsze?”. Ceny w pełnych złotych. */
object KidsGames {

    /** „Policz resztę”: coś kosztuje [price], płacisz banknotem [paid] — ile reszty? */
    data class ChangeQuestion(val productName: String, val productKey: String, val price: Grosze, val paid: Grosze) {
        val answer: Grosze get() = paid - price
    }

    /** „Ile razem?”: kilka produktów z cenami — ile to razem? */
    data class SumQuestion(val items: List<Triple<String, String, Grosze>>) {
        val answer: Grosze get() = items.sumOf { it.third }
    }

    /** „Co jest tańsze?”: dwa opakowania tego samego — które jest tańsze w przeliczeniu na kg / l? */
    data class CheaperQuestion(val name: String, val key: String, val a: Pack, val b: Pack) {
        data class Pack(val label: String, val price: Grosze, val amount: Double, val unit: String) {
            val perUnit: Double get() = price / amount
        }
        /** 0 = pierwsze tańsze, 1 = drugie. */
        val answer: Int get() = if (a.perUnit <= b.perUnit) 0 else 1
    }

    private val NOTES = listOf(1000, 2000, 5000)

    fun changeQuestion(products: List<Product>, random: Random): ChangeQuestion {
        val p = products.filter { !it.isBag && !it.withdrawn && it.price in 100..4000 }.randomOrNull(random)
        val price = (((p?.price ?: 500) + 50) / 100).coerceAtLeast(1) * 100
        val paid = NOTES.first { it > price }
        return ChangeQuestion(p?.name ?: "Zabawka", p?.emoji ?: "toy", price, paid)
    }

    fun sumQuestion(products: List<Product>, random: Random): SumQuestion {
        val pool = products.filter { !it.isBag && !it.withdrawn && it.price in 50..2000 }.shuffled(random).take(if (random.nextBoolean()) 2 else 3)
        val items = pool.map { Triple(it.name, it.emoji, ((it.price + 50) / 100).coerceAtLeast(1) * 100) }
        return SumQuestion(items.ifEmpty { listOf(Triple("Bułka", "bun", 100), Triple("Mleko", "milk", 300)) })
    }

    private data class Template(val name: String, val key: String, val unit: String, val sizes: List<Double>, val perUnitZl: Int)

    private val TEMPLATES = listOf(
        Template("Sok", "juice", "l", listOf(0.5, 1.0, 2.0), 6),
        Template("Mleko", "milk", "l", listOf(0.5, 1.0, 2.0), 4),
        Template("Płatki", "oats", "kg", listOf(0.25, 0.5, 1.0), 10),
        Template("Ryż", "rice", "kg", listOf(0.5, 1.0, 2.0), 7),
        Template("Woda", "water", "l", listOf(0.5, 1.5, 5.0), 2),
    )

    fun cheaperQuestion(random: Random): CheaperQuestion {
        val t = TEMPLATES.random(random)
        val (s1, s2) = t.sizes.shuffled(random).take(2)
        fun price(size: Double, factor: Double) = ((size * t.perUnitZl * factor).roundToInt().coerceAtLeast(1)) * 100
        // jedno opakowanie wyraźnie korzystniejsze
        val cheapFirst = random.nextBoolean()
        val a = CheaperQuestion.Pack(label(s1, t.unit), price(s1, if (cheapFirst) 0.8 else 1.25), s1, t.unit)
        val b = CheaperQuestion.Pack(label(s2, t.unit), price(s2, if (cheapFirst) 1.25 else 0.8), s2, t.unit)
        return CheaperQuestion(t.name, t.key, a, b)
    }

    private fun label(size: Double, unit: String): String = when {
        unit == "l" && size < 1 -> "${(size * 1000).roundToInt()} ml"
        unit == "kg" && size < 1 -> "${(size * 1000).roundToInt()} g"
        size == size.toInt().toDouble() -> "${size.toInt()} $unit"
        else -> "${size.toString().replace('.', ',')} $unit"
    }

    /** Cena w pełnych złotych (tryb dla dzieci): zaokrąglenie do najbliższej złotówki, co najmniej 1 zł. */
    fun roundPrice(price: Grosze): Grosze = ((price + 50) / 100).coerceAtLeast(1) * 100
}
