package pl.mostudio.kasa.ui

import android.app.Application
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateMapOf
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
import pl.mostudio.kasa.data.Amount
import pl.mostudio.kasa.data.Coupon
import pl.mostudio.kasa.data.Customer
import pl.mostudio.kasa.data.DefaultCatalog
import pl.mostudio.kasa.data.Employee
import pl.mostudio.kasa.data.GiftCard
import pl.mostudio.kasa.data.Grosze
import pl.mostudio.kasa.data.Line
import pl.mostudio.kasa.data.PaymentMethod
import pl.mostudio.kasa.data.PriceContext
import pl.mostudio.kasa.data.Product
import pl.mostudio.kasa.data.ReceiptContent
import pl.mostudio.kasa.data.ReceiptPdf
import pl.mostudio.kasa.data.Reward
import pl.mostudio.kasa.data.SaleItem
import pl.mostudio.kasa.data.SaleRecord
import pl.mostudio.kasa.data.Settings
import pl.mostudio.kasa.data.ShopData
import pl.mostudio.kasa.data.ShortDateLabel
import pl.mostudio.kasa.data.Totals
import pl.mostudio.kasa.data.Voucher
import pl.mostudio.kasa.data.computeTotals
import pl.mostudio.kasa.data.formatAmount
import pl.mostudio.kasa.data.formatNip
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.data.isValidNip
import pl.mostudio.kasa.data.itemCount
import pl.mostudio.kasa.data.paidShares
import pl.mostudio.kasa.server.PanelAsset
import pl.mostudio.kasa.server.PanelBridge
import pl.mostudio.kasa.server.PanelServer
import pl.mostudio.kasa.ui.i18n.Lang
import pl.mostudio.kasa.ui.i18n.S
import java.io.File
import kotlin.random.Random

enum class Screen { Welcome, Shopping, Payment, Finished, Inventory }

enum class ShopTab(val label: S) {
    Scan(S.TabScan), NoCode(S.TabNoCode), Search(S.TabSearch), MyCard(S.TabMyCard), Deposit(S.TabDeposit),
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
data class Speech(val text: String, val lang: Lang, val id: Long = System.nanoTime())

data class UnknownCode(val code: String, val time: Long)

class KasaViewModel(app: Application) : AndroidViewModel(app) {

    /** Dane sklepu zapisane na tablecie: produkty, magazyn, sprzedaż, bony, klienci, pracownicy, ustawienia. */
    val shop = ShopData(app.filesDir)
    val settings: Settings get() = shop.settings.value

    var screen by mutableStateOf(Screen.Welcome)
        private set
    var tab by mutableStateOf(ShopTab.Scan)
        private set

    // ---------- Język ----------
    var lang by mutableStateOf(Lang.PL)
        private set

    private fun tr(key: S, vararg args: Any?): String = key.get(lang, *args)

    fun selectLanguage(l: Lang) {
        lang = l
        activity()
        say(tr(S.SayLanguage))
    }

    fun selectTab(t: ShopTab) {
        activity()
        if (tab == t) return
        tab = t
        if (t == ShopTab.Deposit) say(tr(S.SayScanContainer))
    }

    // ---------- Dźwięk, mowa i komunikaty ----------
    var scanBeep by mutableIntStateOf(0)
        private set
    var errorBeep by mutableIntStateOf(0)
        private set
    var speech by mutableStateOf<Speech?>(null)
        private set

    private fun say(text: String) {
        if (settings.voiceEnabled) speech = Speech(text, lang)
    }

    var notice by mutableStateOf<Notice?>(null)
        private set

    fun clearNotice(n: Notice) { if (notice == n) notice = null }
    private fun info(text: String) { notice = Notice(text) }
    private fun error(text: String) {
        notice = Notice(text, isError = true)
        errorBeep++
    }

    // ---------- Czas i bezczynność ----------
    var startedAt by mutableStateOf<Long?>(null)
        private set

    /** Zmienia się co minutę — promocje godzinowe (happy hours) przeliczają się same. */
    var minuteTick by mutableIntStateOf(0)
        private set

    private var lastActivity = System.currentTimeMillis()

    /** Odliczanie okienka „Czy nadal tu jesteś?” (null = okienko schowane). */
    var stillHereSeconds by mutableStateOf<Int?>(null)
        private set

    /** Każdy dotyk ekranu i skan przesuwa licznik bezczynności. */
    fun activity() {
        lastActivity = System.currentTimeMillis()
        if (stillHereSeconds != null) stillHereSeconds = null
    }

    private fun tickSecond() {
        val now = System.currentTimeMillis()
        val minute = (now / 60_000).toInt()
        if (minute != minuteTick) minuteTick = minute
        val shopping = screen == Screen.Shopping ||
            (screen == Screen.Payment && paymentState in setOf(PaymentState.ChooseMethod, PaymentState.EnterBlik, PaymentState.Declined))
        val waitingForCustomer = shopping && !locked && pendingStaffAction == null && !showStaffPanel &&
            !settings.outOfOrder && settings.inactivitySeconds > 0
        if (!waitingForCustomer) {
            lastActivity = now
            stillHereSeconds = null
            return
        }
        val idle = ((now - lastActivity) / 1000).toInt()
        if (idle < settings.inactivitySeconds) return
        val left = STILL_HERE_SECONDS - (idle - settings.inactivitySeconds)
        if (left <= 0) {
            if (lines.isNotEmpty()) {
                shop.audit.add("Kasa", "Porzucone zakupy anulowane automatycznie (${formatPrice(totals.toPay)})", "kasa")
            }
            resetAll()
        } else {
            if (stillHereSeconds == null) say(tr(S.SayStillHere))
            stillHereSeconds = left
        }
    }

    // ---------- Karta stałego klienta i punkty ----------
    var loyaltyActive by mutableStateOf(false)
        private set
    var loyaltyPhone by mutableStateOf("")
        private set
    var showLoyaltyDialog by mutableStateOf(false)
        private set
    var customer by mutableStateOf<Customer?>(null)
        private set

    fun openLoyalty() { showLoyaltyDialog = true; activity() }
    fun closeLoyalty() { showLoyaltyDialog = false; activity() }

    fun activateLoyalty(phone: String) {
        if (phone.length != 9) return
        loyaltyPhone = phone
        loyaltyActive = true
        showLoyaltyDialog = false
        val existing = shop.customers.find(phone)
        customer = existing ?: shop.customers.join(phone)
        if (screen == Screen.Welcome) start()
        if (existing == null) {
            info(tr(S.NoticeCardNew, customer?.points ?: 0))
            say(tr(S.SayCardNew))
        } else {
            info(tr(S.NoticeCardBack, existing.points))
            say(tr(S.SayCardAdded))
        }
        activity()
    }

    fun rewardById(id: String?): Reward? = DefaultCatalog.rewards.firstOrNull { it.id == id }

    /** Punkty zarezerwowane na nagrody wybrane w tych zakupach. */
    val reservedPoints: Int by derivedStateOf {
        rewards.sumOf { it.points } + lines.mapNotNull { rewardById(it.rewardId) }.sumOf { it.points }
    }
    val availablePoints: Int get() = (customer?.points ?: 0) - reservedPoints
    val pointsToEarn: Int by derivedStateOf {
        if (!loyaltyActive) 0 else (totals.productsTotal / 100).coerceAtLeast(0) * settings.pointsPerZloty
    }

    fun redeemReward(r: Reward): Boolean {
        activity()
        if (!loyaltyActive || screen != Screen.Shopping) return false
        if (availablePoints < r.points) {
            error(tr(S.NoticeNotEnoughPoints))
            return false
        }
        if (r.productCode != null) {
            val p = shop.products.find(r.productCode) ?: return false
            val line = Line(nextLineId++, p, 1, rewardId = r.id)
            lines.add(line)
            lastLineId = line.id
        } else {
            if (rewards.any { it.id == r.id }) {
                error(tr(S.NoticeRewardAlready))
                return false
            }
            rewards.add(r)
        }
        scanBeep++
        info(tr(S.NoticeRewardAdded, r.name))
        say(tr(S.SayReward))
        return true
    }

    fun removeReward(r: Reward) {
        rewards.removeAll { it.id == r.id }
        activity()
    }

    fun start() {
        if (screen != Screen.Welcome || settings.outOfOrder) return
        screen = Screen.Shopping
        tab = ShopTab.Scan
        startedAt = System.currentTimeMillis()
        randomCheckDone = false
        activity()
        say(tr(S.SayWelcome))
    }

    // ---------- Koszyk ----------
    val lines = mutableStateListOf<Line>()
    val coupons = mutableStateListOf<Coupon>()
    val vouchers = mutableStateListOf<Voucher>()
    val giftCards = mutableStateListOf<GiftCard>()
    val rewards = mutableStateListOf<Reward>()
    private var nextLineId = 1L

    /** Zaokrąglenie kwoty na cel charytatywny. */
    var roundUp by mutableStateOf(false)
        private set

    /** NIP firmy na paragonie. */
    var buyerNip by mutableStateOf<String?>(null)
        private set
    var showNipDialog by mutableStateOf(false)
        private set

    val priceContext: PriceContext by derivedStateOf {
        minuteTick
        PriceContext(loyaltyActive, shop.promotions.all.toList(), System.currentTimeMillis())
    }

    val totals: Totals by derivedStateOf {
        computeTotals(lines.toList(), priceContext, coupons.toList(), rewards.toList(), vouchers.toList(),
            giftCards.toList(), roundUp && settings.charityEnabled)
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
    private var randomCheckDone = false

    // ---------- Nierozpoznane kody (panel pozwala dodać je jako produkty) ----------
    val unknownCodes = mutableStateListOf<UnknownCode>()
    private var unknownStreak = 0

    fun dismissUnknown(code: String) { unknownCodes.removeAll { it.code == code } }

    // ---------- Blokada transakcji ----------
    var locked by mutableStateOf(false)
        private set

    /** Powód blokady po polsku (panel, dziennik). */
    var lockReason by mutableStateOf("")
        private set

    /** Powód blokady do pokazania klientowi w jego języku (null = pokaż [lockReason]). */
    var lockReasonKey by mutableStateOf<S?>(null)
        private set

    fun lock(reason: String, who: String, source: String, key: S? = null) {
        if (locked) return
        locked = true
        lockReason = reason
        lockReasonKey = key
        weighingProduct = null
        showBagsDialog = false
        showLoyaltyDialog = false
        showNipDialog = false
        shop.audit.add(who, "Wstrzymano transakcję: $reason", source)
        say(tr(if (key == S.LockRandomCheck) S.SayRandomCheck else S.SayLocked))
    }

    private fun unlock(who: Employee, source: String) {
        if (!locked) return
        locked = false
        lockReason = ""
        lockReasonKey = null
        unknownStreak = 0
        shop.audit.add(who.name, "Odblokowano transakcję", source)
        info(tr(S.NoticeUnlocked))
        say(tr(S.SayUnlocked))
        activity()
    }

    // ---------- Skanowanie ----------
    /** Przednia albo tylna kamera tabletu. */
    var useFrontCamera by mutableStateOf(false)

    private var lastCameraCode: String? = null
    private var lastCameraTime = 0L

    private val inputBlocked: Boolean
        get() = screen != Screen.Shopping || locked || settings.outOfOrder || weighingProduct != null ||
            pendingStaffAction != null || showStaffPanel || showBagsDialog || showLoyaltyDialog ||
            issuedVoucher != null || showNipDialog || stillHereSeconds != null

    /** Kod z kamery. Ten sam kod ignorujemy przez chwilę, żeby nie nabić go podwójnie. */
    fun onCameraCode(code: String) {
        val now = System.currentTimeMillis()
        val pause = if (tab == ShopTab.Deposit || screen == Screen.Inventory) 2500 else 2000
        if (code == lastCameraCode && now - lastCameraTime < pause) return
        if (screen == Screen.Inventory) {
            lastCameraCode = code
            lastCameraTime = now
            if (inventoryWeighing == null) inventoryScan(code)
            return
        }
        if (inputBlocked) return
        lastCameraCode = code
        lastCameraTime = now
        if (tab == ShopTab.Deposit) addContainer(code) else enterCode(code)
    }

    /** Kod z czytnika kodów (pistoletu) podłączonego przez USB albo Bluetooth. */
    fun onHardwareScan(code: String) {
        activity()
        when (screen) {
            Screen.Welcome -> if (!settings.outOfOrder && !locked) {
                start()
                enterCode(code)
            }
            Screen.Shopping -> if (!inputBlocked) {
                if (tab == ShopTab.Deposit) addContainer(code) else enterCode(code)
            }
            Screen.Inventory -> if (inventoryWeighing == null) inventoryScan(code)
            else -> Unit
        }
    }

    /** Kod z kamery, czytnika albo wpisany: produkt, kupon, bon, karta podarunkowa albo etykieta „krótka data”. */
    fun enterCode(raw: String): Boolean {
        val code = raw.trim()
        if (code.isEmpty() || inputBlocked) return false
        activity()
        shop.vouchers.find(code)?.let { return applyVoucher(it) }
        shop.giftCards.find(code)?.let { return applyGiftCard(it) }
        shop.labels.find(code)?.let { return applyShortDate(it) }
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
        error(tr(S.NoticeUnknownCode, code))
        say(tr(S.SayUnknown))
        unknownCodes.removeAll { it.code == code }
        unknownCodes.add(UnknownCode(code, System.currentTimeMillis()))
        if (unknownCodes.size > 20) unknownCodes.removeAt(0)
        unknownStreak++
        if (unknownStreak >= settings.lockAfterUnknown) {
            unknownStreak = 0
            lock("Kilka nierozpoznanych kodów z rzędu", "Kasa", "kasa", S.LockUnknownCodes)
        }
    }

    fun applyCoupon(c: Coupon): Boolean {
        activity()
        if (screen != Screen.Shopping || locked) return false
        if (coupons.any { it.code == c.code }) {
            error(tr(S.NoticeCouponAlready))
            return false
        }
        if (c.loyaltyOnly && !loyaltyActive) {
            error(tr(S.NoticeCouponNeedsCard))
            say(tr(S.SayCouponNeedsCard))
            return false
        }
        coupons.add(c)
        scanBeep++
        info(tr(S.NoticeCouponAdded, c.name))
        say(tr(S.SayCoupon))
        return true
    }

    fun removeCoupon(c: Coupon) {
        coupons.removeAll { it.code == c.code }
        activity()
    }

    fun applyVoucher(v: Voucher): Boolean {
        val current = shop.vouchers.find(v.code) ?: v
        if (current.isUsed) {
            error(tr(S.NoticeVoucherUsed, current.number))
            say(tr(S.SayVoucherUsed))
            return false
        }
        if (vouchers.any { it.code == current.code }) {
            error(tr(S.NoticeVoucherAlready))
            return false
        }
        vouchers.add(current)
        scanBeep++
        info(tr(S.NoticeVoucherAdded, current.number, formatPrice(current.amount)))
        say(tr(S.SayVoucher))
        return true
    }

    fun removeVoucher(v: Voucher) {
        vouchers.removeAll { it.code == v.code }
        activity()
    }

    fun applyGiftCard(g: GiftCard): Boolean {
        val current = shop.giftCards.find(g.code) ?: g
        if (current.balance <= 0) {
            error(tr(S.NoticeGiftEmpty, current.number))
            return false
        }
        if (giftCards.any { it.code == current.code }) {
            error(tr(S.NoticeGiftAlready))
            return false
        }
        giftCards.add(current)
        scanBeep++
        info(tr(S.NoticeGiftAdded, current.number, formatPrice(current.balance)))
        say(tr(S.SayGiftCard))
        return true
    }

    fun removeGiftCard(g: GiftCard) {
        giftCards.removeAll { it.code == g.code }
        activity()
    }

    private fun applyShortDate(label: ShortDateLabel): Boolean {
        if (label.usedInSale != null) {
            error(tr(S.NoticeLabelUsed))
            return false
        }
        if (lines.any { it.shortDate?.code == label.code }) {
            error(tr(S.NoticeLabelAlready))
            return false
        }
        val product = shop.products.find(label.productCode)
        if (product == null) {
            unknownCode(label.code)
            return false
        }
        val line = Line(nextLineId++, product, 1, shortDate = label)
        lines.add(line)
        onAdded(line, product)
        return true
    }

    /** Wybór produktu z listy albo po zeskanowaniu. */
    fun selectProduct(product: Product) {
        activity()
        if (locked) return
        if (product.isWeighed) weighingProduct = product else addPiece(product)
    }

    private fun addPiece(product: Product, quantity: Int = 1) {
        val index = lines.indexOfFirst { it.product.code == product.code && !it.isWeighed && !it.isSpecial }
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
            notice = Notice(tr(S.NoticeAgeNeeded, product.name), isError = true)
            say(tr(S.SayAge))
        } else {
            info(tr(S.NoticeAdded, product.name))
        }
    }

    fun increase(line: Line) {
        if (!line.isWeighed && !line.isSpecial && !locked) addPiece(line.product)
    }

    /** Pozycje-nagrody (gratisy za punkty) klient może usunąć sam. */
    fun removeRewardLine(line: Line) {
        if (line.rewardId == null) return
        lines.removeAll { it.id == line.id }
        activity()
    }

    // ---------- Ważenie ----------
    var weighingProduct by mutableStateOf<Product?>(null)
        private set

    fun cancelWeighing() {
        weighingProduct = null
        activity()
    }

    fun confirmWeight(grams: Int) {
        val product = weighingProduct ?: return
        weighingProduct = null
        activity()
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
        activity()
        containers.add(code)
        scanBeep++
        info(tr(S.NoticeContainer, containers.size, formatPrice(settings.depositRate)))
    }

    fun clearContainers() {
        containers.clear()
        activity()
    }

    fun finishDepositReturn() {
        if (containers.isEmpty()) return
        val voucher = shop.vouchers.issue(containersValue, containers.size)
        shop.audit.add("Klient", "Zwrot opakowań: ${containers.size} szt. — bon nr ${voucher.number} na ${formatPrice(voucher.amount)}", "kasa")
        containers.clear()
        issuedVoucher = voucher
        activity()
        say(tr(S.SayVoucherIssued))
    }

    fun useIssuedVoucherNow() {
        val v = issuedVoucher ?: return
        issuedVoucher = null
        applyVoucher(v)
        tab = ShopTab.Scan
        activity()
    }

    fun keepIssuedVoucher() {
        val v = issuedVoucher ?: return
        issuedVoucher = null
        info(tr(S.NoticeVoucherKept, v.number))
        activity()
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
        if (action == StaffAction.Help) say(tr(S.SayHelp))
    }

    fun cancelStaff() {
        pendingStaffAction = null
        activity()
    }

    fun closeStaffPanel() {
        showStaffPanel = false
        staffEmployee = null
        activity()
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
                info(tr(S.NoticeRemoved, removed.product.name))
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
                info(tr(S.NoticeStaffComing))
                shop.audit.add(who.name, "Odpowiedziano na wezwanie obsługi", source)
            }
            StaffAction.Unlock -> unlock(who, source)
            StaffAction.EndOutOfOrder -> setOutOfOrder(false, who, source)
            null -> Unit
        }
        activity()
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
        info(tr(S.NoticeAgeConfirmed))
        say(tr(S.SayAgeConfirmed))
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
        error(tr(S.NoticeRejected))
        say(tr(S.SayRejected))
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
        if (on) say(tr(S.SayVoiceOn))
    }

    fun updateSettings(who: Employee, change: String, transform: (Settings) -> Settings) {
        shop.settings.update(transform)
        shop.audit.add(who.name, change, "panel")
    }

    // ---------- Torby, NIP, darowizna i przejście do płatności ----------
    var showBagsDialog by mutableStateOf(false)
        private set

    fun proceedToPayment() {
        activity()
        if (lines.isEmpty() || locked) return
        if (containers.isNotEmpty()) {
            // Klient zeskanował butelki, ale nie wziął bonu — odliczamy automatycznie.
            finishDepositReturn()
            useIssuedVoucherNow()
        }
        if (needsAgeCheck) {
            requestStaff(StaffAction.VerifyAge)
            say(tr(S.SayAgeWait))
            return
        }
        if (!randomCheckDone && settings.randomCheckEvery > 0) {
            randomCheckDone = true
            if (Random.nextInt(settings.randomCheckEvery) == 0) {
                lock("Losowa kontrola zakupów", "Kasa", "kasa", S.LockRandomCheck)
                return
            }
        }
        if (lines.none { it.product.isBag }) {
            showBagsDialog = true
            say(tr(S.SayBags))
        } else {
            goToPayment()
        }
    }

    fun addBag(product: Product) {
        addPiece(product)
        activity()
    }

    fun closeBagsAndPay() {
        showBagsDialog = false
        goToPayment()
    }

    fun dismissBags() {
        showBagsDialog = false
        activity()
    }

    fun toggleRoundUp() {
        roundUp = !roundUp
        activity()
    }

    fun openNip() { showNipDialog = true; activity() }
    fun closeNip() { showNipDialog = false; activity() }

    fun setNip(nip: String): Boolean {
        activity()
        if (!isValidNip(nip)) {
            error(tr(S.NoticeNipInvalid))
            return false
        }
        buyerNip = nip
        showNipDialog = false
        info(tr(S.NoticeNipSaved, formatNip(nip)))
        return true
    }

    fun clearNip() {
        buyerNip = null
        activity()
    }

    private fun goToPayment() {
        activity()
        if (totals.toPay <= 0) {
            // Całość pokryta bonami lub kartami podarunkowymi
            paymentMethod = PaymentMethod.VoucherOnly
            finishTransaction()
            return
        }
        paymentState = PaymentState.ChooseMethod
        paymentMethod = null
        screen = Screen.Payment
        say(tr(S.SayChoosePayment))
    }

    fun backToShopping() {
        paymentJob?.cancel()
        screen = Screen.Shopping
        activity()
    }

    // ---------- Płatność (terminal symulowany) ----------
    var paymentMethod by mutableStateOf<PaymentMethod?>(null)
        private set
    var paymentState by mutableStateOf(PaymentState.ChooseMethod)
        private set

    /** Komunikat w trakcie autoryzacji (w języku klienta). */
    var paymentMessage by mutableStateOf<S?>(null)
        private set
    private var paymentJob: Job? = null

    fun choosePayment(method: PaymentMethod) {
        activity()
        paymentMethod = method
        paymentJob?.cancel()
        when (method) {
            PaymentMethod.Blik -> {
                paymentState = PaymentState.EnterBlik
                say(tr(S.SayBlik))
            }
            PaymentMethod.Demo -> paymentJob = viewModelScope.launch {
                paymentState = PaymentState.Approved
                say(tr(S.SayDemoApproved))
                delay(1500)
                finishTransaction()
            }
            else -> {
                paymentState = PaymentState.WaitingForCard
                say(tr(if (method == PaymentMethod.Phone) S.SayTapPhone else S.SayTapCard))
                paymentJob = viewModelScope.launch {
                    delay(4000)
                    process(approved = true, S.Authorizing)
                }
            }
        }
    }

    /** Przycisk testowy (tryb demo) — symuluje odrzucenie płatności. */
    fun simulateDecline() {
        paymentJob?.cancel()
        paymentJob = viewModelScope.launch { process(approved = false, S.Authorizing) }
    }

    fun submitBlik(code: String) {
        if (code.length != 6) return
        activity()
        paymentJob?.cancel()
        // Kod 000000 = odrzucenie (do testów)
        paymentJob = viewModelScope.launch { process(approved = code != "000000", S.ConfirmInBank) }
    }

    private suspend fun process(approved: Boolean, message: S) {
        paymentMessage = message
        paymentState = PaymentState.Processing
        delay(2500)
        if (approved) {
            paymentState = PaymentState.Approved
            say(tr(S.SayApproved))
            delay(1500)
            finishTransaction()
        } else {
            paymentMessage = S.Declined
            paymentState = PaymentState.Declined
            errorBeep++
            say(tr(S.SayDeclined))
            activity()
        }
    }

    fun retryPayment() {
        paymentJob?.cancel()
        paymentState = PaymentState.ChooseMethod
        paymentMethod = null
        activity()
    }

    // ---------- Zakończenie transakcji ----------
    var completed by mutableStateOf<SaleRecord?>(null)
        private set

    /** Bon z reszty, gdy bony były warte więcej niż zakupy. */
    var completedVoucher by mutableStateOf<Voucher?>(null)
        private set

    /** Ocena zakupów (1–5) albo null, jeśli klient jeszcze nie ocenił. */
    var rating by mutableStateOf<Int?>(null)
        private set
    var secondsToReset by mutableIntStateOf(0)
        private set
    private var resetJob: Job? = null

    private fun finishTransaction() {
        val t = totals
        val ctx = priceContext
        val now = System.currentTimeMillis()
        val number = shop.sales.nextNumber
        val loyalty = loyaltyActive
        val demo = settings.demoMode || paymentMethod == PaymentMethod.Demo
        val shares = paidShares(lines, ctx, t.globalDiscount)
        val items = lines.mapIndexed { i, l ->
            SaleItem(
                code = l.product.code, name = l.product.name, emoji = l.product.emoji, amount = l.amount,
                isWeighed = l.isWeighed, unitPrice = l.product.price, regular = l.regularTotal,
                discounts = ctx.discounts(l).map { Amount(it.first, it.second) },
                paid = shares[i], deposit = l.depositTotal, vat = l.product.vat,
            )
        }
        var newVoucher: Voucher? = null
        var pointsEarned = 0
        var pointsUsed = 0
        var balance: Int? = null
        if (!demo) {
            if (t.voucherRemainder > 0) newVoucher = shop.vouchers.issue(t.voucherRemainder, 0)
            vouchers.forEach { shop.vouchers.markUsed(it.code, number) }
            giftCards.forEachIndexed { i, g -> shop.giftCards.charge(g.code, t.giftCards.getOrNull(i)?.value ?: 0) }
            lines.mapNotNull { it.shortDate }.forEach { shop.labels.markUsed(it.code, number) }
            if (loyalty) {
                pointsEarned = pointsToEarn
                pointsUsed = reservedPoints
                customer = shop.customers.recordPurchase(loyaltyPhone, t.toPay, pointsEarned, pointsUsed)
                balance = customer?.points
            }
        }
        val record = SaleRecord(
            number = number, timestamp = now, durationMs = now - (startedAt ?: now), approvals = approvals.toList(),
            items = items, regular = t.regular, lineDiscount = t.lineDiscount,
            coupons = t.coupons.filter { it.value > 0 }, deposits = t.deposits,
            vouchers = t.vouchers.filter { it.value > 0 }, toPay = t.toPay,
            method = (paymentMethod ?: PaymentMethod.Card).label, loyalty = loyalty, demo = demo, vat = t.vat,
            receiptKey = randomKey(), newVoucherCode = newVoucher?.code, newVoucherAmount = newVoucher?.amount ?: 0,
            bundles = t.bundles.filter { it.value > 0 }, rewards = t.rewards.filter { it.value > 0 },
            giftCards = t.giftCards.filter { it.value > 0 }, donation = t.donation,
            charity = if (t.donation > 0) settings.charityName else "", buyerNip = buyerNip,
            customer = if (loyalty) loyaltyPhone else null, pointsEarned = pointsEarned, pointsUsed = pointsUsed,
            pointsBalance = balance, kiosk = settings.kioskName,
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
        rating = null
        screen = Screen.Finished
        say(tr(S.SayThanks))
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

    fun rate(stars: Int) {
        val sale = completed ?: return
        shop.ratings.rate(sale.number, stars)
        rating = stars
        say(tr(S.SayRate))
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
        giftCards.clear()
        rewards.clear()
        containers.clear()
        approvals.clear()
        loyaltyActive = false
        loyaltyPhone = ""
        customer = null
        ageVerified = false
        lastLineId = null
        notice = null
        weighingProduct = null
        pendingStaffAction = null
        showStaffPanel = false
        staffEmployee = null
        showBagsDialog = false
        showLoyaltyDialog = false
        showNipDialog = false
        issuedVoucher = null
        paymentMethod = null
        paymentState = PaymentState.ChooseMethod
        paymentMessage = null
        completed = null
        completedVoucher = null
        rating = null
        roundUp = false
        buyerNip = null
        lastCameraCode = null
        locked = false
        lockReason = ""
        lockReasonKey = null
        unknownStreak = 0
        randomCheckDone = false
        stillHereSeconds = null
        startedAt = null
        inventoryBy = null
        inventoryCounts.clear()
        inventoryWeighing = null
        tab = ShopTab.Scan
        lang = Lang.PL
        screen = Screen.Welcome
    }

    // ---------- Inwentaryzacja (tryb obsługi) ----------
    var inventoryBy by mutableStateOf<Employee?>(null)
        private set

    /** Policzone ilości: kod produktu -> ilość (sztuki albo kilogramy). */
    val inventoryCounts = mutableStateMapOf<String, Double>()
    var inventoryLast by mutableStateOf<String?>(null)
        private set

    /** Produkt na wagę, dla którego wpisujemy ilość ręcznie. */
    var inventoryWeighing by mutableStateOf<Product?>(null)
        private set

    fun startInventory() {
        val who = staffEmployee ?: return
        showStaffPanel = false
        staffEmployee = null
        if (lines.isNotEmpty()) return
        inventoryBy = who
        inventoryCounts.clear()
        inventoryLast = null
        startedAt = null
        screen = Screen.Inventory
        shop.audit.add(who.name, "Rozpoczęto inwentaryzację", "kasa")
    }

    fun inventoryScan(code: String) {
        val p = shop.products.find(code)
        if (p == null) {
            notice = Notice("Nie ma produktu o kodzie $code", isError = true)
            errorBeep++
            return
        }
        if (p.isWeighed) {
            inventoryWeighing = p
            return
        }
        inventoryCounts[p.code] = (inventoryCounts[p.code] ?: 0.0) + 1
        inventoryLast = p.code
        scanBeep++
        notice = Notice("${p.name}: ${formatAmount(inventoryCounts[p.code] ?: 0.0, false)}")
    }

    fun inventoryPick(p: Product) {
        if (p.isWeighed) inventoryWeighing = p else inventoryScan(p.code)
    }

    fun setInventoryCount(code: String, value: Double) {
        if (value < 0) return
        inventoryCounts[code] = value
        inventoryLast = code
    }

    fun removeInventoryCount(code: String) { inventoryCounts.remove(code) }

    fun confirmInventoryWeight(kg: Double) {
        val p = inventoryWeighing ?: return
        inventoryWeighing = null
        if (kg >= 0) setInventoryCount(p.code, kg)
    }

    fun cancelInventoryWeight() { inventoryWeighing = null }

    fun finishInventory() {
        val who = inventoryBy ?: return
        val record = shop.applyInventory(inventoryCounts.toMap(), who)
        notice = Notice(
            if (record == null) "Inwentaryzacja zakończona bez zmian"
            else "Inwentaryzacja nr ${record.id} zapisana: ${record.lines.size} produktów"
        )
        inventoryBy = null
        inventoryCounts.clear()
        screen = Screen.Welcome
    }

    fun cancelInventory() {
        inventoryBy?.let { shop.audit.add(it.name, "Przerwano inwentaryzację", "kasa") }
        inventoryBy = null
        inventoryCounts.clear()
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
        viewModelScope.launch {
            while (true) {
                delay(1000)
                tickSecond()
            }
        }
    }

    override fun onCleared() {
        bridge.stop()
        super.onCleared()
    }

    companion object {
        /** Ile sekund trwa odliczanie „Czy nadal tu jesteś?” przed anulowaniem zakupów. */
        const val STILL_HERE_SECONDS = 20

        private fun loadPanelAssets(app: Application): Map<String, PanelAsset> {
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
