package pl.mostudio.kasa.ui

import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import android.app.Application
import androidx.compose.runtime.snapshotFlow
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import pl.mostudio.kasa.data.SalesStore
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.server.PanelServer
import java.io.File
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

class KasaViewModel(app: Application) : AndroidViewModel(app) {

    // ---------- Historia sprzedaży i panel w przeglądarce ----------
    private val sales = SalesStore(File(app.filesDir, "sales.json"))

    /** Zwiększany po każdej sprzedaży — panel przelicza wtedy statystyki. */
    private var salesVersion by mutableIntStateOf(0)

    var panelAddress by mutableStateOf<String?>(null)
        private set
    var panelError by mutableStateOf<String?>(null)
        private set
    var panelsConnected by mutableIntStateOf(0)
        private set

    private val panelServer: PanelServer? = runCatching {
        val html = app.assets.open("panel.html").bufferedReader().use { it.readText() }
        PanelServer(PANEL_PORT, html) { cmd -> withContext(Dispatchers.Main) { handlePanelCommand(cmd) } }
    }.getOrNull()

    override fun onCleared() {
        panelServer?.stop()
        super.onCleared()
    }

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

    /** Rośnie przy każdej nowej prośbie — panel zatwierdza tylko aktualną. */
    private var staffRequestId by mutableIntStateOf(0)

    fun requestStaff(action: StaffAction) {
        staffRequestId++
        pendingStaffAction = action
    }
    fun cancelStaff() { pendingStaffAction = null }
    fun closeStaffPanel() { showStaffPanel = false }

    /** Zwraca false przy błędnym PIN-ie. */
    fun submitStaffPin(pin: String): Boolean {
        if (pin != Catalog.STAFF_PIN) return false
        val action = pendingStaffAction
        pendingStaffAction = null
        executeStaffAction(action)
        return true
    }

    private fun executeStaffAction(action: StaffAction?) {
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
    private var transactionNumber = sales.nextNumber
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
        completed?.let { tx ->
            sales.add(SalesStore.fromTransaction(tx))
            salesVersion++
        }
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

    // ---------- Panel sklepu (przeglądarka na laptopie) ----------

    // Musi być na końcu klasy: korzysta z pól zadeklarowanych wyżej.
    init {
        viewModelScope.launch(Dispatchers.IO) {
            val server = panelServer
            if (server == null) {
                panelError = "Brak pliku panelu"
                return@launch
            }
            runCatching { server.start() }.onFailure { panelError = "Nie udało się uruchomić panelu: ${it.message}" }
        }
        // Każda zmiana stanu kasy od razu trafia do paneli w przeglądarce.
        viewModelScope.launch {
            snapshotFlow { panelStateJson() }.collectLatest { json ->
                panelServer?.publish(json)
            }
        }
        // Adres IP może się zmienić (inne Wi-Fi) — odświeżamy co kilka sekund.
        viewModelScope.launch {
            while (true) {
                val ip = withContext(Dispatchers.IO) { PanelServer.localIpAddress() }
                panelAddress = ip?.let { "http://$it:$PANEL_PORT" }
                panelsConnected = panelServer?.connectedPanels ?: 0
                delay(3000)
            }
        }
    }


    private fun handlePanelCommand(cmd: JSONObject) {
        when (cmd.optString("type")) {
            "approve" -> {
                if (cmd.optInt("requestId") != staffRequestId) return
                val action = pendingStaffAction ?: return
                pendingStaffAction = null
                if (action == StaffAction.Help) {
                    notice = Notice("Obsługa jest w drodze 🙋")
                } else {
                    executeStaffAction(action)
                }
            }
            "reject" -> {
                if (cmd.optInt("requestId") != staffRequestId || pendingStaffAction == null) return
                pendingStaffAction = null
                notice = Notice("Obsługa odrzuciła prośbę", isError = true)
                errorBeep++
            }
            "removeLine" -> {
                if (screen != Screen.Shopping) return
                val id = cmd.optLong("lineId")
                val removed = lines.firstOrNull { it.id == id } ?: return
                lines.removeAll { it.id == id }
                notice = Notice("Obsługa usunęła: ${removed.product.name}")
            }
            "verifyAge" -> if (screen == Screen.Shopping || screen == Screen.Payment) verifyAge()
            "cancelTransaction" -> if (screen == Screen.Shopping || screen == Screen.Payment) resetAll()
            "clearSales" -> {
                sales.clear()
                transactionNumber = 1
                salesVersion++
            }
        }
    }

    /** Pełny stan kasy dla panelu. Czyta stan Compose, więc każda zmiana wywołuje wysyłkę. */
    private fun panelStateJson(): String {
        salesVersion // odczyt = subskrypcja zmian historii
        val t = totals
        val loyalty = loyaltyActive
        val json = JSONObject()
        json.put("type", "state")
        json.put("screen", screen.name)
        json.put("loyalty", loyalty)
        json.put("needsAgeCheck", needsAgeCheck)
        json.put("count", count)
        json.put("lastLineId", lastLineId ?: -1)
        json.put("lines", JSONArray().apply {
            lines.forEach { l ->
                put(JSONObject().apply {
                    put("id", l.id)
                    put("name", l.product.name)
                    put("emoji", l.product.emoji)
                    put("detail", if (l.isWeighed) "%d,%03d kg".format(l.grams / 1000, l.grams % 1000) else "${l.quantity} szt.")
                    put("total", formatPrice(l.total(loyalty)))
                    put("discounts", JSONArray().apply {
                        l.discounts(loyalty).forEach { (label, amount) -> put("$label ${formatPrice(-amount)}") }
                    })
                    put("age", l.product.ageRestricted)
                })
            }
        })
        json.put("totals", JSONObject().apply {
            put("regular", formatPrice(t.regular))
            put("discount", if (t.discount > 0) formatPrice(-t.discount) else "")
            put("toPay", formatPrice(t.toPay))
        })
        val pending = pendingStaffAction
        json.put("request", if (pending == null) JSONObject.NULL else JSONObject().apply {
            put("id", staffRequestId)
            put("kind", pending.javaClass.simpleName)
            put("label", when (pending) {
                is StaffAction.RemoveLine -> "Usunięcie produktu: " +
                    (lines.firstOrNull { it.id == pending.lineId }?.product?.name ?: "?")
                StaffAction.VerifyAge -> "Weryfikacja wieku (alkohol 18+)"
                StaffAction.CancelTransaction -> "Anulowanie całych zakupów"
                StaffAction.Help -> "Klient wzywa pomocy"
            })
        })
        json.put("payment", JSONObject().apply {
            put("state", paymentState.name)
            put("method", paymentMethod?.label ?: "")
        })

        // Statystyki sprzedaży
        val today = sales.today()
        val todaySum = today.sumOf { it.total }
        json.put("stats", JSONObject().apply {
            put("todayRevenue", formatPrice(todaySum))
            put("todayCount", today.size)
            put("todayAvg", if (today.isEmpty()) formatPrice(0) else formatPrice(todaySum / today.size))
            put("todaySavings", formatPrice(today.sumOf { it.discount }))
            put("allRevenue", formatPrice(sales.all.sumOf { it.total }))
            put("allCount", sales.all.size)
            put("top", JSONArray().apply {
                sales.topProducts(today).forEach { p ->
                    put(JSONObject().apply {
                        put("name", p.name)
                        put("emoji", p.emoji)
                        put("amount", if (p.isWeighed) "%.3f kg".format(p.amount).replace('.', ',') else "${p.amount.toInt()} szt.")
                        put("revenue", formatPrice(p.revenue))
                    })
                }
            })
            put("recent", JSONArray().apply {
                sales.all.takeLast(15).reversed().forEach { r ->
                    put(JSONObject().apply {
                        put("number", r.number)
                        put("time", r.timestamp)
                        put("total", formatPrice(r.total))
                        put("method", r.method)
                        put("loyalty", r.loyalty)
                        put("items", r.items.size)
                    })
                }
            })
        })
        json.put("sentAt", System.currentTimeMillis())
        return json.toString()
    }

    companion object {
        const val PANEL_PORT = 8080
    }
}
