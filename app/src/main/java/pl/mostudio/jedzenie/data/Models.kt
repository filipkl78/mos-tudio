package pl.mostudio.jedzenie.data

/** Ceny trzymamy w groszach, żeby uniknąć błędów zaokrągleń. */
typealias Grosze = Int

fun formatPrice(value: Grosze): String {
    val sign = if (value < 0) "-" else ""
    val abs = kotlin.math.abs(value)
    return "%s%d,%02d zł".format(sign, abs / 100, abs % 100)
}

data class Category(
    val id: String,
    val name: String,
    val emoji: String,
)

data class DishOption(
    val id: String,
    val name: String,
    val priceDelta: Grosze = 0,
)

data class OptionGroup(
    val id: String,
    val name: String,
    /** true = można wybrać kilka (checkboxy), false = dokładnie jedna opcja (radio). */
    val multiChoice: Boolean,
    val options: List<DishOption>,
)

data class Dish(
    val id: String,
    val categoryId: String,
    val name: String,
    val description: String,
    val price: Grosze,
    val emoji: String,
    val tags: List<String> = emptyList(),
    val optionGroups: List<OptionGroup> = emptyList(),
    val popular: Boolean = false,
)

data class CartItem(
    val dish: Dish,
    val options: List<DishOption>,
    val quantity: Int,
    val note: String,
) {
    /** Identyczne danie z tymi samymi dodatkami i uwagą łączymy w jedną pozycję. */
    val key: String = buildString {
        append(dish.id)
        options.map { it.id }.sorted().forEach { append('|').append(it) }
        append('#').append(note.trim())
    }
    val unitPrice: Grosze get() = dish.price + options.sumOf { it.priceDelta }
    val total: Grosze get() = unitPrice * quantity
}

enum class OrderType(val label: String, val emoji: String) {
    DineIn("Na miejscu", "🍽️"),
    Pickup("Na wynos", "🛍️"),
    Delivery("Dostawa", "🛵"),
}

enum class PaymentMethod(val label: String) {
    Blik("BLIK"),
    Card("Karta"),
    Cash("Gotówka"),
}

enum class OrderStage {
    Received, Preparing, Ready, Completed;

    fun label(type: OrderType): String = when (this) {
        Received -> "Zamówienie przyjęte"
        Preparing -> "W przygotowaniu"
        Ready -> when (type) {
            OrderType.Delivery -> "W drodze"
            OrderType.Pickup -> "Gotowe do odbioru"
            OrderType.DineIn -> "Podajemy do stolika"
        }
        Completed -> when (type) {
            OrderType.Delivery -> "Dostarczone"
            OrderType.Pickup -> "Odebrane"
            OrderType.DineIn -> "Smacznego!"
        }
    }
}

data class PriceSummary(
    val subtotal: Grosze,
    val discount: Grosze,
    val deliveryFee: Grosze,
) {
    val total: Grosze get() = subtotal - discount + deliveryFee
}

data class PlacedOrder(
    val number: Int,
    val items: List<CartItem>,
    val type: OrderType,
    val payment: PaymentMethod,
    val summary: PriceSummary,
    val customerName: String,
    val tableNumber: String,
    val address: String,
    val note: String,
    val estimatedMinutes: Int,
)
