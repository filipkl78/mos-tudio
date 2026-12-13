package pl.mostudio.kasa.data

import kotlin.math.roundToInt

/** Kwoty trzymamy w groszach. */
typealias Grosze = Int

fun formatPrice(value: Grosze): String {
    val sign = if (value < 0) "-" else ""
    val abs = kotlin.math.abs(value)
    return "%s%d,%02d zł".format(sign, abs / 100, abs % 100)
}

fun formatWeight(grams: Int): String = "%d,%03d kg".format(grams / 1000, grams % 1000)

enum class Vat(val letter: Char, val percent: Int) {
    A('A', 23), B('B', 8), C('C', 5);
}

enum class SaleUnit { Piece, Kilogram }

enum class Promo(val label: String) {
    SecondHalfPrice("Drugi 50% taniej"),
}

data class Product(
    /** Kod EAN (dla produktów z kodem) lub kod PLU (owoce, warzywa, pieczywo). */
    val code: String,
    val name: String,
    /** Cena za sztukę albo za kilogram. */
    val price: Grosze,
    val emoji: String,
    val vat: Vat,
    val unit: SaleUnit = SaleUnit.Piece,
    /** Cena dla posiadaczy karty stałego klienta. */
    val loyaltyPrice: Grosze? = null,
    val promo: Promo? = null,
    /** Alkohol — wymaga potwierdzenia wieku przez obsługę. */
    val ageRestricted: Boolean = false,
    val hasBarcode: Boolean = true,
    val isBag: Boolean = false,
)

data class Line(
    val id: Long,
    val product: Product,
    val quantity: Int = 1,
    /** Tylko dla produktów na wagę. */
    val grams: Int = 0,
) {
    val isWeighed: Boolean get() = product.unit == SaleUnit.Kilogram

    val regularTotal: Grosze
        get() = if (isWeighed) perKg(product.price) else product.price * quantity

    private fun perKg(pricePerKg: Grosze): Grosze = (pricePerKg * grams / 1000.0).roundToInt()

    private fun effectiveUnitPrice(loyalty: Boolean): Grosze =
        if (loyalty && product.loyaltyPrice != null) product.loyaltyPrice else product.price

    /** Rabaty na pozycji: (opis, kwota) — kwota dodatnia. */
    fun discounts(loyalty: Boolean): List<Pair<String, Grosze>> = buildList {
        if (loyalty && product.loyaltyPrice != null) {
            val d = if (isWeighed) regularTotal - perKg(product.loyaltyPrice)
            else (product.price - product.loyaltyPrice) * quantity
            if (d > 0) add("Cena z kartą" to d)
        }
        if (product.promo == Promo.SecondHalfPrice && !isWeighed && quantity >= 2) {
            add(Promo.SecondHalfPrice.label to (quantity / 2) * (effectiveUnitPrice(loyalty) / 2))
        }
    }

    fun total(loyalty: Boolean): Grosze = regularTotal - discounts(loyalty).sumOf { it.second }
}

data class Totals(
    val regular: Grosze,
    val discount: Grosze,
    val vatByRate: Map<Vat, Pair<Grosze, Grosze>>, // stawka -> (brutto, w tym VAT)
) {
    val toPay: Grosze get() = regular - discount
}

fun computeTotals(lines: List<Line>, loyalty: Boolean): Totals {
    val regular = lines.sumOf { it.regularTotal }
    val discount = lines.sumOf { l -> l.discounts(loyalty).sumOf { it.second } }
    val vat = lines.groupBy { it.product.vat }
        .toSortedMap()
        .mapValues { (rate, ls) ->
            val gross = ls.sumOf { it.total(loyalty) }
            gross to (gross * rate.percent / (100.0 + rate.percent)).roundToInt()
        }
    return Totals(regular, discount, vat)
}

fun itemCount(lines: List<Line>): Int = lines.sumOf { if (it.isWeighed) 1 else it.quantity }

enum class PaymentMethod(val label: String, val emoji: String) {
    Card("Karta płatnicza", "💳"),
    Blik("BLIK", "📱"),
    Phone("Telefon / zegarek", "⌚"),
}

data class CompletedTransaction(
    val number: Int,
    val lines: List<Line>,
    val loyalty: Boolean,
    val totals: Totals,
    val method: PaymentMethod,
    val timestamp: Long,
)
