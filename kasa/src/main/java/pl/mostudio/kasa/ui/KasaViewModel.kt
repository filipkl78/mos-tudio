package pl.mostudio.kasa.ui

import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import pl.mostudio.kasa.data.Catalog
import pl.mostudio.kasa.data.CompletedTransaction
import pl.mostudio.kasa.data.Line
import pl.mostudio.kasa.data.PaymentMethod
import pl.mostudio.kasa.data.Product
import pl.mostudio.kasa.data.SaleUnit
import pl.mostudio.kasa.data.Totals
import pl.mostudio.kasa.data.computeTotals
import pl.mostudio.kasa.data.itemCount

enum class Screen { Welcome, Shopping, Payment, Finished }

enum class PaymentState { ChooseMethod, WaitingForCard, EnterBlik, Processing, Approved, Declined }

sealed interface StaffAction {
    data class RemoveLine(val lineId: Long) : StaffAction
    data object VerifyAge : StaffAction
    data object CancelTransaction : StaffAction
    data object Help : StaffAction
}

/** Komunikat w pasku na górze ekranu zakupów. */
data class Notice(val text: String, val isError: Boolean = false, val id: Long = System.nanoTime())

class KasaViewModel : ViewModel() {

    var screen by mutableStateOf(Screen.Welcome)
        private set

    // ---------- Karta stałego klienta ----------
    var loyaltyActive by mutableStateOf(false)
        private set
    var loyaltyPhone by mutableStateOf("")
        private set
    var showLoyaltyDialog by mutableStateOf(false)
        private set

    fun openLoyalty() { showLoyaltyDialog = true }
    fun closeLoyalty() { showLoyaltyDialog = false }

    fun activateLoyalty(phone: String) {
        loyaltyPhone = phone
        loyaltyActive = true
        showLoyaltyDialog = false
        notice = Notice("Karta klienta dodana — naliczamy ceny z kartą")
        if (screen == Screen.Welcome) screen = Screen.Shopping
    }

    // ---------- Start ----------
    fun start() { screen = Screen.Shopping }

    // ---------- Koszyk / paragon ----------
    val lines = mutableStateListOf<Line>()
    private var nextLineId = 1L

    val totals: Totals by derivedStateOf { computeTotals(lines.toList(), loyaltyActive) }
    val count: Int by derivedStateOf { itemCount(lines) }

    /** Id ostatnio dodanej pozycji — do podświetlenia i przewinięcia listy. */
    var lastLineId by mutableStateOf<Long?>(null)
        private set

    var notice by mutableStateOf<Notice?>(null)
        private set

    fun clearNotice(n: Notice) { if (notice == n) notice = null }

    /** Zwiększany przy każdym udanym skanie — ekran odtwarza wtedy dźwięk. */
    var scanBeep by mutableIntStateOf(0)
        private set
    var errorBeep by mutableIntStateOf(0)
        private set

    var ageVerified by mutableStateOf(false)
        private set
    val needsAgeCheck: Boolean by derivedStateOf {
        !ageVerified && lines.any { it.product.ageRestricted }
    }

    private var lastScannedCode: String? = null
    private var lastScanTime = 0L

    /** Wywoływane przez kamerę — ten sam kod ignorujemy przez 2 s, żeby nie nabić podwójnie. */
    fun onCameraCode(code: String) {
        // Gdy otwarte jest okno (ważenie, PIN itp.), kamera nie nabija produktów.
        if (weighingProduct != null || pendingStaffAction != null || showStaffPanel ||
            showBagsDialog || showLoyaltyDialog
        ) return
        val now = System.currentTimeMillis()
        if (code == lastScannedCode && now - lastScanTime < 2000) return
        lastScannedCode = code
        lastScanTime = now
        enterCode(code)
    }

    /** Kod z kamery albo wpisany ręcznie. */
    fun enterCode(code: String): Boolean {
        if (screen != Screen.Shopping) return false
        val product = Catalog.findByCode(code)
        if (product == null) {
            errorBeep++
            notice = Notice("Nie znaleziono produktu o kodzie $code", isError = true)
            return false
        }
        selectProduct(product)
        return true
    }

    /** Wybór produktu z listy (bez kodu / wyszukiwarka) albo po zeskanowaniu. */
    fun selectProduct(product: Product) {
        if (product.unit == SaleUnit.Kilogram) {
            weighingProduct = product
        } else {
            addPiece(product)
        }
    }

    private fun addPiece(product: Product, quantity: Int = 1) {
        val index = lines.indexOfFirst { it.product.code == product.code && !it.isWeighed }
        val line = if (index >= 0) {
            lines[index].copy(quantity = lines[index].quantity + quantity).also { lines[index] = it }
        } else {
            Line(nextLineId++, product, quantity).also { lines.add(it) }
        }
        onAdded(line, product)
    }

    private fun onAdded(line: Line, product: Product) {
        lastLineId = line.id
        scanBeep++
        notice = if (product.ageRestricted && !ageVerified) {
            Notice("${product.name}: wymagane potwierdzenie wieku przez obsługę", isError = true)
        } else {
            Notice("Dodano: ${product.name}")
        }
    }

    fun increase(line: Line) {
        if (line.isWeighed) return
        addPiece(line.product)
    }

    // ---------- Ważenie ----------
    var weighingProduct by mutableStateOf<Product?>(null)
        private set

    fun cancelWeighing() { weighingProduct = null }

    fun confirmWeight(grams: Int) {
        val product = weighingProduct ?: return
        weighingProduct = null
        if (grams <= 0) return
        val line = Line(nextLineId++, product, grams = grams)
        lines.add(line)
        onAdded(line, product)
    }

    // ---------- Obsługa (PIN) ----------
    var pendingStaffAction by mutableStateOf<StaffAction?>(null)
        private set
    var showStaffPanel by mutableStateOf(false)
        private set

    fun requestStaff(action: StaffAction) { pendingStaffAction = action }
    fun cancelStaff() { pendingStaffAction = null }
    fun closeStaffPanel() { showStaffPanel = false }

    /** Zwraca false przy błędnym PIN-ie. */
    fun submitStaffPin(pin: String): Boolean {
        if (pin != Catalog.STAFF_PIN) return false
        val action = pendingStaffAction
        pendingStaffAction = null
        when (action) {
            is StaffAction.RemoveLine -> {
                val removed = lines.firstOrNull { it.id == action.lineId }
                lines.removeAll { it.id == action.lineId }
                if (removed != null) notice = Notice("Usunięto: ${removed.product.name}")
            }
            StaffAction.VerifyAge -> verifyAge()
            StaffAction.CancelTransaction -> resetAll()
            StaffAction.Help -> showStaffPanel = true
            null -> Unit
        }
        return true
    }

    private fun verifyAge() {
        ageVerified = true
        notice = Notice("Wiek potwierdzony przez obsługę")
    }

    // z panelu obsługi (PIN już podany)
    fun staffVerifyAge() { verifyAge(); showStaffPanel = false }
    fun staffCancelTransaction() { showStaffPanel = false; resetAll() }

    // ---------- Torby i przejście do płatności ----------
    var showBagsDialog by mutableStateOf(false)
        private set

    fun proceedToPayment() {
        if (lines.isEmpty()) return
        if (needsAgeCheck) {
            requestStaff(StaffAction.VerifyAge)
            return
        }
        if (lines.none { it.product.isBag }) {
            showBagsDialog = true
        } else {
            goToPayment()
        }
    }

    fun addBag(product: Product) { addPiece(product) }

    fun closeBagsAndPay() {
        showBagsDialog = false
        goToPayment()
    }

    fun dismissBags() { showBagsDialog = false }

    private fun goToPayment() {
        paymentState = PaymentState.ChooseMethod
        paymentMethod = null
        screen = Screen.Payment
    }

    fun backToShopping() {
        paymentJob?.cancel()
        screen = Screen.Shopping
    }

    // ---------- Płatność (symulacja terminala) ----------
    var paymentMethod by mutableStateOf<PaymentMethod?>(null)
        private set
    var paymentState by mutableStateOf(PaymentState.ChooseMethod)
        private set
    var paymentMessage by mutableStateOf("")
        private set
    private var paymentJob: Job? = null

    fun choosePayment(method: PaymentMethod) {
        paymentMethod = method
        paymentJob?.cancel()
        if (method == PaymentMethod.Blik) {
            paymentState = PaymentState.EnterBlik
        } else {
            paymentState = PaymentState.WaitingForCard
            paymentJob = viewModelScope.launch {
                delay(4000) // „klient zbliża kartę”
                process(approved = true, "Autoryzacja…")
            }
        }
    }

    /** Przycisk testowy — symuluje odrzucenie płatności kartą. */
    fun simulateDecline() {
        paymentJob?.cancel()
        paymentJob = viewModelScope.launch { process(approved = false, "Autoryzacja…") }
    }

    fun submitBlik(code: String) {
        if (code.length != 6) return
        paymentJob?.cancel()
        // Kod 000000 = odrzucenie (do testów)
        paymentJob = viewModelScope.launch {
            process(approved = code != "000000", "Potwierdź płatność w aplikacji banku")
        }
    }

    private suspend fun process(approved: Boolean, message: String) {
        paymentMessage = message
        paymentState = PaymentState.Processing
        delay(2500)
        if (approved) {
            paymentState = PaymentState.Approved
            delay(1500)
            finishTransaction()
        } else {
            paymentMessage = "Płatność odrzucona. Spróbuj ponownie lub wybierz inną metodę."
            paymentState = PaymentState.Declined
            errorBeep++
        }
    }

    fun retryPayment() {
        paymentState = PaymentState.ChooseMethod
        paymentMethod = null
    }

    // ---------- Zakończenie ----------
    var completed by mutableStateOf<CompletedTransaction?>(null)
        private set
    var secondsToReset by mutableIntStateOf(0)
        private set
    private var transactionNumber = 1
    private var resetJob: Job? = null

    private fun finishTransaction() {
        completed = CompletedTransaction(
            number = transactionNumber++,
            lines = lines.toList(),
            loyalty = loyaltyActive,
            totals = totals,
            method = paymentMethod ?: PaymentMethod.Card,
            timestamp = System.currentTimeMillis(),
        )
        screen = Screen.Finished
        resetJob?.cancel()
        resetJob = viewModelScope.launch {
            secondsToReset = 30
            while (secondsToReset > 0) {
                delay(1000)
                secondsToReset--
            }
            resetAll()
        }
    }

    /** Czyści wszystko i wraca do ekranu powitalnego — gotowe dla następnego klienta. */
    fun resetAll() {
        resetJob?.cancel()
        paymentJob?.cancel()
        lines.clear()
        loyaltyActive = false
        loyaltyPhone = ""
        ageVerified = false
        lastLineId = null
        notice = null
        weighingProduct = null
        pendingStaffAction = null
        showStaffPanel = false
        showBagsDialog = false
        showLoyaltyDialog = false
        paymentMethod = null
        paymentState = PaymentState.ChooseMethod
        completed = null
        lastScannedCode = null
        screen = Screen.Welcome
    }
}
