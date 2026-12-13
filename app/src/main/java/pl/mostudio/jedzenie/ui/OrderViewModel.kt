package pl.mostudio.jedzenie.ui

import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import pl.mostudio.jedzenie.data.CartItem
import pl.mostudio.jedzenie.data.Category
import pl.mostudio.jedzenie.data.Dish
import pl.mostudio.jedzenie.data.DishOption
import pl.mostudio.jedzenie.data.MenuRepository
import pl.mostudio.jedzenie.data.OrderStage
import pl.mostudio.jedzenie.data.OrderType
import pl.mostudio.jedzenie.data.PaymentMethod
import pl.mostudio.jedzenie.data.PlacedOrder
import pl.mostudio.jedzenie.data.PriceSummary

enum class Screen { Menu, Cart, Checkout, Status }

class OrderViewModel : ViewModel() {

    val categories: List<Category> = MenuRepository.categories

    // --- Nawigacja ---
    var screen by mutableStateOf(Screen.Menu)
        private set

    fun goTo(target: Screen) { screen = target }

    fun back() {
        screen = when (screen) {
            Screen.Menu -> Screen.Menu
            Screen.Cart -> Screen.Menu
            Screen.Checkout -> Screen.Menu
            Screen.Status -> Screen.Status // po złożeniu zamówienia nie cofamy się
        }
    }

    // --- Menu ---
    /** null = "Polecane" (popularne dania ze wszystkich kategorii). */
    var selectedCategoryId by mutableStateOf<String?>(null)
        private set
    var searchQuery by mutableStateOf("")
        private set

    fun selectCategory(id: String?) { selectedCategoryId = id; searchQuery = "" }
    fun updateSearch(query: String) { searchQuery = query }

    val visibleDishes: List<Dish> by derivedStateOf {
        val q = searchQuery.trim()
        when {
            q.isNotEmpty() -> MenuRepository.dishes.filter {
                it.name.contains(q, ignoreCase = true) || it.description.contains(q, ignoreCase = true)
            }
            selectedCategoryId == null -> MenuRepository.dishes.filter { it.popular }
            else -> MenuRepository.dishes.filter { it.categoryId == selectedCategoryId }
        }
    }

    val sectionTitle: String by derivedStateOf {
        when {
            searchQuery.isNotBlank() -> "Wyniki wyszukiwania"
            selectedCategoryId == null -> "Polecane"
            else -> categories.first { it.id == selectedCategoryId }.name
        }
    }

    // --- Szczegóły dania ---
    var dishInDialog by mutableStateOf<Dish?>(null)
        private set

    fun openDish(dish: Dish) { dishInDialog = dish }
    fun closeDish() { dishInDialog = null }

    // --- Koszyk ---
    val cart = mutableStateListOf<CartItem>()

    val itemCount: Int by derivedStateOf { cart.sumOf { it.quantity } }

    fun addToCart(dish: Dish, options: List<DishOption>, quantity: Int, note: String) {
        val newItem = CartItem(dish, options, quantity, note.trim())
        val index = cart.indexOfFirst { it.key == newItem.key }
        if (index >= 0) {
            val existing = cart[index]
            cart[index] = existing.copy(quantity = existing.quantity + quantity)
        } else {
            cart.add(newItem)
        }
        dishInDialog = null
    }

    fun changeQuantity(item: CartItem, delta: Int) {
        val index = cart.indexOfFirst { it.key == item.key }
        if (index < 0) return
        val newQty = cart[index].quantity + delta
        if (newQty <= 0) cart.removeAt(index) else cart[index] = cart[index].copy(quantity = newQty)
    }

    fun removeFromCart(item: CartItem) { cart.removeAll { it.key == item.key } }

    // --- Rabat ---
    var promoCode by mutableStateOf("")
        private set
    var appliedPromoPercent by mutableStateOf(0)
        private set
    var promoMessage by mutableStateOf<String?>(null)
        private set

    fun updatePromo(code: String) { promoCode = code.uppercase(); promoMessage = null }

    fun applyPromo() {
        val percent = MenuRepository.promoCodes[promoCode.trim()]
        if (percent != null) {
            appliedPromoPercent = percent
            promoMessage = "Naliczono rabat $percent%"
        } else {
            appliedPromoPercent = 0
            promoMessage = "Nieprawidłowy kod"
        }
    }

    // --- Dane zamówienia ---
    var orderType by mutableStateOf(OrderType.DineIn)
        private set
    var payment by mutableStateOf(PaymentMethod.Blik)
        private set
    var customerName by mutableStateOf("")
    var phone by mutableStateOf("")
    var address by mutableStateOf("")
    var tableNumber by mutableStateOf("")
    var orderNote by mutableStateOf("")

    fun selectOrderType(type: OrderType) { orderType = type }
    fun selectPayment(method: PaymentMethod) { payment = method }

    val summary: PriceSummary by derivedStateOf {
        val subtotal = cart.sumOf { it.total }
        val discount = subtotal * appliedPromoPercent / 100
        val deliveryFee =
            if (orderType == OrderType.Delivery && subtotal - discount < MenuRepository.FREE_DELIVERY_FROM && subtotal > 0)
                MenuRepository.DELIVERY_FEE
            else 0
        PriceSummary(subtotal, discount, deliveryFee)
    }

    /** Lista błędów formularza; pusta = można złożyć zamówienie. */
    val validationErrors: List<String> by derivedStateOf {
        buildList {
            if (cart.isEmpty()) add("Koszyk jest pusty")
            if (customerName.isBlank()) add("Podaj imię")
            when (orderType) {
                OrderType.DineIn -> if (tableNumber.isBlank()) add("Podaj numer stolika")
                OrderType.Pickup -> if (!isPhoneValid()) add("Podaj poprawny numer telefonu (9 cyfr)")
                OrderType.Delivery -> {
                    if (!isPhoneValid()) add("Podaj poprawny numer telefonu (9 cyfr)")
                    if (address.isBlank()) add("Podaj adres dostawy")
                }
            }
        }
    }

    private fun isPhoneValid(): Boolean = phone.filter { it.isDigit() }.length == 9

    // --- Złożone zamówienie ---
    var placedOrder by mutableStateOf<PlacedOrder?>(null)
        private set
    var orderStage by mutableStateOf(OrderStage.Received)
        private set
    var isSubmitting by mutableStateOf(false)
        private set

    private var trackingJob: Job? = null
    private var nextOrderNumber = 101

    fun placeOrder() {
        if (validationErrors.isNotEmpty() || isSubmitting) return
        isSubmitting = true
        viewModelScope.launch {
            delay(1200) // symulacja wysyłki do restauracji / płatności
            val order = PlacedOrder(
                number = nextOrderNumber++,
                items = cart.toList(),
                type = orderType,
                payment = payment,
                summary = summary,
                customerName = customerName.trim(),
                tableNumber = tableNumber.trim(),
                address = address.trim(),
                note = orderNote.trim(),
                estimatedMinutes = if (orderType == OrderType.Delivery) 45 else 20,
            )
            placedOrder = order
            orderStage = OrderStage.Received
            isSubmitting = false
            screen = Screen.Status
            simulateProgress()
        }
    }

    /** Demo: zamówienie samo przechodzi przez kolejne etapy. */
    private fun simulateProgress() {
        trackingJob?.cancel()
        trackingJob = viewModelScope.launch {
            for (stage in OrderStage.entries.drop(1)) {
                delay(6000)
                orderStage = stage
            }
        }
    }

    /** Czyści koszyk i formularz — gotowe dla następnego klienta (tryb kiosku). */
    fun startNewOrder() {
        trackingJob?.cancel()
        cart.clear()
        placedOrder = null
        orderStage = OrderStage.Received
        promoCode = ""
        appliedPromoPercent = 0
        promoMessage = null
        customerName = ""
        phone = ""
        address = ""
        tableNumber = ""
        orderNote = ""
        selectedCategoryId = null
        searchQuery = ""
        screen = Screen.Menu
    }
}
