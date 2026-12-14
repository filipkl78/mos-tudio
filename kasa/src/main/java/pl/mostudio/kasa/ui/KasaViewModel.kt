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
import pl.mostudio.kasa.data.Dates
import pl.mostudio.kasa.data.Denomination
import pl.mostudio.kasa.data.KidsProgress
import pl.mostudio.kasa.data.KidsTask
import pl.mostudio.kasa.data.MobileBasket
import pl.mostudio.kasa.data.CashierMath
import pl.mostudio.kasa.data.Outbox
import pl.mostudio.kasa.data.TelegramShopActions
import pl.mostudio.kasa.data.ProduceTracker
import pl.mostudio.kasa.data.QueueTicket
import pl.mostudio.kasa.data.cashTotal
import pl.mostudio.kasa.data.progress
import pl.mostudio.kasa.data.withCash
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
import pl.mostudio.kasa.server.PeerDiscovery
import pl.mostudio.kasa.ui.i18n.Lang
import pl.mostudio.kasa.ui.i18n.S
import java.io.File
import kotlin.math.roundToInt
import kotlin.random.Random

enum class Screen { Welcome, Shopping, Payment, Finished, Inventory, Teach }

enum class ShopTab(val label: S) {
    Scan(S.TabScan), NoCode(S.TabNoCode), Search(S.TabSearch), MyCard(S.TabMyCard), Deposit(S.TabDeposit),
}

/** Okienka kasy pracownika. */
enum class CashierDialog { Search, Return, Cashback, Report, EReceipt }

enum class PaymentState { ChooseMethod, WaitingForCard, EnterBlik, InsertCash, CashChange, Processing, Approved, Declined }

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

    /** Powiadomienia na telefon kierownika i raport dnia do Arkuszy Google. */
    val outbox = Outbox(shop, viewModelScope)

    /** Polecenia z Telegrama: „Zamów towar”, braki, sprzedaż dzisiaj. */
    private val telegramActions = TelegramShopActions(shop) { outbox.report(Dates.dayKey(System.currentTimeMillis())).message() }

    /** Zmienia się, gdy w panelu wgrano albo usunięto logo sklepu. */
    var logoVersion by mutableIntStateOf(if (shop.logoFile.exists()) 1 else 0)
        private set

    /** Logo sklepu (JPEG z panelu) albo null — powrót do emoji. */
    fun setStoreLogo(jpeg: ByteArray?, who: Employee) {
        if (jpeg == null) shop.logoFile.delete() else shop.logoFile.writeBytes(jpeg)
        logoVersion = if (jpeg == null) 0 else logoVersion + 1
        shop.audit.add(who.name, if (jpeg == null) "Usunięto logo sklepu" else "Zmieniono logo sklepu", "panel")
    }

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

    /** Kategoria wybrana w liście artykułów („Owoce i warzywa”, „Pieczywo”…); null = wszystkie. */
    var pickerCategory by mutableStateOf<String?>(null)
        private set

    fun openPicker(category: String?) {
        pickerCategory = category
        selectTab(ShopTab.NoCode)
    }

    /** Zachęta do wsparcia celu charytatywnego na początku zakupów (jak w sklepie). */
    var showCharityInfo by mutableStateOf(false)
        private set

    fun closeCharityInfo() {
        showCharityInfo = false
        activity()
    }

    // ---------- Dźwięk, mowa i komunikaty ----------
    var scanBeep by mutableIntStateOf(0)
        private set
    var errorBeep by mutableIntStateOf(0)
        private set
    var speech by mutableStateOf<Speech?>(null)
        private set

    private fun say(text: String) {
        if (settings.voiceEnabled && !cashierMode) speech = Speech(text, lang)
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
        if (minute != minuteTick) {
            minuteTick = minute
            outbox.onMinute(now)
            outbox.ensureBot(telegramActions)
        }
        val shopping = screen == Screen.Shopping ||
            (screen == Screen.Payment && paymentState in setOf(PaymentState.ChooseMethod, PaymentState.EnterBlik, PaymentState.Declined, PaymentState.InsertCash))
        val waitingForCustomer = shopping && !locked && pendingStaffAction == null && !showStaffPanel &&
            !settings.outOfOrder && settings.inactivitySeconds > 0 && !cashierMode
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

    /** Numer karty: 9 cyfr (Polska, +48) albo pełny numer z kierunkowym, np. +380501234567. */
    fun activateLoyalty(phone: String) {
        if (!phone.matches(Regex("\\d{9}")) && !phone.matches(Regex("\\+\\d{8,15}"))) return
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
        val task = if (settings.kidsMode) ensureKidsTask() else null
        say(tr(S.SayWelcome) + (task?.let { " " + tr(S.SayKidsTask, it.describe(lang)) } ?: ""))
        showCharityInfo = settings.charityEnabled && settings.charityPopup && !settings.kidsMode
    }

    // ---------- Tryb dla dzieci ----------
    /** Produkty, które mają teraz rabat dla każdego (do zadań „kup w promocji”). */
    private fun promoCodes(): Set<String> {
        val now = System.currentTimeMillis()
        val running = shop.promotions.all.filter { it.isRunning(now) && !it.loyaltyOnly }
        return shop.products.all.filter { p -> p.promo != null || running.any { it.appliesTo(p) } }.map { it.code }.toSet()
    }

    fun ensureKidsTask(): KidsTask = shop.kids.currentTask(shop.products.all, promoCodes())

    fun kidsNewTask() {
        activity()
        val t = shop.kids.newTask(shop.products.all, promoCodes())
        say(tr(S.SayKidsTask, t.describe(lang)))
    }

    /** Jak idzie zadanie w bieżących zakupach. */
    val kidsProgress: KidsProgress? by derivedStateOf {
        val task = shop.kids.task
        if (!settings.kidsMode || task == null) null
        else task.progress(lines, totals.toPay, lines.count { priceContext.discounts(it).isNotEmpty() })
    }

    var showAlbum by mutableStateOf(false)
        private set

    fun openAlbum() { showAlbum = true; activity() }
    fun closeAlbum() { showAlbum = false; activity() }

    // ---------- Samouczek ----------
    /** Krok samouczka (0–4) albo null, gdy schowany. */
    var tutorialStep by mutableStateOf<Int?>(null)
        private set

    fun openTutorial() = showTutorialStep(0)

    fun showTutorialStep(step: Int) {
        activity()
        tutorialStep = step.coerceIn(0, TUTORIAL_STEPS.lastIndex)
        val (title, body) = TUTORIAL_STEPS[tutorialStep!!]
        say(tr(title) + ". " + tr(body))
    }

    fun closeTutorial(startShopping: Boolean = false) {
        tutorialStep = null
        if (startShopping) start() else activity()
    }

    // ---------- Numerki (kolejka do stanowiska) ----------
    /** Numerek właśnie wydany klientowi (okienko na ekranie). */
    var ticket by mutableStateOf<QueueTicket?>(null)
        private set

    /** Numerek właśnie wezwany z panelu (duży napis na kasie przez kilka sekund). */
    var calledTicket by mutableStateOf<QueueTicket?>(null)
        private set
    private var ticketJob: Job? = null
    private var callJob: Job? = null

    fun ticketLabel(t: QueueTicket): String = t.label(settings.queuePrefix)

    private fun ticketSpeech(t: QueueTicket): String = settings.queuePrefix + " " + t.number

    fun takeTicket() {
        if (!settings.queueEnabled || settings.outOfOrder) return
        val t = shop.queue.take(System.currentTimeMillis())
        ticket = t
        say(tr(S.SayTicket, ticketSpeech(t)))
        ticketJob?.cancel()
        ticketJob = viewModelScope.launch {
            delay(12_000)
            ticket = null
        }
    }

    fun closeTicket() {
        ticketJob?.cancel()
        ticket = null
    }

    /** Panel wzywa następny numerek do stanowiska [counter]. */
    fun callNextTicket(counter: Int, who: Employee): String {
        val t = shop.queue.callNext(counter, System.currentTimeMillis()) ?: return "Nikt nie czeka w kolejce"
        announceTicket(t)
        shop.audit.add(who.name, "Wezwano numerek ${ticketLabel(t)} do stanowiska $counter", "panel")
        return "Wezwano ${ticketLabel(t)}"
    }

    fun recallTicket(who: Employee): String {
        val t = shop.queue.lastCalled ?: return "Jeszcze nikogo nie wezwano"
        announceTicket(t)
        return "Ponownie wezwano ${ticketLabel(t)}"
    }

    fun clearQueue(who: Employee): String {
        shop.queue.clear(System.currentTimeMillis())
        shop.audit.add(who.name, "Wyczyszczono kolejkę numerków", "panel")
        return "Kolejka wyczyszczona"
    }

    private fun announceTicket(t: QueueTicket) {
        calledTicket = t
        val text = S.CallTicket.get(Lang.PL, ticketSpeech(t), t.counter)
        if (settings.voiceEnabled) speech = Speech(text, Lang.PL)
        callJob?.cancel()
        callJob = viewModelScope.launch {
            delay(9_000)
            calledTicket = null
        }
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
        if (source == "kasa") outbox.staffCall("${settings.kioskName}: kasa wstrzymana — $reason")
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
            issuedVoucher != null || showNipDialog || stillHereSeconds != null || showCharityInfo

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
        if (cashierMode) {
            if (cashier != null && screen == Screen.Shopping) cashierCode(code)
            return
        }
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
        if (code.length == 13 && code.startsWith("25")) {
            val basket = shop.mobileBaskets.find(code)
            if (basket != null) return importMobileBasket(basket)
            if (shop.mobileBaskets.all.any { it.code == code }) {
                error(tr(S.NoticeMobileMissing))
                return false
            }
        }
        val product = shop.products.find(code)
        if (product == null) {
            unknownCode(code)
            return false
        }
        unknownStreak = 0
        selectProduct(product)
        return true
    }

    // ---------- Skanuj i kupuj telefonem ----------
    /** Koszyki z telefonu dodane w tych zakupach (oznaczane jako opłacone po płatności). */
    private val mobileBaskets = mutableListOf<String>()

    private fun importMobileBasket(b: MobileBasket): Boolean {
        if (b.code in mobileBaskets) {
            info(tr(S.NoticeMobileAlready))
            return false
        }
        val products = b.lines.mapNotNull { (code, qty) -> shop.products.find(code)?.let { it to qty } }
        val limit = settings.expressLimit
        if (limit > 0 && expressCount + products.filter { !it.first.isBag }.sumOf { it.second } > limit) {
            error(tr(S.ExpressFull, limit))
            say(tr(S.SayExpressFull))
            return false
        }
        unknownStreak = 0
        mobileBaskets += b.code
        products.forEach { (p, qty) -> addPiece(p, qty) }
        info(tr(S.NoticeMobileAdded, products.sumOf { it.second }))
        say(tr(S.SayMobileAdded))
        shop.audit.add("Klient", "Koszyk z telefonu ${b.code}: ${b.itemCount} szt.", "kasa")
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

    // ---------- Kasa ekspresowa ----------
    /** Ile produktów liczy się do limitu kasy ekspresowej (torby nie). */
    val expressCount: Int by derivedStateOf { itemCount(lines.filter { !it.product.isBag }) }

    /** True, gdy dodanie [adding] sztuk przekroczy limit kasy ekspresowej (i pokazuje komunikat). */
    private fun expressBlocked(product: Product, adding: Int): Boolean {
        val limit = settings.expressLimit
        if (limit <= 0 || cashierMode || product.isBag || expressCount + adding <= limit) return false
        error(tr(S.ExpressFull, limit))
        say(tr(S.SayExpressFull))
        return true
    }

    /** Wybór produktu z listy albo po zeskanowaniu. */
    fun selectProduct(product: Product) {
        activity()
        if (locked) return
        val qty = cashierQty
        if (qty != null) {
            cashierQty = null
            if (product.isWeighed) {
                addWeighed(product, (qty * 1000).roundToInt())
            } else if (qty != Math.floor(qty)) {
                error("${product.name} sprzedajemy na sztuki — wpisz całą liczbę")
            } else {
                addPiece(product, qty.toInt())
            }
            return
        }
        if (expressBlocked(product, 1)) return
        if (product.isWeighed) weighingProduct = product else addPiece(product)
    }

    private fun addWeighed(product: Product, grams: Int) {
        if (grams <= 0) return
        val line = Line(nextLineId++, product, grams = grams)
        lines.add(line)
        onAdded(line, product)
    }

    private fun addPiece(product: Product, quantity: Int = 1) {
        if (expressBlocked(product, quantity)) return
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

    // ---------- Rozpoznawanie owoców i warzyw kamerą ----------
    /** Kamera włączona w zakładce „Bez kodu”. */
    var produceCamera by mutableStateOf(false)
        private set

    /** Podpowiedzi „Czy to…?” (najpewniejsza pierwsza). */
    var produceSuggestions by mutableStateOf<List<Product>>(emptyList())
        private set

    /** Kamera działa od kilku sekund i nic nie rozpoznała. */
    var produceNothing by mutableStateOf(false)
        private set
    private val produceTracker = ProduceTracker()
    private var produceSince = 0L

    private val produceCandidates: List<String> get() = shop.products.all.filter { !it.hasBarcode && !it.isBag }.map { it.code }

    fun toggleProduceCamera() {
        activity()
        produceCamera = !produceCamera
        produceTracker.reset()
        produceSuggestions = emptyList()
        produceNothing = false
        produceSince = System.currentTimeMillis()
    }

    fun onProduceScores(scores: FloatArray) {
        if (!produceCamera || inputBlocked || tab != ShopTab.NoCode) return
        val codes = produceTracker.update(shop.produce.score(scores, produceCandidates))
        val products = codes.mapNotNull { shop.products.find(it) }
        if (products.map { it.code } != produceSuggestions.map { it.code }) produceSuggestions = products
        produceNothing = products.isEmpty() && System.currentTimeMillis() - produceSince > 6000
    }

    /** Klient wybrał podpowiedź — kamera się zamyka, a produkt idzie na wagę. */
    fun pickSuggestion(p: Product) {
        produceCamera = false
        produceSuggestions = emptyList()
        produceTracker.reset()
        selectProduct(p)
    }

    // ---------- Nauka rozpoznawania (obsługa) ----------
    var teachBy by mutableStateOf<Employee?>(null)
        private set

    /** Produkt, którego wygląd kasa właśnie zapamiętuje. */
    var teachProduct by mutableStateOf<Product?>(null)
        private set
    var teachFrames by mutableIntStateOf(0)
        private set
    var teachMessage by mutableStateOf<String?>(null)
        private set

    /** Co kasa widzi teraz (podgląd dla obsługi): produkt i pewność 0–1. */
    var teachPreview by mutableStateOf<List<Pair<Product, Float>>>(emptyList())
        private set
    private val teachBuffer = mutableListOf<FloatArray>()
    private val teachTracker = ProduceTracker()

    fun startTeaching(who: Employee) {
        resetAll()
        teachBy = who
        screen = Screen.Teach
        shop.audit.add(who.name, "Otwarto naukę rozpoznawania owoców i warzyw", "kasa")
    }

    fun teachPick(p: Product) {
        teachProduct = p
        teachBuffer.clear()
        teachFrames = 0
        teachMessage = null
    }

    fun onTeachScores(scores: FloatArray) {
        if (screen != Screen.Teach) return
        val ranked = teachTracker.update(shop.produce.score(scores, produceCandidates))
        val frame = shop.produce.score(scores, produceCandidates)
        teachPreview = ranked.mapNotNull { c -> shop.products.find(c)?.let { it to (frame[c] ?: 0f) } }
        val p = teachProduct ?: return
        teachBuffer += scores
        teachFrames = teachBuffer.size
        if (teachBuffer.size >= TEACH_FRAMES) {
            shop.produce.teach(p.code, teachBuffer.toList())
            teachBuffer.clear()
            teachProduct = null
            teachMessage = "Zapamiętano: ${p.emoji} ${p.name} (wzorców: ${shop.produce.count(p.code)}). Pokaż jeszcze raz z innej strony, żeby kasa rozpoznawała lepiej."
            shop.audit.add(teachBy?.name ?: "Obsługa", "Kasa nauczyła się rozpoznawać: ${p.name}", "kasa")
            scanBeep++
        }
    }

    fun teachForget(p: Product) {
        shop.produce.forget(p.code)
        teachMessage = "Usunięto wzorce: ${p.name}"
        shop.audit.add(teachBy?.name ?: "Obsługa", "Usunięto naukę rozpoznawania: ${p.name}", "kasa")
    }

    fun finishTeaching() = resetAll()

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
        val what = when (action) {
            StaffAction.Help -> "prośba o pomoc"
            StaffAction.VerifyAge -> "potrzebna weryfikacja wieku"
            is StaffAction.RemoveLine -> "prośba o usunięcie produktu z koszyka"
            StaffAction.CancelTransaction -> "prośba o anulowanie zakupów"
            StaffAction.Unlock -> "prośba o odblokowanie"
            StaffAction.EndOutOfOrder -> null
        }
        what?.let { outbox.staffCall("${settings.kioskName}: $it") }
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

    fun setKidsMode(on: Boolean, who: Employee, source: String) {
        shop.settings.update { it.copy(kidsMode = on) }
        shop.audit.add(who.name, if (on) "Włączono tryb dla dzieci" else "Wyłączono tryb dla dzieci", source)
        if (on) ensureKidsTask()
    }

    fun kidsSetWallet(amount: Grosze, who: Employee, source: String) {
        shop.kids.fillWallet(amount)
        shop.audit.add(who.name, "Portfel w trybie dla dzieci: ${formatPrice(shop.kids.wallet)}", source)
    }

    fun kidsAddMoney(amount: Grosze, who: Employee, source: String) = kidsSetWallet(shop.kids.wallet + amount, who, source)

    fun updateSettings(who: Employee, change: String, transform: (Settings) -> Settings) {
        val modeBefore = settings.kioskMode
        shop.settings.update(transform)
        if (settings.kioskMode != modeBefore) {
            // Zmiana trybu z panelu: kasjer musi zalogować się od nowa, trwające zakupy są anulowane
            cashier = null
            resetAll()
        }
        shop.audit.add(who.name, change, "panel")
        if (settings.kidsMode) ensureKidsTask()
        outbox.ensureBot(telegramActions)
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
        returnCash()
        paymentNote = null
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

    /** Dodatkowa informacja na ekranie płatności (np. „brak reszty”, „za mało w portfelu”). */
    var paymentNote by mutableStateOf<String?>(null)
        private set

    /** Gotówka na niby: wrzucone sztuki i wyliczona reszta. */
    var cashInserted by mutableStateOf<Map<Denomination, Int>>(emptyMap())
        private set
    var cashChange by mutableStateOf<Map<Denomination, Int>>(emptyMap())
        private set

    /** Metody płatności do wyboru (tryb dla dzieci: portfel i gotówka). */
    val paymentMethods: List<PaymentMethod>
        get() = buildList {
            if (settings.kidsMode) {
                add(PaymentMethod.Wallet)
                if (settings.cashEnabled) add(PaymentMethod.Cash)
            } else {
                addAll(PaymentMethod.entries.filter { it.selectable })
                if (settings.cashEnabled) add(PaymentMethod.Cash)
            }
            if (settings.demoMode) add(PaymentMethod.Demo)
        }

    fun insertCash(d: Denomination) {
        if (paymentState != PaymentState.InsertCash) return
        activity()
        if (!d.accepted) {
            paymentNote = tr(S.CashNotAccepted, d.label)
            errorBeep++
            return
        }
        val toPay = totals.toPay
        val after = cashInserted.withCash(mapOf(d to 1))
        val given = after.cashTotal()
        if (given < toPay) {
            cashInserted = after
            paymentNote = null
            scanBeep++
            return
        }
        val change = shop.cash.changeFor(given - toPay, after)
        if (change == null) {
            paymentNote = tr(S.CashNoChange, d.label)
            errorBeep++
            return
        }
        cashInserted = after
        cashChange = change
        paymentNote = null
        paymentState = PaymentState.CashChange
        scanBeep++
        say(tr(if (given > toPay) S.SayTakeChange else S.SayApproved))
        paymentJob?.cancel()
        paymentJob = viewModelScope.launch {
            delay(10_000)
            takeChange()
        }
    }

    /** Klient zabrał resztę — koniec płatności gotówką. */
    fun takeChange() {
        if (paymentState != PaymentState.CashChange) return
        paymentJob?.cancel()
        paymentState = PaymentState.Approved
        finishTransaction()
    }

    /** Zwrot wrzuconej gotówki (anulowanie albo powrót do skanowania). [notice] — komunikat na ekranie zakupów. */
    private fun returnCash(notice: Boolean = true): Grosze {
        val back = cashInserted.cashTotal()
        cashInserted = emptyMap()
        cashChange = emptyMap()
        if (back > 0 && notice) info(tr(S.CashReturned, formatPrice(back)))
        return back
    }

    fun cancelCash() {
        activity()
        val back = returnCash(notice = false)
        paymentNote = if (back > 0) tr(S.CashReturned, formatPrice(back)) else null
        paymentJob?.cancel()
        paymentState = PaymentState.ChooseMethod
        paymentMethod = null
    }

    fun choosePayment(method: PaymentMethod) {
        activity()
        paymentNote = null
        paymentMethod = method
        paymentJob?.cancel()
        when (method) {
            PaymentMethod.Cash -> {
                cashInserted = emptyMap()
                cashChange = emptyMap()
                paymentState = PaymentState.InsertCash
                say(tr(S.SayInsertCash))
            }
            PaymentMethod.Wallet -> {
                val wallet = shop.kids.wallet
                if (wallet < totals.toPay) {
                    paymentMethod = null
                    paymentNote = tr(S.KidsNotEnough, formatPrice(wallet))
                    errorBeep++
                    say(paymentNote!!)
                } else {
                    paymentJob = viewModelScope.launch {
                        paymentMessage = S.Authorizing
                        paymentState = PaymentState.Processing
                        delay(1200)
                        paymentState = PaymentState.Approved
                        say(tr(S.SayWalletPaid))
                        delay(1200)
                        finishTransaction()
                    }
                }
            }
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
        paymentNote = null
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
        val method = paymentMethod ?: PaymentMethod.Card
        val cashGiven = if (method == PaymentMethod.Cash) cashInserted.cashTotal() else 0
        val changeGiven = if (method == PaymentMethod.Cash) cashChange.cashTotal() else 0
        var kidsDone = false
        var kidsTaskText = ""
        var sticker: String? = null
        if (settings.kidsMode && !cashierMode) {
            kidsDone = kidsProgress?.done == true
            kidsTaskText = shop.kids.task?.describe(Lang.PL).orEmpty()
            if (!demo && method == PaymentMethod.Wallet) shop.kids.pay(t.toPay)
            sticker = shop.kids.finishShopping(kidsDone, shop.products.all, promoCodes(), now)
        }
        if (!demo && method == PaymentMethod.Cash) shop.cash.settle(cashInserted, cashChange)
        // Cashback: kasjer wypłaca gotówkę z kasety przy płatności kartą
        val cashbackPaid = if (method == PaymentMethod.Card && cashierMode) cashback else 0
        if (!demo && cashbackPaid > 0) shop.cash.changeFor(cashbackPaid, emptyMap())?.let { shop.cash.settle(emptyMap(), it) }
        mobileBaskets.forEach { shop.mobileBaskets.markUsed(it, number) }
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
            method = method.label, loyalty = loyalty, demo = demo, vat = t.vat,
            receiptKey = randomKey(), newVoucherCode = newVoucher?.code, newVoucherAmount = newVoucher?.amount ?: 0,
            bundles = t.bundles.filter { it.value > 0 }, rewards = t.rewards.filter { it.value > 0 },
            giftCards = t.giftCards.filter { it.value > 0 }, donation = t.donation,
            charity = if (t.donation > 0) settings.charityName else "", buyerNip = buyerNip,
            customer = if (loyalty) loyaltyPhone else null, pointsEarned = pointsEarned, pointsUsed = pointsUsed,
            pointsBalance = balance, kiosk = settings.kioskName,
            cashGiven = cashGiven, change = changeGiven,
            kids = settings.kidsMode, kidsTask = kidsTaskText, kidsTaskDone = kidsDone, sticker = sticker.orEmpty(),
            mobileBasket = mobileBaskets.joinToString(",").ifBlank { null },
            store = settings.storeName, storeAddress = settings.storeAddress,
            cashier = if (cashierMode) cashier?.let { CashierMath.shortName(it.name) }.orEmpty() else "",
            cashback = cashbackPaid,
        )
        shop.sales.add(record)
        if (!demo) {
            shop.products.adjustStocks(lines.groupBy { it.product.code }.mapValues { (_, ls) -> -ls.sumOf { it.amount } })
            outbox.checkLowStock(lines.map { it.product.code }.toSet())
        }
        // E-paragon PDF zapisujemy w tle
        val file = shop.receiptFile(number)
        viewModelScope.launch(Dispatchers.IO) {
            runCatching { ReceiptPdf.write(ReceiptContent.forSale(record), file, barcode = "P$number") }
        }
        completed = record
        lastSale = record
        completedVoucher = newVoucher
        rating = null
        screen = Screen.Finished
        say(if (sticker != null) tr(S.SayKidsDone) + " " + tr(S.SayThanks) else tr(S.SayThanks))
        resetJob?.cancel()
        resetJob = viewModelScope.launch {
            secondsToReset = if (cashierMode) 20 else 45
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
        paymentNote = null
        cashInserted = emptyMap()
        cashChange = emptyMap()
        mobileBaskets.clear()
        produceCamera = false
        produceSuggestions = emptyList()
        produceNothing = false
        produceTracker.reset()
        teachBy = null
        teachProduct = null
        teachFrames = 0
        teachMessage = null
        teachPreview = emptyList()
        teachBuffer.clear()
        teachTracker.reset()
        showAlbum = false
        tutorialStep = null
        showCharityInfo = false
        pickerCategory = null
        cashierInput = ""
        cashierQty = null
        selectedLineId = null
        cashback = 0
        cashierDialog = null
        cardInProgress = false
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
        if (cashierMode && cashier != null) beginCashierTransaction()
    }

    // ---------- Kasa pracownika (z kasjerem) ----------
    val cashierMode: Boolean get() = settings.kioskMode == "cashier"

    /** Zalogowany kasjer (null = kasa zamknięta). */
    var cashier by mutableStateOf<Employee?>(null)
        private set

    /** Cyfry wpisane na klawiaturze kasjera. */
    var cashierInput by mutableStateOf("")
        private set

    /** Ilość ustawiona klawiszem „ILOŚĆ ×” dla następnego produktu. */
    var cashierQty by mutableStateOf<Double?>(null)
        private set
    var selectedLineId by mutableStateOf<Long?>(null)
        private set
    var lastCode by mutableStateOf("")
        private set

    /** Wypłata gotówki przy płatności kartą (cashback). */
    var cashback by mutableIntStateOf(0)
        private set
    var cashierDialog by mutableStateOf<CashierDialog?>(null)
        private set
    var cardInProgress by mutableStateOf(false)
        private set

    /** Ostatni paragon (e-paragon dla klienta, który poprosi po zakupach). */
    var lastSale by mutableStateOf<SaleRecord?>(null)
        private set

    fun cashierNumber(e: Employee): String = CashierMath.cashierNumber(shop.employees.all, e)

    private fun beginCashierTransaction() {
        screen = Screen.Shopping
        tab = ShopTab.Scan
        startedAt = System.currentTimeMillis()
        randomCheckDone = true
        lang = Lang.PL
    }

    fun cashierLogin(pin: String): Boolean {
        val e = shop.employees.byPin(pin) ?: return false
        cashier = e
        shop.audit.add(e.name, "Otwarcie kasy pracownika", "kasa")
        resetAll()
        return true
    }

    /** „Przerwa / zamknij kasę”. */
    fun cashierLogout() {
        if (lines.isNotEmpty()) return error("Najpierw zakończ albo anuluj paragon")
        cashier?.let { shop.audit.add(it.name, "Przerwa / zamknięcie kasy pracownika", "kasa") }
        cashier = null
        resetAll()
    }

    fun setKioskMode(cashierDesk: Boolean, who: Employee, source: String) {
        shop.settings.update { it.copy(kioskMode = if (cashierDesk) "cashier" else "self") }
        shop.audit.add(who.name, if (cashierDesk) "Kasa przełączona na kasę pracownika" else "Kasa przełączona na samoobsługową", source)
        cashier = null
        resetAll()
    }

    fun cashierType(ch: Char) {
        activity()
        if (ch == ',' && (cashierInput.contains(',') || cashierInput.isEmpty())) return
        if (cashierInput.length < 14) cashierInput += ch
    }

    fun cashierBackspace() { cashierInput = cashierInput.dropLast(1) }

    fun cashierClear() {
        cashierInput = ""
        cashierQty = null
    }

    /** „ILOŚĆ ×”: wpisana liczba to ilość następnego produktu (sztuki albo kilogramy). */
    fun cashierQuantity() {
        val q = CashierMath.parseQuantity(cashierInput) ?: return error("Wpisz ilość, naciśnij ILOŚĆ ×, potem zeskanuj albo wpisz kod")
        cashierQty = q
        cashierInput = ""
    }

    /** „KOD PLU”: wpisany kod (PLU albo EAN, także kupon, bon, karta podarunkowa). */
    fun cashierPlu() {
        val code = cashierInput.trim()
        if (code.isEmpty()) return error("Wpisz kod PLU albo EAN, potem KOD PLU")
        cashierInput = ""
        cashierCode(code)
    }

    fun cashierCode(code: String) {
        lastCode = code
        unknownStreak = 0
        enterCode(code)
    }

    /** „WAŻENIE”: produkt na wagę po kodzie PLU (waga na niby albo ilość z „ILOŚĆ ×”). */
    fun cashierWeigh() {
        val code = cashierInput.trim()
        if (code.isEmpty()) return error("Wpisz kod PLU produktu na wagę (np. 4011 — banany), potem WAŻENIE")
        cashierInput = ""
        val p = shop.products.find(code) ?: return error("Nie ma produktu o kodzie $code")
        if (!p.isWeighed) return error("${p.name} nie jest na wagę — użyj KOD PLU")
        lastCode = p.code
        selectProduct(p)
    }

    fun cashierSelect(lineId: Long) {
        selectedLineId = if (selectedLineId == lineId) null else lineId
    }

    /** „STORNO”: usuwa zaznaczoną pozycję (albo ostatnią). */
    fun cashierStorno() {
        val line = lines.firstOrNull { it.id == selectedLineId } ?: lines.lastOrNull() ?: return
        lines.remove(line)
        selectedLineId = null
        shop.audit.add(cashier?.name ?: "Kasjer", "Storno: ${line.product.name} (${formatAmount(line.amount, line.isWeighed)})", "kasa")
        info("Storno: ${line.product.name}")
    }

    /** Pełnoletność potwierdza kasjer (albo usuwa produkty 18+). */
    fun cashierAge(adult: Boolean) {
        if (adult) {
            ageVerified = true
            approvals += "Wiek klienta potwierdził: ${cashier?.name ?: "kasjer"}"
        } else {
            lines.removeAll { it.product.ageRestricted }
            info("Usunięto produkty 18+")
        }
    }

    fun cashierOpen(d: CashierDialog) {
        activity()
        cashierDialog = d
    }

    fun cashierCloseDialog() { cashierDialog = null }

    fun cashierSetCashback(amount: Grosze) {
        if (!CashierMath.validCashback(amount)) return
        if (amount > 0 && shop.cash.changeFor(amount, emptyMap()) == null) {
            return error("W kasecie nie ma tyle gotówki na wypłatę ${formatPrice(amount)}")
        }
        cashback = amount
        cashierDialog = null
    }

    fun cashierPayCard() {
        if (lines.isEmpty() || cardInProgress) return
        if (needsAgeCheck) return error("Najpierw potwierdź wiek klienta")
        if (cashback > 0 && shop.cash.changeFor(cashback, emptyMap()) == null) {
            return error("W kasecie nie ma gotówki na wypłatę ${formatPrice(cashback)}")
        }
        paymentMethod = PaymentMethod.Card
        cardInProgress = true
        paymentJob?.cancel()
        paymentJob = viewModelScope.launch {
            delay(2500)
            cardInProgress = false
            paymentState = PaymentState.Approved
            finishTransaction()
        }
    }

    fun cashierPayCash() {
        if (lines.isEmpty() || cardInProgress) return
        if (needsAgeCheck) return error("Najpierw potwierdź wiek klienta")
        if (cashback > 0) return error("Wypłata gotówki (cashback) jest tylko przy płatności kartą")
        val toPay = totals.toPay
        val given = if (cashierInput.isBlank()) toPay else CashierMath.parseCash(cashierInput)
            ?: return error("Wpisz kwotę od klienta, np. 100 albo 50,50, potem GOTÓWKA")
        if (given < toPay) return error("Za mało: do zapłaty ${formatPrice(toPay)}, klient daje ${formatPrice(given)}")
        val pieces = CashierMath.pieces(given)
        val change = shop.cash.changeFor(given - toPay, pieces)
            ?: return error("W kasecie brak drobnych na ${formatPrice(given - toPay)} reszty — uzupełnij drobne w panelu albo poproś o odliczoną kwotę")
        cashierInput = ""
        cashInserted = pieces
        cashChange = change
        paymentMethod = PaymentMethod.Cash
        paymentState = PaymentState.Approved
        finishTransaction()
    }

    /** „Zwrot towaru” przyjęty przez kasjera. */
    fun cashierReturn(saleNumber: Int, items: Map<Int, Double>, method: String, reason: String): Result<pl.mostudio.kasa.data.ReturnRecord> {
        val who = cashier ?: return Result.failure(IllegalStateException("Kasa zamknięta"))
        return shop.registerReturn(saleNumber, items, reason, method, who).onSuccess { record ->
            val sale = shop.sales.find(saleNumber)
            if (method == "Gotówka") shop.cash.changeFor(record.total, emptyMap())?.let { shop.cash.settle(emptyMap(), it) }
            viewModelScope.launch(Dispatchers.IO) {
                runCatching { ReceiptPdf.write(ReceiptContent.forReturn(record, sale), shop.returnFile(record.id)) }
            }
        }
    }

    fun reportFile(day: String): File = File(shop.receiptFile(0).parentFile, "raport-$day.pdf")

    /** Raport dobowy (niefiskalny) z dzisiejszej sprzedaży. */
    fun cashierReport(): List<pl.mostudio.kasa.data.ReceiptRow> {
        val now = System.currentTimeMillis()
        return CashierMath.dailyReport(Dates.dayKey(now), settings, shop.sales.allSales, shop.sales.allReturns, shop.cash.total, now)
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

    /** Inne kasy w tej samej sieci Wi-Fi (panel pokazuje je razem). */
    private val peerDiscovery = PeerDiscovery(app, PanelBridge.PORT)

    // Musi być na końcu klasy: most do panelu czyta pola zadeklarowane wyżej.
    private val bridge = PanelBridge(this, shop, viewModelScope, loadPanelAssets(app)) { peerDiscovery.peers }

    init {
        if (settings.kidsMode) ensureKidsTask()
        outbox.ensureBot(telegramActions)
        bridge.start { panelError = it }
        peerDiscovery.start(settings.kioskName)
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
        outbox.stopBot()
        peerDiscovery.stop()
        bridge.stop()
        super.onCleared()
    }

    companion object {
        /** Ile sekund trwa odliczanie „Czy nadal tu jesteś?” przed anulowaniem zakupów. */
        const val STILL_HERE_SECONDS = 20

        /** Z ilu klatek (ok. 3 sekundy) kasa zapamiętuje wygląd produktu. */
        const val TEACH_FRAMES = 10

        /** Kroki samouczka: tytuł i opis. */
        val TUTORIAL_STEPS = listOf(
            S.TutScanTitle to S.TutScanBody,
            S.TutProduceTitle to S.TutProduceBody,
            S.TutBagTitle to S.TutBagBody,
            S.TutPayTitle to S.TutPayBody,
            S.TutReceiptTitle to S.TutReceiptBody,
        )

        private fun loadPanelAssets(app: Application): Map<String, PanelAsset> {
            val types = mapOf(
                "index.html" to ContentType.Text.Html,
                "app.js" to ContentType.Application.JavaScript,
                "style.css" to ContentType.Text.CSS,
            )
            // Panel sklepu (laptop) i strona „Skanuj i kupuj” (telefon klienta, pod /m)
            val panel = types.mapNotNull { (name, type) ->
                runCatching { name to PanelAsset(type, app.assets.open("panel/$name").use { it.readBytes() }) }.getOrNull()
            }
            val mobile = types.mapNotNull { (name, type) ->
                runCatching { "m/$name" to PanelAsset(type, app.assets.open("mobile/$name").use { it.readBytes() }) }.getOrNull()
            }
            return (panel + mobile).toMap()
        }
    }
}
