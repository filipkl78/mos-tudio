package pl.mostudio.kasa.data

import kotlin.math.abs
import kotlin.math.roundToInt

/** Kwoty trzymamy w groszach. */
typealias Grosze = Int

fun formatPrice(value: Grosze): String {
    val sign = if (value < 0) "-" else ""
    val a = abs(value)
    return "%s%d,%02d zł".format(sign, a / 100, a % 100)
}

/** Kwota bez „zł” — do CSV. */
fun formatNumber(value: Grosze): String {
    val sign = if (value < 0) "-" else ""
    val a = abs(value)
    return "%s%d,%02d".format(sign, a / 100, a % 100)
}

fun formatWeight(grams: Int): String = "%d,%03d kg".format(grams / 1000, grams % 1000)

fun formatAmount(amount: Double, weighed: Boolean): String =
    if (weighed) formatWeight((amount * 1000).roundToInt()) else "${amount.roundToInt()} szt."

/** 125000 ms -> "2:05" */
fun formatClock(ms: Long): String {
    val s = (ms / 1000).coerceAtLeast(0)
    return "%d:%02d".format(s / 60, s % 60)
}

/** 125000 ms -> "2 min 5 s" */
fun formatDuration(ms: Long): String {
    val s = (ms / 1000).coerceAtLeast(0)
    return if (s < 60) "$s s" else "${s / 60} min ${s % 60} s"
}

enum class Vat(val letter: Char, val percent: Int) {
    A('A', 23), B('B', 8), C('C', 5);
}

enum class SaleUnit(val label: String) { Piece("szt."), Kilogram("kg") }

enum class Promo(val label: String) {
    SecondHalfPrice("Drugi 50% taniej"),
}

data class Product(
    /** Kod EAN (produkty z kodem) lub kod PLU (owoce, warzywa, pieczywo). */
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
    /** false = produkt wybierany z ekranu (zakładka „Bez kodu”). */
    val hasBarcode: Boolean = true,
    val isBag: Boolean = false,
    /** Kaucja za opakowanie (system kaucyjny), doliczana do ceny. */
    val deposit: Grosze = 0,
    /** Stan magazynowy w sztukach albo kilogramach. */
    val stock: Double = 0.0,
    /** Poniżej tego stanu panel ostrzega, że towar się kończy. */
    val minStock: Double = 0.0,
) {
    val isWeighed: Boolean get() = unit == SaleUnit.Kilogram
    val isLowStock: Boolean get() = stock <= minStock
}

data class Line(
    val id: Long,
    val product: Product,
    val quantity: Int = 1,
    /** Tylko dla produktów na wagę. */
    val grams: Int = 0,
) {
    val isWeighed: Boolean get() = product.isWeighed
    val amount: Double get() = if (isWeighed) grams / 1000.0 else quantity.toDouble()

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

    /** Kaucja za opakowania tej pozycji. */
    val depositTotal: Grosze get() = if (isWeighed) 0 else product.deposit * quantity
}

fun itemCount(lines: List<Line>): Int = lines.sumOf { if (it.isWeighed) 1 else it.quantity }

/** Kupon rabatowy — skanowany kamerą, wpisywany albo aktywowany w zakładce „Moja karta”. */
data class Coupon(
    val code: String,
    val name: String,
    val emoji: String = "🎟️",
    val percent: Int = 0,
    val amount: Grosze = 0,
    val minBasket: Grosze = 0,
    val loyaltyOnly: Boolean = false,
) {
    fun discountFor(base: Grosze): Grosze = when {
        base <= 0 || base < minBasket -> 0
        percent > 0 -> base * percent / 100
        else -> minOf(amount, base)
    }

    val conditions: String
        get() = buildList {
            if (minBasket > 0) add("przy zakupach od ${formatPrice(minBasket)}")
            if (loyaltyOnly) add("z kartą klienta")
        }.joinToString(", ").ifEmpty { "bez warunków" }
}

/** Bon kaucyjny za oddane opakowania (lub reszta z bonu). */
data class Voucher(
    val number: Int,
    val code: String,
    val amount: Grosze,
    /** Liczba oddanych opakowań; 0 = bon z reszty po zakupach. */
    val containers: Int,
    val createdAt: Long,
    val usedInSale: Int? = null,
    val usedAt: Long? = null,
) {
    val isUsed: Boolean get() = usedInSale != null
}

enum class PaymentMethod(val label: String, val emoji: String, val selectable: Boolean = true) {
    Card("Karta płatnicza", "💳"),
    Blik("BLIK", "📱"),
    Phone("Telefon / zegarek", "⌚"),
    Demo("Bez płatności (demo)", "🧪", selectable = false),
    VoucherOnly("Bon kaucyjny", "🎫", selectable = false),
}

enum class Role(val label: String) { Manager("Kierownik"), Cashier("Kasjer") }

data class Employee(val id: String, val name: String, val pin: String, val role: Role)

data class Settings(
    /** Tryb demonstracyjny: można zakończyć zakupy bez płatności, transakcje nie liczą się do utargu. */
    val demoMode: Boolean = false,
    val voiceEnabled: Boolean = true,
    /** Tryb awarii: kasa pokazuje, że jest nieczynna. */
    val outOfOrder: Boolean = false,
    val outOfOrderMessage: String = "",
    /** Kwota za jedno oddane opakowanie. */
    val depositRate: Grosze = 50,
    /** Po tylu nierozpoznanych kodach z rzędu kasa wstrzymuje transakcję. */
    val lockAfterUnknown: Int = 3,
)
