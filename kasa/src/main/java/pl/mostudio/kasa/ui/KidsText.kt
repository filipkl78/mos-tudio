package pl.mostudio.kasa.ui

import pl.mostudio.kasa.data.KidsTask
import pl.mostudio.kasa.data.KidsTaskKind
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.ui.i18n.Lang
import pl.mostudio.kasa.ui.i18n.S

/** Treść zadania w trybie dla dzieci, w języku klienta. */
fun KidsTask.describe(lang: Lang): String = when (kind) {
    KidsTaskKind.CategoryCount -> S.KidsTaskCategory.get(lang, count, category)
    KidsTaskKind.Budget -> S.KidsTaskBudget.get(lang, count, formatPrice(max))
    KidsTaskKind.Range -> S.KidsTaskRange.get(lang, formatPrice(min), formatPrice(max))
    KidsTaskKind.Categories -> S.KidsTaskCategories.get(lang, count)
    KidsTaskKind.Promo -> S.KidsTaskPromo.get(lang, count)
    KidsTaskKind.Exact -> S.KidsTaskExact.get(lang, count)
    KidsTaskKind.TwoCategories -> S.KidsTaskTwo.get(lang, categories.getOrElse(0) { "" }, categories.getOrElse(1) { "" })
}
