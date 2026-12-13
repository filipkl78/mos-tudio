package pl.mostudio.kasa.ui

import android.app.Application
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import io.ktor.http.ContentType
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import pl.mostudio.kasa.data.Coupon
import pl.mostudio.kasa.data.DefaultCatalog
import pl.mostudio.kasa.data.Employee
import pl.mostudio.kasa.data.Grosze
import pl.mostudio.kasa.data.Line
import pl.mostudio.kasa.data.PaymentMethod
import pl.mostudio.kasa.data.Product
import pl.mostudio.kasa.data.ReceiptContent
import pl.mostudio.kasa.data.ReceiptPdf
import pl.mostudio.kasa.data.SaleItem
import pl.mostudio.kasa.data.SaleRecord
import pl.mostudio.kasa.data.Settings
import pl.mostudio.kasa.data.ShopData
import pl.mostudio.kasa.data.Amount
import pl.mostudio.kasa.data.Totals
import pl.mostudio.kasa.data.Voucher
import pl.mostudio.kasa.data.computeTotals
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.data.itemCount
import pl.mostudio.kasa.data.paidShares
import pl.mostudio.kasa.server.PanelAsset
import pl.mostudio.kasa.server.PanelBridge
import pl.mostudio.kasa.server.PanelServer
import java.io.File

enum class Screen { Welcome, Shopping, Payment, Finished }

enum class ShopTab(val label: String) {
    Scan("📷 Skanuj"), NoCode("🥕 Bez kodu"), Search("🔍 Szukaj"), MyCard("💚 Moja karta"), Deposit("♻️ Kaucja"),
}

enum class PaymentState { ChooseMethod, WaitingForCard, EnterBlik, Processing, Approved, Declined }

sealed interface StaffAction {
    data class RemoveLine(val lineId: Long) : StaffAction
    data object VerifyAge : StaffAction
    data object CancelTransaction : StaffAction
    data object Help : StaffAction
    data object Unlock : StaffAction
    data object EndOutOfOrder : StaffAction
}

/** Komunikat w pasku na górze ekranu zakupów. */
data class Notice(val text: String, val isError: Boolean = false, val id: Long = System.nanoTime())

/** Komunikat głosowy do wypowiedzenia. */
data class Speech(val text: String, val id: Long = System.nanoTime())

data class UnknownCode(val code: String, val time: Long)

class KasaViewModel(app: Application) : AndroidViewModel(app) {

    /** Dane sklepu zapisane na tablecie: produkty, magazyn, sprzedaż, bony, pracownicy, ustawienia. */
    val shop = ShopData(app.filesDir)
    val settings: Settings get() = shop.settings.value

    var screen by mutableStateOf(Screen.Welcome)
        private set
    var tab by mutableStateOf(ShopTab.Scan)
        private set

    fun selectTab(t: ShopTab) {
        if (tab == t) return
        tab = t
        if (t == ShopTab.Deposit) say("Zeskanuj kod kreskowy butelki lub puszki.")
    }

    // ---------- Dźwięk, mowa i komunikaty ----------
    var scanBeep by mutableIntStateOf(0)
        private set
    var errorBeep by mutableIntStateOf(0)
        private set
    var speech by mutableStateOf<Speech?>(null)
        private set

    private fun say(text: String) {
        if (settings.voiceEnabled) speech = Speech(text)
    }

    var notice by mutableStateOf<Notice?>(null)
        private set

    fun clearNotice(n: Notice) { if (notice == n) notice = null }
    private fun info(text: String) { notice = Notice(text) }
    private fun error(text: String) {
        notice = Notice(text, isError = true)
        errorBeep++
    }

    // ---------- Licznik czasu transakcji ----------
    var startedAt by mutableStateOf<Long?>(null)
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
        if (phone.length != 9) return
        loyaltyPhone = phone
        loyaltyActive = true
        showLoyaltyDialog = false
        if (screen == Screen.Welcome) start()
        info("Karta klienta dodana — naliczamy ceny z kartą")
        say("Karta klienta została dodana.")
    }

    fun start() {
        if (screen != Screen.Welcome || settings.outOfOrder) return
        screen = Screen.Shopping
        tab = ShopTab.Scan
        startedAt = System.currentTimeMillis()
        say("Witamy. Zeskanuj pierwszy produkt.")
    }

    // ---------- Koszyk ----------
    val lines = mutableStateListOf<Line>()
    val coupons = mutableStateListOf<Coupon>()
    val vouchers = mutableStateListOf<Voucher>()
    private var nextLineId = 1L

    val totals: Totals by derivedStateOf {
        computeTotals(lines.toList(), loyaltyActive, coupons.toList(), vouchers.toList())
    }
    val count: Int by derivedStateOf { itemCount(lines) }

    /** Ostatnio dodana pozycja — do podświetlenia i przewinięcia listy. */
    var lastLineId by mutableStateOf<Long?>(null)
        private set

    var ageVerified by mutableStateOf(false)
        private set
    val needsAgeCheck: Boolean by derivedStateOf { !ageVerified && lines.any { it.product.ageRestricted } }

    /** Kto co zatwierdził w tej transakcji — trafia na paragon. */
    private val approvals = mutableListOf<String>()

    // ---------- Nierozpoznane kody (panel pozwala dodać je jako produkty) ----------
    val unknownCodes = mutableStateListOf<UnknownCode>()
    private var unknownStreak = 0

    fun dismissUnknown(code: String) { unknownCodes.removeAll { it.code == code } }

    // ---------- Blokada transakcji ----------
    var locked by mutableStateOf(false)
        private set
    var lockReason by mutableStateOf("")
        private set

    fun lock(reason: String, who: String, source: String) {
        if (locked) return
        locked = true
        lockReason = reason
        weighingProduct = null
        showBagsDialog = false
        showLoyaltyDialog = false
        shop.audit.add(who, "Wstrzymano transakcję: $reason", source)
        say("Transakcja wstrzymana. Poczekaj na obsługę.")
    }

    private fun unlock(who: Employee, source: String) {
        if (!locked) return
        locked = false
        lockReason = ""
        unknownStreak = 0
        shop.audit.add(who.name, "Odblokowano transakcję", source)
        info("Transakcja odblokowana przez obsługę")
        say("Możesz kontynuować zakupy.")
    }

    // ---------- Skanowanie ----------
    /** Przednia albo tylna kamera tabletu. */
    var useFrontCamera by mutableStateOf(false)

    private var lastCameraCode: String? = null
    private var lastCameraTime = 0L

    private val inputBlocked: Boolean
        get() = screen != Screen.Shopping || locked || settings.outOfOrder || weighingProduct != null ||
            pendingStaffAction != null || showStaffPanel || showBagsDialog || showLoyaltyDialog || issuedVoucher != null

    /** Kod z kamery. Ten sam kod ignorujemy przez chwilę, żeby nie nabić go podwójnie. */
    fun onCameraCode(code: String) {
        if (inputBlocked) return
        val now = System.currentTimeMillis()
        val pause = if (tab == ShopTab.Deposit) 2500 else 2000
        if (code == lastCameraCode && now - lastCameraTime < pause) return
        lastCameraCode = code
        lastCameraTime = now
        if (tab == ShopTab.Deposit) addContainer(code) else enterCode(code)
    }

    /** Kod z kamery albo wpisany ręcznie: produkt, kupon rabatowy albo bon kaucyjny. */
    fun enterCode(raw: String): Boolean {
        val code = raw.trim()
        if (code.isEmpty() || inputBlocked) return false
        shop.vouchers.find(code)?.let { return applyVoucher(it) }
        DefaultCatalog.coupons.firstOrNull { it.code == code }?.let { return applyCoupon(it) }
        val product = shop.products.find(code)
        if (product == null) {
            unknownCode(code)
            return false
        }
        unknownStreak = 0
        selectProduct(product)
        return true
    }

    private fun unknownCode(code: String) {
        error("Nie rozpoznano kodu $code")
        say("Nie rozpoznano produktu.")
        unknownCodes.removeAll { it.code == code }
        unknownCodes.add(UnknownCode(code, System.currentTimeMillis()))
        if (unknownCodes.size > 20) unknownCodes.removeAt(0)
        unknownStreak++
        if (unknownStreak >= settings.lockAfterUnknown) {
            unknownStreak = 0
            lock("Kilka nierozpoznanych kodów z rzędu", "Kasa", "kasa")
        }
    }

    fun applyCoupon(c: Coupon): Boolean {
        if (screen != Screen.Shopping || locked) return false
        if (coupons.any { it.code == c.code }) {
            error("Ten kupon jest już naliczony")
            return false
        }
        if (c.loyaltyOnly && !loyaltyActive) {
            error("Kupon tylko z kartą klienta — dodaj kartę w zakładce Moja karta")
            say("Ten kupon wymaga karty klienta.")
            return false
        }
        coupons.add(c)
        scanBeep++
        info("Kupon naliczony: ${c.name}")
        say("Kupon został naliczony.")
        return true
    }

    fun removeCoupon(c: Coupon) { coupons.removeAll { it.code == c.code } }

    fun applyVoucher(v: Voucher): Boolean {
        val current = shop.vouchers.find(v.code) ?: v
        if (current.isUsed) {
            error("Bon nr ${current.number} został już wykorzystany (paragon nr ${current.usedInSale})")
            say("Ten bon został już wykorzystany.")
            return false
        }
        if (vouchers.any { it.code == current.code }) {
            error("Ten bon jest już odliczony")
            return false
        }
        vouchers.add(current)
        scanBeep++
        info("Bon kaucyjny nr ${current.number}: odliczono ${formatPrice(current.amount)}")
        say("Bon kaucyjny został odliczony.")
        return true
    }

    fun removeVoucher(v: Voucher) { vouchers.removeAll { it.code == v.code } }

    /** Wybór produktu z listy albo po zeskanowaniu. */
    fun selectProduct(product: Product) {
        if (locked) return
        if (product.isWeighed) weighingProduct = product else addPiece(product)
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
        if (product.ageRestricted && !ageVerified) {
            notice = Notice("${product.name}: wymagane potwierdzenie wieku przez obsługę", isError = true)
            say("Produkt wymaga potwierdzenia wieku. Poczekaj na obsługę.")
        } else {
            info("Dodano: ${product.name}")
        }
    }

    fun increase(line: Line) {
        if (!line.isWeighed && !locked) addPiece(line.product)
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

    // ---------- System kaucyjny ----------
    /** Kody opakowań zeskanowanych w zakładce „Kaucja” (każdy kod = jedno opakowanie). */
    val containers = mutableStateListOf<String>()
    val containersValue: Grosze get() = containers.size * settings.depositRate

    /** Bon wydany po zakończeniu zwrotu — pokazywany w okienku. */
    var issuedVoucher by mutableStateOf<Voucher?>(null)
        private set

    fun addContainer(raw: String) {
        val code = raw.trim()
        if (code.isEmpty() || locked || screen != Screen.Shopping) return
        containers.add(code)
        scanBeep++
        info("Przyjęto opakowanie nr ${containers.size} (+${formatPrice(settings.depositRate)})")
    }

    fun clearContainers() { containers.clear() }

    fun finishDepositReturn() {
        if (containers.isEmpty()) return
        val voucher = shop.vouchers.issue(containersValue, containers.size)
        shop.audit.add("Klient", "Zwrot opakowań: ${containers.size} szt. — bon nr ${voucher.number} na ${formatPrice(voucher.amount)}", "kasa")
        containers.clear()
        issuedVoucher = voucher
        say("Bon kaucyjny został wydany. Możesz go odliczyć od zakupów albo zachować na później.")
    }

    fun useIssuedVoucherNow() {
        val v = issuedVoucher ?: return
        issuedVoucher = null
        applyVoucher(v)
        tab = ShopTab.Scan
    }

    fun keepIssuedVoucher() {
        val v = issuedVoucher ?: return
        issuedVoucher = null
        info("Bon nr ${v.number} zachowany — zeskanuj go przy kolejnych zakupach")
    }

    // ---------- Obsługa (PIN pracownika) ----------
    var pendingStaffAction by mutableStateOf<StaffAction?>(null)
        private set

    /** Rośnie przy każdej prośbie — panel zatwierdza tylko aktualną. */
    var staffRequestId by mutableIntStateOf(0)
        private set
    var showStaffPanel by mutableStateOf(false)
        private set

    /** Pracownik, który otworzył panel obsługi na kasie. */
    var staffEmployee by mutableStateOf<Employee?>(null)
        private set

    fun requestStaff(action: StaffAction) {
        staffRequestId++
        pendingStaffAction = action
        if (action == StaffAction.Help) say("Wezwano obsługę. Pracownik zaraz podejdzie.")
    }

    fun cancelStaff() { pendingStaffAction = null }

    fun closeStaffPanel() {
        showStaffPanel = false
        staffEmployee = null
    }

    /** PIN wpisany na kasie. Zwraca false przy błędnym PIN-ie. */
    fun submitStaffPin(pin: String): Boolean {
        val employee = shop.employees.byPin(pin) ?: return false
        val action = pendingStaffAction
        pendingStaffAction = null
        execute(action, employee, "kasa")
        return true
    }

    private fun execute(action: StaffAction?, who: Employee, source: String) {
        when (action) {
            is StaffAction.RemoveLine -> {
                val removed = lines.firstOrNull { it.id == action.lineId } ?: return
                lines.remove(removed)
                shop.audit.add(who.name, "Usunięto z koszyka: ${removed.product.name}", source)
                info("Usunięto: ${removed.product.name}")
            }
            StaffAction.VerifyAge -> verifyAge(who, source)
            StaffAction.CancelTransaction -> {
                shop.audit.add(who.name, "Anulowano transakcję (${formatPrice(totals.toPay)})", source)
                resetAll()
            }
            StaffAction.Help -> if (source == "kasa") {
                staffEmployee = who
                showStaffPanel = true
            } else {
                info("Obsługa jest w drodze 🙋")
                shop.audit.add(who.name, "Odpowiedziano na wezwanie obsługi", source)
            }
            StaffAction.Unlock -> unlock(who, source)
            StaffAction.EndOutOfOrder -> setOutOfOrder(false, who, source)
            null -> Unit
        }
    }

    /** Przyciski panelu obsługi na kasie (PIN już wpisany). */
    fun staffVerifyAge() {
        val who = staffEmployee ?: return
        verifyAge(who, "kasa")
        closeStaffPanel()
    }

    fun staffCancelTransaction() {
        val who = staffEmployee ?: return
        closeStaffPanel()
        execute(StaffAction.CancelTransaction, who, "kasa")
    }

    private fun verifyAge(who: Employee, source: String) {
        if (ageVerified) return
        ageVerified = true
        approvals += "Wiek potwierdził(a): ${who.name}"
        shop.audit.add(who.name, "Potwierdzono wiek klienta (alkohol)", source)
        info("Wiek potwierdzony przez obsługę")
        say("Wiek potwierdzony. Możesz kontynuować.")
    }

    // Wywołania z panelu na laptopie (zwracają komunikat dla panelu)
    fun panelApprove(requestId: Int, who: Employee): String {
        val action = pendingStaffAction
        if (requestId != staffRequestId || action == null) return "Ta prośba jest już nieaktualna"
        pendingStaffAction = null
        execute(action, who, "panel")
        return "Zatwierdzono"
    }

    fun panelReject(requestId: Int, who: Employee): String {
        if (requestId != staffRequestId || pendingStaffAction == null) return "Ta prośba jest już nieaktualna"
        pendingStaffAction = null
        shop.audit.add(who.name, "Odrzucono prośbę z kasy", "panel")
        error("Obsługa odrzuciła prośbę")
        say("Obsługa odrzuciła prośbę.")
        return "Odrzucono"
    }

    fun panelRemoveLine(lineId: Long, who: Employee): String {
        if (lines.none { it.id == lineId }) return "Nie ma takiej pozycji"
        execute(StaffAction.RemoveLine(lineId), who, "panel")
        return "Usunięto produkt z koszyka"
    }

    fun panelVerifyAge(who: Employee): String {
        if (!needsAgeCheck) return "Nie ma czego potwierdzać"
        verifyAge(who, "panel")
        return "Wiek potwierdzony"
    }

    fun panelCancel(who: Employee): String {
        if (screen != Screen.Shopping && screen != Screen.Payment) return "Brak aktywnej transakcji"
        execute(StaffAction.CancelTransaction, who, "panel")
        return "Transakcja anulowana"
    }

    fun panelLock(reason: String, who: Employee): String {
        if (screen != Screen.Shopping && screen != Screen.Payment) return "Brak aktywnej transakcji"
        if (locked) return "Transakcja jest już wstrzymana"
        lock(reason.ifBlank { "Wstrzymano przez obsługę" }, who.name, "panel")
        return "Transakcja wstrzymana"
    }

    fun panelUnlock(who: Employee): String {
        if (!locked) return "Kasa nie jest zablokowana"
        unlock(who, "panel")
        return "Odblokowano"
    }

    // ---------- Ustawienia kasy (z panelu obsługi na kasie albo z laptopa) ----------
    fun setOutOfOrder(on: Boolean, who: Employee, source: String, message: String? = null) {
        shop.settings.update { it.copy(outOfOrder = on, outOfOrderMessage = message ?: it.outOfOrderMessage) }
        shop.audit.add(who.name, if (on) "Włączono tryb awarii (kasa nieczynna)" else "Wyłączono tryb awarii", source)
        if (on) {
            pendingStaffAction = null
            showStaffPanel = false
            staffEmployee = null
        }
    }

    fun setDemoMode(on: Boolean, who: Employee, source: String) {
        shop.settings.update { it.copy(demoMode = on) }
        shop.audit.add(who.name, if (on) "Włączono tryb demonstracyjny" else "Wyłączono tryb demonstracyjny", source)
    }

    fun setVoice(on: Boolean, who: Employee, source: String) {
        shop.settings.update { it.copy(voiceEnabled = on) }
        shop.audit.add(who.name, if (on) "Włączono komunikaty głosowe" else "Wyłączono komunikaty głosowe", source)
        if (on) say("Komunikaty głosowe włączone.")
    }

    fun setDepositRate(rate: Grosze, who: Employee) {
        shop.settings.update { it.copy(depositRate = rate) }
        shop.audit.add(who.name, "Kaucja za opakowanie: ${formatPrice(rate)}", "panel")
    }

    // ---------- Torby i przejście do płatności ----------
    var showBagsDialog by mutableStateOf(false)
        private set

    fun proceedToPayment() {
        if (lines.isEmpty() || locked) return
        if (containers.isNotEmpty()) {
            // Klient zeskanował butelki, ale nie wziął bonu — odliczamy automatycznie.
            finishDepositReturn()
            useIssuedVoucherNow()
        }
        if (needsAgeCheck) {
            requestStaff(StaffAction.VerifyAge)
            say("Poczekaj na obsługę, która potwierdzi Twój wiek.")
            return
        }
        if (lines.none { it.product.isBag }) {
            showBagsDialog = true
            say("Czy potrzebujesz torby?")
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
        if (totals.toPay <= 0) {
            // Całość pokryta bonami
            paymentMethod = PaymentMethod.VoucherOnly
            finishTransaction()
            return
        }
        paymentState = PaymentState.ChooseMethod
        paymentMethod = null
        screen = Screen.Payment
        say("Wybierz formę płatności.")
    }

    fun backToShopping() {
        paymentJob?.cancel()
        screen = Screen.Shopping
    }

    // ---------- Płatność (terminal symulowany) ----------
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
        when (method) {
            PaymentMethod.Blik -> {
                paymentState = PaymentState.EnterBlik
                say("Wpisz kod BLIK.")
            }
            PaymentMethod.Demo -> paymentJob = viewModelScope.launch {
                paymentState = PaymentState.Approved
                say("Tryb demonstracyjny. Zakupy zatwierdzone bez płatności.")
                delay(1500)
                finishTransaction()
            }
            else -> {
                paymentState = PaymentState.WaitingForCard
                say(if (method == PaymentMethod.Phone) "Zbliż telefon lub zegarek do terminala." else "Zbliż lub włóż kartę do terminala.")
                paymentJob = viewModelScope.launch {
                    delay(4000)
                    process(approved = true, "Autoryzacja…")
                }
            }
        }
    }

    /** Przycisk testowy (tryb demo) — symuluje odrzucenie płatności. */
    fun simulateDecline() {
        paymentJob?.cancel()
        paymentJob = viewModelScope.launch { process(approved = false, "Autoryzacja…") }
    }

    fun submitBlik(code: String) {
        if (code.length != 6) return
        paymentJob?.cancel()
        // Kod 000000 = odrzucenie (do testów)
        paymentJob = viewModelScope.launch { process(approved = code != "000000", "Potwierdź płatność w aplikacji banku") }
    }

    private suspend fun process(approved: Boolean, message: String) {
        paymentMessage = message
        paymentState = PaymentState.Processing
        delay(2500)
        if (approved) {
            paymentState = PaymentState.Approved
            say("Płatność zaakceptowana.")
            delay(1500)
            finishTransaction()
        } else {
            paymentMessage = "Płatność odrzucona. Spróbuj ponownie lub wybierz inną metodę."
            paymentState = PaymentState.Declined
            errorBeep++
            say("Płatność odrzucona. Spróbuj ponownie.")
        }
    }

    fun retryPayment() {
        paymentJob?.cancel()
        paymentState = PaymentState.ChooseMethod
        paymentMethod = null
    }

    // ---------- Zakończenie transakcji ----------
    var completed by mutableStateOf<SaleRecord?>(null)
        private set

    /** Bon z reszty, gdy bony były warte więcej niż zakupy. */
    var completedVoucher by mutableStateOf<Voucher?>(null)
        private set
    var secondsToReset by mutableIntStateOf(0)
        private set
    private var resetJob: Job? = null

    private fun finishTransaction() {
        val t = totals
        val now = System.currentTimeMillis()
        val number = shop.sales.nextNumber
        val loyalty = loyaltyActive
        val shares = paidShares(lines, loyalty, t.couponDiscount)
        val items = lines.mapIndexed { i, l ->
            SaleItem(
                code = l.product.code, name = l.product.name, emoji = l.product.emoji, amount = l.amount,
                isWeighed = l.isWeighed, unitPrice = l.product.price, regular = l.regularTotal,
                discounts = l.discounts(loyalty).map { Amount(it.first, it.second) },
                paid = shares[i], deposit = l.depositTotal, vat = l.product.vat,
            )
        }
        val newVoucher = if (t.voucherRemainder > 0) shop.vouchers.issue(t.voucherRemainder, 0) else null
        vouchers.forEach { shop.vouchers.markUsed(it.code, number) }
        val demo = settings.demoMode || paymentMethod == PaymentMethod.Demo
        val record = SaleRecord(
            number = number, timestamp = now, durationMs = now - (startedAt ?: now), approvals = approvals.toList(),
            items = items, regular = t.regular, lineDiscount = t.lineDiscount,
            coupons = t.coupons.filter { it.value > 0 }, deposits = t.deposits,
            vouchers = t.vouchers.filter { it.value > 0 }, toPay = t.toPay,
            method = (paymentMethod ?: PaymentMethod.Card).label, loyalty = loyalty, demo = demo, vat = t.vat,
            receiptKey = randomKey(), newVoucherCode = newVoucher?.code, newVoucherAmount = newVoucher?.amount ?: 0,
        )
        shop.sales.add(record)
        if (!demo) {
            shop.products.adjustStocks(lines.groupBy { it.product.code }.mapValues { (_, ls) -> -ls.sumOf { it.amount } })
        }
        // E-paragon PDF zapisujemy w tle
        val file = shop.receiptFile(number)
        viewModelScope.launch(Dispatchers.IO) {
            runCatching { ReceiptPdf.write(ReceiptContent.forSale(record), file, barcode = "P$number") }
        }
        completed = record
        completedVoucher = newVoucher
        screen = Screen.Finished
        say("Dziękujemy za zakupy. Pamiętaj o zabraniu zakupów i paragonu.")
        resetJob?.cancel()
        resetJob = viewModelScope.launch {
            secondsToReset = 45
            while (secondsToReset > 0) {
                delay(1000)
                secondsToReset--
            }
            resetAll()
        }
    }

    private fun randomKey(): String = (1..8).map { "abcdefghjkmnpqrstuvwxyz23456789".random() }.joinToString("")

    /** Adres e-paragonu (PDF) do pobrania telefonem w tej samej sieci Wi-Fi. */
    fun receiptUrl(r: SaleRecord): String? = panelAddress?.let { "$it/paragon/${r.number}-${r.receiptKey}.pdf" }

    fun receiptFile(r: SaleRecord): File = shop.receiptFile(r.number)

    /** Czyści wszystko i wraca do ekranu powitalnego — gotowe dla następnego klienta. */
    fun resetAll() {
        resetJob?.cancel()
        paymentJob?.cancel()
        lines.clear()
        coupons.clear()
        vouchers.clear()
        containers.clear()
        approvals.clear()
        loyaltyActive = false
        loyaltyPhone = ""
        ageVerified = false
        lastLineId = null
        notice = null
        weighingProduct = null
        pendingStaffAction = null
        showStaffPanel = false
        staffEmployee = null
        showBagsDialog = false
        showLoyaltyDialog = false
        issuedVoucher = null
        paymentMethod = null
        paymentState = PaymentState.ChooseMethod
        completed = null
        completedVoucher = null
        lastCameraCode = null
        locked = false
        lockReason = ""
        unknownStreak = 0
        startedAt = null
        tab = ShopTab.Scan
        screen = Screen.Welcome
    }

    // ---------- Panel sklepu w przeglądarce ----------
    var panelAddress by mutableStateOf<String?>(null)
        private set
    var panelError by mutableStateOf<String?>(null)
        private set
    var panelsConnected by mutableIntStateOf(0)
        private set

    // Musi być na końcu klasy: most do panelu czyta pola zadeklarowane wyżej.
    private val bridge = PanelBridge(this, shop, viewModelScope, loadPanelAssets(app))

    init {
        bridge.start { panelError = it }
        // Adres IP może się zmienić (inne Wi-Fi) — odświeżamy co kilka sekund.
        viewModelScope.launch {
            while (true) {
                val ip = withContext(Dispatchers.IO) { PanelServer.localIpAddress() }
                panelAddress = ip?.let { "http://$it:${PanelBridge.PORT}" }
                panelsConnected = bridge.connectedPanels
                delay(3000)
            }
        }
    }

    override fun onCleared() {
        bridge.stop()
        super.onCleared()
    }

    private companion object {
        fun loadPanelAssets(app: Application): Map<String, PanelAsset> {
            val types = mapOf(
                "index.html" to ContentType.Text.Html,
                "app.js" to ContentType.Application.JavaScript,
                "style.css" to ContentType.Text.CSS,
            )
            return types.mapNotNull { (name, type) ->
                runCatching { name to PanelAsset(type, app.assets.open("panel/$name").use { it.readBytes() }) }.getOrNull()
            }.toMap()
        }
    }
}
