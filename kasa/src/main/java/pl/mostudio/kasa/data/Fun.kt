package pl.mostudio.kasa.data

import java.util.Calendar
import java.util.Locale
import kotlin.math.roundToInt

/** Przelicznik na euro dla turystów (kurs wpisany w ustawieniach, np. „4,30”). Tylko informacja — płaci się w złotych. */
object Currency {
    fun rate(text: String): Double? = text.trim().replace(',', '.').toDoubleOrNull()?.takeIf { it in 0.5..20.0 }

    /** „≈ 12,34 EUR” albo null, gdy kurs nie jest ustawiony. */
    fun eur(amount: Grosze, rateText: String): String? {
        val r = rate(rateText) ?: return null
        val cents = (amount / r).roundToInt()
        return "≈ %d,%02d EUR".format(Locale.ROOT, cents / 100, cents % 100)
    }
}

/** Przepis, na który klient ma już (prawie) wszystko w koszyku. */
data class Recipe(val name: String, val emoji: String, val needs: List<String>)

object Recipes {
    val all = listOf(
        Recipe("Naleśniki", "🥞", listOf("mleko", "jaj", "mąk")),
        Recipe("Jajecznica", "🍳", listOf("jaj", "masło", "chleb")),
        Recipe("Kanapki", "🥪", listOf("chleb", "masło", "ser")),
        Recipe("Spaghetti", "🍝", listOf("makaron", "pomidor")),
        Recipe("Sałatka", "🥗", listOf("pomidor", "ogór", "sałat")),
        Recipe("Koktajl owocowy", "🥤", listOf("banan", "jogurt")),
        Recipe("Owsianka", "🥣", listOf("płatki", "mleko")),
        Recipe("Herbata z cytryną", "🍋", listOf("herbat", "cytryn")),
        Recipe("Kawa z mlekiem", "☕", listOf("kaw", "mleko")),
        Recipe("Placki ziemniaczane", "🥔", listOf("ziemniak", "jaj", "mąk")),
    )

    private fun has(names: List<String>, key: String) = names.any { it.contains(key) }

    /** Przepisy z kompletem składników (do 2) albo — gdy żadnego — jeden, któremu brakuje 1 składnika. */
    fun match(productNames: List<String>): List<Pair<Recipe, String?>> {
        val names = productNames.map { it.lowercase() }
        val full = all.filter { r -> r.needs.all { has(names, it) } }.take(2).map { it to null }
        if (full.isNotEmpty()) return full
        return all.mapNotNull { r ->
            val missing = r.needs.filterNot { has(names, it) }
            if (missing.size == 1 && r.needs.size >= 2) r to missing.first() else null
        }.take(1)
    }
}

/** Świąteczne i okolicznościowe powitania na ekranie startowym. */
object Season {
    fun greeting(now: Long): String? {
        val c = Calendar.getInstance().apply { timeInMillis = now }
        val m = c.get(Calendar.MONTH) + 1
        val d = c.get(Calendar.DAY_OF_MONTH)
        return when {
            m == 12 && d <= 26 -> "🎄 Wesołych Świąt!"
            (m == 12 && d >= 27) || (m == 1 && d <= 6) -> "🎆 Szczęśliwego Nowego Roku!"
            m == 2 && d == 14 -> "❤️ Walentynki"
            m == 3 && d == 8 -> "🌷 Dzień Kobiet"
            m == 6 && d == 1 -> "🎈 Dzień Dziecka"
            m == 9 && d <= 7 -> "🎒 Powrót do szkoły"
            m == 10 && d == 31 -> "🎃 Halloween"
            m == 11 && d == 11 -> "🇵🇱 Święto Niepodległości"
            else -> null
        }
    }
}

object Closing {
    /** Ile minut do zamknięcia dziś (null = sklep zamknięty, godziny nieustawione albo jeszcze daleko). */
    fun minutesLeft(hoursText: String, now: Long, warnMinutes: Int): Int? {
        if (warnMinutes <= 0) return null
        val hours = OpeningHours.parse(hoursText) ?: return null
        val today = hours[Loyalty.weekday(now)] ?: return null
        val c = Calendar.getInstance().apply { timeInMillis = now }
        val minute = c.get(Calendar.HOUR_OF_DAY) * 60 + c.get(Calendar.MINUTE)
        if (minute < today.first || minute >= today.second) return null
        val left = today.second - minute
        return left.takeIf { it <= warnMinutes }
    }
}

object TopSellers {
    /** Najlepiej sprzedające się produkty od [from] (nazwa i ilość). */
    fun since(sales: List<SaleRecord>, from: Long, limit: Int = 5): List<Pair<String, Double>> =
        sales.filter { it.timestamp >= from && !it.demo && !it.training }.flatMap { it.items }
            .groupBy { it.name }.mapValues { (_, l) -> l.sumOf { it.amount } }
            .entries.sortedByDescending { it.value }.take(limit).map { it.key to it.value }
}

/** Żarty dla dzieci na koniec zakupów w trybie dla dzieci. */
object KidsJokes {
    val all = listOf(
        "🍌 Dlaczego banan poszedł do lekarza? Bo źle się obierał!",
        "🥛 Co mówi mleko do kakao? Ale z ciebie słodziak!",
        "🍞 Jak nazywa się chleb, który lubi śpiewać? Bułka z masłem… i z rytmem!",
        "🍎 Co robi jabłko na siłowni? Ćwiczy ogryzek!",
        "🥕 Dlaczego marchewka nosi okulary? Bo jeszcze nie zjadła dość marchewek!",
        "🧀 Jaki ser jest najsmutniejszy? Ser-ce złamane!",
        "🐟 Dlaczego ryba nie gra w tenisa? Boi się siatki!",
        "🍋 Co mówi cytryna, gdy jest jej zimno? Ale kwaśna pogoda!",
        "🥚 Dlaczego jajko się śmieje? Bo usłyszało dobry żółtek!",
        "🍪 Co mówi ciastko do ciastka? Ale z ciebie kruche!",
    )

    fun forReceipt(number: Int): String = all[Math.floorMod(number, all.size)]
}

/** Nagroda dla co N-tego klienta (np. 1000. paragon). */
object Milestone {
    fun hit(number: Int, every: Int): Boolean = every > 0 && number > 0 && number % every == 0
}
