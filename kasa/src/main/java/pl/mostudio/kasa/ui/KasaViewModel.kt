package pl.mostudio.kasa.ui

import android.app.Application
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.mutableLongStateOf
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
import pl.mostudio.kasa.data.Suggestions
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
import pl.mostudio.kasa.data.Allergen
import pl.mostudio.kasa.data.Analytics
import pl.mostudio.kasa.data.AutoBackup
import pl.mostudio.kasa.data.BasketSnapshot
import pl.mostudio.kasa.data.Change
import pl.mostudio.kasa.data.KidsGames
import pl.mostudio.kasa.data.Loyalty
import pl.mostudio.kasa.data.OpeningHours
import pl.mostudio.kasa.data.Opt
import pl.mostudio.kasa.data.ParkedLine
import pl.mostudio.kasa.data.ScratchCard
import pl.mostudio.kasa.data.ShiftReport
import pl.mostudio.kasa.data.ShoppingList
import pl.mostudio.kasa.data.ShoppingListStore
import pl.mostudio.kasa.data.Tier
import pl.mostudio.kasa.data.UnitPrice
import pl.mostudio.kasa.data.Vat
import pl.mostudio.kasa.data.VoidEntry
import pl.mostudio.kasa.data.Warehouse
import pl.mostudio.kasa.data.ReceiptRow
import pl.mostudio.kasa.data.on
import pl.mostudio.kasa.data.num
import pl.mostudio.kasa.data.grosze
import pl.mostudio.kasa.data.text
import pl.mostudio.kasa.data.weekdays
import pl.mostudio.kasa.server.PanelAsset
import pl.mostudio.kasa.server.PanelBridge
import pl.mostudio.kasa.server.PanelServer
import pl.mostudio.kasa.server.PeerDiscovery
import pl.mostudio.kasa.ui.screens.detail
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
enum class CashierDialog { Search, Return, Cashback, Report, EReceipt, Menu, PriceChange, LineDiscount, ReceiptDiscount, Park, CashMove, CloseShift, VoidReceipt, Keys }

enum class PaymentState { ChooseMethod, WaitingForCard, EnterBlik, InsertCash, CashChange, Processing, Approved, Declined, EnterPin, WaitingForQr, SplitAmount }

/** Okienko „Sprawdź cenę” albo „Saldo karty podarunkowej”. */
enum class CheckMode { Price, GiftCard }

/** Gry dla dzieci (tryb dla dzieci). */
sealed interface KidsGame {
    data class ChangeGame(val q: KidsGames.ChangeQuestion, val picked: Map<Denomination, Int> = emptyMap(), val ok: Boolean? = null) : KidsGame
    data class SumGame(val q: KidsGames.SumQuestion, val input: String = "", val ok: Boolean? = null) : KidsGame
    data class CheaperGame(val q: KidsGames.CheaperQuestion, val picked: Int? = null, val ok: Boolean? = null) : KidsGame
}

/** Prośba o PIN kierownika w kasie pracownika (zmiana ceny, rabat, anulowanie paragonu). */
class ManagerRequest(val title: String, val action: (Employee) -> Unit)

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

/** Komunikat głosowy do wypowiedzenia ([slow] — wolniej, przycisk w „Dostępności”). */
data class Speech(val text: String, val lang: Lang, val slow: Boolean = false, val id: Long = System.nanoTime())

data class UnknownCode(val code: String, val time: Long)

class KasaViewModel(app: Application) : AndroidViewModel(app) {

    /** Dane sklepu zapisane na tablecie: produkty, magazyn, sprzedaż, bony, klienci, pracownicy, ustawienia. */
    val shop = ShopData(app.filesDir)
    val settings: Settings get() = shop.settings.value

    /** Powiadomienia na telefon kierownika i raport dnia do Arkuszy Google. */
    val outbox = Outbox(shop, viewModelScope)

    /** Polecenia z Telegrama: „Zamów towar”, braki, sprzedaż dzisiaj. */
    private val telegramActions = TelegramShopActions(
        shop,
        todayText = { outbox.report(Dates.dayKey(System.currentTimeMillis())).message() },
        statusText = { statusText() },
        lockKiosk = { on -> remoteLock(on) },
    )

    /** /stan z Telegrama: co się dzieje na kasie. */
    private fun statusText(): String = buildString {
        append("${settings.kioskName}: ")
        append(when {
            settings.outOfOrder -> "wyłączona (nieczynna)"
            closedNow -> "sklep zamknięty (godziny otwarcia)"
            locked -> "wstrzymana — $lockReason"
            screen == Screen.Shopping && lines.isNotEmpty() -> "klient robi zakupy: ${itemCount(lines)} szt., ${formatPrice(totals.toPay)}"
            screen == Screen.Payment -> "klient płaci ${formatPrice(totals.toPay)}"
            cashierMode && cashier == null -> "kasa pracownika zamknięta"
            else -> "czeka na klienta"
        })
        if (cashierMode) cashier?.let { append("\nKasjer: ${it.name}") }
        val waiting = if (shop.queue.day == Dates.dayKey(System.currentTimeMillis())) shop.queue.waiting.size else 0
        if (settings.queueEnabled) append("\nW kolejce: $waiting")
        append("\nW kasecie: ${formatPrice(shop.cash.total)}")
        battery?.let { append("\nBateria tabletu: $it%" + if (charging) " (ładuje się)" else "") }
        if (pendingStaffAction != null) append("\nUWAGA: kasa czeka na obsługę")
    }

    /** /blokuj i /odblokuj z Telegrama: kasa nieczynna albo znów działa. */
    private fun remoteLock(on: Boolean): String {
        val who = Employee("telegram", "Telegram (kierownik)", "", pl.mostudio.kasa.data.Role.Manager)
        return if (on) {
            if (settings.outOfOrder) return "Kasa już jest wyłączona."
            if (screen == Screen.Shopping && lines.isNotEmpty()) {
                lock("Wstrzymano z Telegrama", who.name, "telegram")
                "Klient ma zakupy — transakcja wstrzymana. Kasa wyłączy się po /blokuj, gdy będzie pusta."
            } else {
                setOutOfOrder(true, who, "telegram", "Kasa chwilowo nieczynna")
                "🔒 Kasa wyłączona (napis „nieczynna”). Włączysz ją: /odblokuj"
            }
        } else {
            if (locked) unlock(who, "telegram")
            if (settings.outOfOrder) setOutOfOrder(false, who, "telegram")
            "🔓 Kasa znów działa."
        }
    }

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
        lastSpoken = text
        if (settings.voiceEnabled && !cashierMode && !Suggestions.isQuiet(settings.text(Opt.QuietHours), System.currentTimeMillis())) {
            speech = Speech(text, lang, slowVoice)
        }
    }

    /** Ostatni komunikat — „Powtórz” w dostępności. */
    private var lastSpoken: String? = null

    fun repeatSpeech() {
        activity()
        val text = lastSpoken ?: tr(if (screen == Screen.Shopping) S.ScoNextItem else S.ScoWelcomeTitle)
        speech = Speech(text, lang, slowVoice)
    }

    // ---------- Dostępność (dla tego klienta; po zakupach wraca zwykły wygląd) ----------
    var largeText by mutableStateOf(false)
        private set
    var highContrast by mutableStateOf(false)
        private set
    /** Tryb „nisko”: cały ekran w dolnej części (obsługa z wózka, dla dzieci). */
    var lowMode by mutableStateOf(false)
        private set
    var slowVoice by mutableStateOf(false)
        private set
    var showAccessibility by mutableStateOf(false)
        private set

    fun openAccessibility() { showAccessibility = true; activity() }
    fun closeAccessibility() { showAccessibility = false; activity() }
    fun toggleLargeText() { largeText = !largeText; activity() }
    fun toggleHighContrast() { highContrast = !highContrast; activity() }
    fun toggleLowMode() { lowMode = !lowMode; activity() }
    fun toggleSlowVoice() {
        slowVoice = !slowVoice
        activity()
        say(tr(if (slowVoice) S.SaySlowVoice else S.SayLanguage))
    }

    // ---------- Sprawdź cenę / saldo karty podarunkowej ----------
    var checkMode by mutableStateOf<CheckMode?>(null)
        private set
    var checkProduct by mutableStateOf<Product?>(null)
        private set
    var checkGiftCard by mutableStateOf<GiftCard?>(null)
        private set
    /** Kod, którego kasa nie zna (w okienku sprawdzania). */
    var checkMissing by mutableStateOf<String?>(null)
        private set

    fun openCheck(mode: CheckMode) {
        if (mode == CheckMode.Price && !settings.on(Opt.PriceCheck)) return
        checkMode = mode
        checkProduct = null
        checkGiftCard = null
        checkMissing = null
        activity()
        say(tr(if (mode == CheckMode.Price) S.SayPriceCheck else S.SayGiftCheck))
    }

    fun closeCheck() {
        checkMode = null
        checkProduct = null
        checkGiftCard = null
        checkMissing = null
        activity()
    }

    /** Kod w okienku sprawdzania (kamera, czytnik albo klawiatura). */
    fun checkCode(raw: String) {
        val code = raw.trim()
        if (code.isEmpty()) return
        activity()
        when (checkMode) {
            CheckMode.Price -> {
                val p = shop.products.find(code)?.takeIf { !it.withdrawn }
                if (p == null) {
                    checkMissing = code
                    checkProduct = null
                    errorBeep++
                } else {
                    checkProduct = shownProduct(p)
                    checkMissing = null
                    scanBeep++
                    say(p.name + ", " + spokenPrice(shownProduct(p).price))
                }
            }
            CheckMode.GiftCard -> {
                val g = shop.giftCards.find(code)
                if (g == null) {
                    checkMissing = code
                    checkGiftCard = null
                    errorBeep++
                } else {
                    checkGiftCard = g
                    checkMissing = null
                    scanBeep++
                    say(tr(S.SayGiftBalance, spokenPrice(g.balance)))
                }
            }
            null -> Unit
        }
    }

    private fun spokenPrice(g: Grosze): String = formatPrice(g).replace(" zł", " " + tr(S.SpokenZloty))

    // ---------- Karta produktu ----------
    var infoProduct by mutableStateOf<Product?>(null)
        private set

    fun showProductInfo(p: Product) { infoProduct = p; activity() }
    fun closeProductInfo() { infoProduct = null; activity() }

    /** Cena za kg / l / szt. do pokazania przy produkcie (null, gdy wyłączone albo nieznana zawartość). */
    fun unitPriceText(p: Product): String? = if (settings.on(Opt.UnitPrices)) UnitPrice.format(p, shownProduct(p).price) else null

    // ---------- Moje alergeny ----------
    var myAllergens by mutableStateOf<Set<Allergen>>(emptySet())
        private set
    var showAllergens by mutableStateOf(false)
        private set
    /** Ostrzeżenie: produkt zawiera alergeny klienta. */
    var allergenAlert by mutableStateOf<Pair<Product, Set<Allergen>>?>(null)
        private set

    fun openAllergens() { showAllergens = true; activity() }
    fun closeAllergens() { showAllergens = false; activity() }

    fun toggleAllergen(a: Allergen) {
        myAllergens = if (a in myAllergens) myAllergens - a else myAllergens + a
        if (loyaltyActive) shop.customers.setAllergens(loyaltyPhone, myAllergens)
        activity()
    }

    private fun checkAllergens(p: Product) {
        if (!settings.on(Opt.AllergenWarnings) || myAllergens.isEmpty()) return
        val hit = p.allergens intersect myAllergens
        if (hit.isEmpty()) return
        allergenAlert = p to hit
        errorBeep++
        say(tr(S.SayAllergen, p.name, hit.joinToString(", ") { allergenName(it) }))
    }

    fun allergenName(a: Allergen): String = when (lang) {
        Lang.PL -> a.pl
        Lang.EN -> a.en
        Lang.UK -> a.uk
    }

    /** Klient zdecydował po ostrzeżeniu: zostawić produkt czy odłożyć. */
    fun answerAllergen(keep: Boolean) {
        val alert = allergenAlert ?: return
        allergenAlert = null
        if (!keep) removeOne(alert.first.code)
        activity()
    }

    /** Odkłada jedną sztukę (albo całą pozycję na wagę) ostatnio dodanego produktu o tym kodzie. */
    private fun removeOne(code: String) {
        val i = lines.indexOfLast { it.product.code == code && it.rewardId == null }
        if (i < 0) return
        val l = lines[i]
        if (l.isWeighed || l.quantity <= 1) lines.removeAt(i) else lines[i] = l.copy(quantity = l.quantity - 1)
        info(tr(S.NoticeRemoved, l.product.name))
    }

    // ---------- Budżet zakupów ----------
    var budget by mutableStateOf<Grosze?>(null)
        private set
    var showBudget by mutableStateOf(false)
        private set
    private var budgetWarned = false

    fun openBudget() { showBudget = true; activity() }
    fun closeBudget() { showBudget = false; activity() }

    fun applyBudget(amount: Grosze?) {
        budget = amount?.takeIf { it > 0 }
        budgetWarned = false
        showBudget = false
        activity()
        budget?.let { info(tr(S.BudgetSet, formatPrice(it))) }
        checkBudget()
    }

    private fun checkBudget() {
        val b = budget ?: return
        val total = totals.toPay
        if (total > b && !budgetWarned) {
            budgetWarned = true
            notice = Notice(tr(S.BudgetOver, formatPrice(total - b)), isError = true)
            errorBeep++
            say(tr(S.SayBudgetOver))
        } else if (total <= b) {
            budgetWarned = false
        }
    }

    // ---------- „Cofnij” ostatni produkt ----------
    var undoLineId by mutableStateOf<Long?>(null)
        private set
    var undoUntil by mutableLongStateOf(0L)
        private set
    private var undoQty = 0

    fun undoLast() {
        val id = undoLineId ?: return
        undoLineId = null
        if (System.currentTimeMillis() > undoUntil) return
        val i = lines.indexOfFirst { it.id == id }
        if (i < 0) return
        val l = lines[i]
        if (l.isWeighed || l.quantity <= undoQty) lines.removeAt(i) else lines[i] = l.copy(quantity = l.quantity - undoQty)
        shop.audit.add("Klient", "Cofnięto ostatni produkt: ${l.product.name}", "kasa")
        info(tr(S.NoticeUndone, l.product.name))
        activity()
    }

    // ---------- Podwójny skan ----------
    var doubleScan by mutableStateOf<Product?>(null)
        private set
    private var lastAddCode = ""
    private var lastAddTime = 0L

    fun answerDoubleScan(two: Boolean) {
        val p = doubleScan ?: return
        doubleScan = null
        if (!two) removeOne(p.code)
        activity()
    }

    // ---------- Lista zakupów z telefonu ----------
    var shoppingList by mutableStateOf<ShoppingList?>(null)
        private set

    /** Ile z każdej pozycji listy jest już w koszyku. */
    val listProgress: Map<String, Int> by derivedStateOf {
        shoppingList?.let { ShoppingListStore.progress(it, lines) } ?: emptyMap()
    }

    fun closeShoppingList() { shoppingList = null; activity() }

    // ---------- „Popularne” — najczęściej kupowane produkty bez kodu ----------
    val popular: List<Product> by derivedStateOf {
        shop.sales.version
        shop.products.version
        if (!settings.on(Opt.QuickTiles)) emptyList()
        else Analytics.popularNoBarcode(shop.sales.allSales, shop.products.all, System.currentTimeMillis(), 6)
    }

    // ---------- Komunikat z panelu, godziny otwarcia, wygaszacz ----------
    var panelMessage by mutableStateOf<String?>(null)
        private set
    private var panelMessageUntil = 0L

    fun showPanelMessage(text: String, seconds: Int, who: Employee): String {
        val t = text.trim().take(200)
        if (t.isEmpty()) {
            panelMessage = null
            return "Komunikat schowany"
        }
        panelMessage = t
        panelMessageUntil = System.currentTimeMillis() + seconds.coerceIn(5, 3600) * 1000L
        shop.audit.add(who.name, "Komunikat na ekranie kasy: $t", "panel")
        if (settings.voiceEnabled && !cashierMode) speech = Speech(t, Lang.PL)
        return "Kasa pokazuje komunikat"
    }

    /** Sklep zamknięty według godzin otwarcia. */
    var closedNow by mutableStateOf(false)
        private set
    /** Obsługa otworzyła kasę mimo godzin (do końca dnia). */
    private var hoursOverrideDay: String? = null

    val nextOpening: String? get() = OpeningHours.nextOpening(settings.text(Opt.OpeningHours), System.currentTimeMillis())

    var screensaver by mutableStateOf(false)
        private set

    /** Ekran przygaszony (sklep zamknięty). */
    val dimmed: Boolean get() = closedNow && settings.on(Opt.DimWhenClosed)

    private fun updateHours(now: Long) {
        val closed = !OpeningHours.isOpen(settings.text(Opt.OpeningHours), now) && hoursOverrideDay != Dates.dayKey(now)
        if (closed != closedNow) closedNow = closed
        val left = pl.mostudio.kasa.data.Closing.minutesLeft(settings.text(Opt.OpeningHours), now, settings.num(Opt.ClosingWarning))
        if (left != closingIn) closingIn = left
    }

    fun staffOpenOutsideHours() {
        val who = staffEmployee ?: return
        hoursOverrideDay = Dates.dayKey(System.currentTimeMillis())
        closedNow = false
        shop.audit.add(who.name, "Otwarto kasę poza godzinami otwarcia (do końca dnia)", "kasa")
        closeStaffPanel()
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
        if (screensaver) screensaver = false
    }

    private fun tickSecond() {
        val now = System.currentTimeMillis()
        val minute = (now / 60_000).toInt()
        if (minute != minuteTick) {
            minuteTick = minute
            outbox.onMinute(now)
            outbox.ensureBot(telegramActions)
            onMinute(now)
        }
        if (panelMessage != null && now > panelMessageUntil) panelMessage = null
        // Wygaszacz: ekran powitalny bez dotyku przez kilka minut
        val saverMinutes = settings.num(Opt.ScreensaverMinutes)
        if (screen == Screen.Welcome && saverMinutes > 0 && !cashierMode && !screensaver && checkMode == null &&
            tutorialStep == null && kidsGame == null && !showAccessibility && now - lastActivity > saverMinutes * 60_000L) {
            screensaver = true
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
        val now = System.currentTimeMillis()
        customerTier = if (settings.on(Opt.Tiers)) Loyalty.tierFor(Loyalty.spentRecently(phone, shop.sales.allSales, now)) else null
        customer?.allergens?.takeIf { it.isNotEmpty() }?.let { saved -> myAllergens = myAllergens + saved }
        if (myAllergens.isNotEmpty() && customer?.allergens != myAllergens) shop.customers.setAllergens(phone, myAllergens)
        if (screen == Screen.Welcome) start()
        val percent = settings.num(Opt.BirthdayPercent)
        val c = customer
        if (percent > 0 && c != null && Loyalty.birthdayActive(c, now) && coupons.none { it.code == Loyalty.BIRTHDAY_CODE }) {
            coupons.add(Loyalty.birthdayCoupon(percent))
            birthdayToday = true
        }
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

    /** Poziom karty klienta (Brąz / Srebro / Złoto) albo null, gdy poziomy wyłączone. */
    var customerTier by mutableStateOf<Tier?>(null)
        private set
    /** Klient ma dziś urodziny — kupon dodany automatycznie. */
    var birthdayToday by mutableStateOf(false)
        private set

    /** Dziś są podwójne punkty. */
    val doublePointsToday: Boolean get() = Loyalty.weekday(System.currentTimeMillis()) in settings.weekdays(Opt.DoublePointsDays)

    /** Urodziny „MM-dd” zapisane na karcie. */
    fun setBirthday(month: Int, day: Int) {
        if (!loyaltyActive) return
        val b = "%02d-%02d".format(month, day)
        if (!Loyalty.validBirthday(b)) return
        customer = shop.customers.setBirthday(loyaltyPhone, b)
        info(tr(S.BirthdaySaved))
        activity()
    }

    /** Kupony imienne z panelu dla tego klienta. */
    val namedCoupons: List<pl.mostudio.kasa.data.IssuedCoupon> by derivedStateOf {
        shop.issuedCoupons.version
        if (!loyaltyActive) emptyList() else shop.issuedCoupons.forCustomer(loyaltyPhone, System.currentTimeMillis())
    }

    // ---------- Karta z pieczątkami ----------
    val stampsEvery: Int get() = settings.num(Opt.StampsEvery)
    val stampsCategory: String get() = settings.text(Opt.StampsCategory)
    /** Pieczątki na karcie + te, które przybędą z tych zakupów. */
    val stampsNow: Int get() = (customer?.stamps ?: 0)
    val stampRewardTaken: Boolean get() = lines.any { it.rewardId == Loyalty.STAMP_REWARD_ID }

    fun redeemStamps() {
        activity()
        val n = stampsEvery
        if (!loyaltyActive || n <= 0 || stampsNow < n || stampRewardTaken || screen != Screen.Shopping) return
        val p = Loyalty.stampReward(shop.products.all, stampsCategory) ?: return
        val line = Line(nextLineId++, p, 1, rewardId = Loyalty.STAMP_REWARD_ID)
        lines.add(line)
        lastLineId = line.id
        scanBeep++
        info(tr(S.NoticeStampReward, p.name))
    }

    // ---------- Kody rabatowe (wpisywane) ----------
    var showPromoCode by mutableStateOf(false)
        private set

    fun openPromoCode() { showPromoCode = true; activity() }
    fun closePromoCode() { showPromoCode = false; activity() }

    /** Kod wpisany przez klienta, np. „LATO10”. */
    fun applyPromoCode(text: String): Boolean {
        val t = text.trim()
        if (t.isEmpty()) return false
        val issued = shop.issuedCoupons.find(t)
        if (issued == null) {
            error(tr(S.NoticePromoUnknown, t.uppercase()))
            return false
        }
        issued.problem(System.currentTimeMillis(), loyaltyPhone.ifBlank { null })?.let {
            error(it)
            return false
        }
        val ok = applyCoupon(issued.toCoupon())
        if (ok) showPromoCode = false
        return ok
    }

    // ---------- Karty podarunkowe sprzedawane na kasie ----------
    var showGiftSale by mutableStateOf(false)
        private set

    fun openGiftSale() { if (settings.on(Opt.GiftCardSales)) { showGiftSale = true; activity() } }
    fun closeGiftSale() { showGiftSale = false; activity() }

    fun buyGiftCard(amount: Grosze) {
        showGiftSale = false
        activity()
        if (amount !in GIFT_AMOUNTS || screen != Screen.Shopping || locked) return
        if (coupons.isNotEmpty()) return error(tr(S.NoticeGiftNoCoupons))
        val p = giftCardProduct(amount)
        val i = lines.indexOfFirst { it.product.code == p.code }
        val line = if (i >= 0) lines[i].copy(quantity = lines[i].quantity + 1).also { lines[i] = it } else Line(nextLineId++, p, 1).also { lines.add(it) }
        onAdded(line, p)
    }

    val giftCardsInBasket: Grosze get() = lines.filter { isGiftCardLine(it) }.sumOf { it.regularTotal }

    /** Cena produktu na ekranie (w trybie dla dzieci zaokrąglona do pełnych złotych). */
    fun shownProduct(p: Product): Product =
        if (settings.kidsMode && settings.on(Opt.KidsRoundPrices) && !cashierMode && !isGiftCardProduct(p)) {
            p.copy(price = KidsGames.roundPrice(p.price), loyaltyPrice = null, promo = null)
        } else p

    /** Punkty zarezerwowane na nagrody wybrane w tych zakupach. */
    val reservedPoints: Int by derivedStateOf {
        rewards.sumOf { it.points } + lines.mapNotNull { rewardById(it.rewardId) }.sumOf { it.points }
    }
    val availablePoints: Int get() = (customer?.points ?: 0) - reservedPoints
    val pointsToEarn: Int by derivedStateOf {
        if (!loyaltyActive) 0
        else Loyalty.points(totals.productsTotal - giftCardsInBasket, settings.pointsPerZloty, customerTier, doublePointsToday)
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
        val limit = settings.num(Opt.QueueAlert)
        if (limit > 0 && shop.queue.waiting.size == limit) outbox.alert("${settings.kioskName}: w kolejce czeka już $limit osób")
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
            issuedVoucher != null || showNipDialog || stillHereSeconds != null || showCharityInfo ||
            allergenAlert != null || doubleScan != null || showPromoCode || showGiftSale

    /** Kod z kamery. Ten sam kod ignorujemy przez chwilę, żeby nie nabić go podwójnie. */
    fun onCameraCode(code: String) {
        val now = System.currentTimeMillis()
        if (checkMode != null) {
            if (code == lastCameraCode && now - lastCameraTime < 2000) return
            lastCameraCode = code
            lastCameraTime = now
            checkCode(code)
            return
        }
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
        if (checkMode != null) return checkCode(code)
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
        shop.issuedCoupons.find(code)?.let { ic ->
            ic.problem(System.currentTimeMillis(), loyaltyPhone.ifBlank { null })?.let { error(it); return false }
            return applyCoupon(ic.toCoupon())
        }
        if (code.length == 13 && code.startsWith("24")) {
            shop.shoppingLists.find(code)?.let { list ->
                shoppingList = list
                scanBeep++
                info(tr(S.NoticeListLoaded, list.items.size))
                say(tr(S.SayListLoaded))
                return true
            }
        }
        // Kod kreskowy z paragonu (P + numer): w kasie pracownika otwiera zwrot, tu — informacja
        Regex("P(\\d{1,9})").matchEntire(code)?.let { m ->
            val n = m.groupValues[1].toInt()
            if (cashierMode && cashier != null) {
                returnPrefill = n
                cashierDialog = CashierDialog.Return
            } else {
                info(tr(S.NoticeReceiptScanned, n))
            }
            return true
        }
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
        // Ten sam kod drugi raz w ciągu kilku sekund — zapytamy, czy to dwie sztuki
        val now = System.currentTimeMillis()
        val twice = settings.on(Opt.DoubleScan) && !cashierMode && !product.isWeighed && code == lastAddCode && now - lastAddTime < 4000
        lastAddCode = code
        lastAddTime = now
        val before = itemCount(lines)
        selectProduct(product)
        if (twice && itemCount(lines) > before && allergenAlert == null) doubleScan = product
        return true
    }

    /** Numer paragonu do zwrotu (zeskanowany kod z paragonu). */
    var returnPrefill by mutableStateOf<Int?>(null)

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
        if (lines.any { isGiftCardLine(it) }) {
            error(tr(S.NoticeGiftNoCoupons))
            return false
        }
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
    fun selectProduct(original: Product) {
        activity()
        if (locked) return
        if (original.withdrawn) {
            error(tr(S.NoticeWithdrawn, original.name))
            say(tr(S.SayWithdrawn))
            return
        }
        if (isGiftCardProduct(original) && coupons.isNotEmpty()) return error(tr(S.NoticeGiftNoCoupons))
        val product = shownProduct(original)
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
        onAdded(line, product, 1)
    }

    private fun addPiece(product: Product, quantity: Int = 1) {
        if (expressBlocked(product, quantity)) return
        if (product.limit > 0 && !cashierMode) {
            val have = lines.filter { it.product.code == product.code && !it.isWeighed }.sumOf { it.quantity }
            if (have + quantity > product.limit) {
                error(tr(S.LimitReached, product.name, product.limit))
                return
            }
        }
        val index = lines.indexOfFirst { it.product.code == product.code && !it.isWeighed && !it.isSpecial }
        val line = if (index >= 0) {
            lines[index].copy(quantity = lines[index].quantity + quantity).also { lines[index] = it }
        } else {
            Line(nextLineId++, product, quantity).also { lines.add(it) }
        }
        onAdded(line, product, quantity)
    }

    private fun onAdded(line: Line, product: Product, added: Int = 1) {
        lastLineId = line.id
        scanBeep++
        if (product.ageRestricted && !ageVerified) {
            notice = Notice(tr(S.NoticeAgeNeeded, product.name), isError = true)
            say(tr(S.SayAge))
        } else {
            info(tr(S.NoticeAdded, product.name) + if (product.lastPieces) " · " + tr(S.LastPieces) else "")
        }
        val undoSeconds = settings.num(Opt.UndoSeconds)
        if (undoSeconds > 0 && !cashierMode) {
            undoLineId = line.id
            undoQty = added
            undoUntil = System.currentTimeMillis() + undoSeconds * 1000L
        }
        checkAllergens(product)
        checkBudget()
        updateHint(line, product)
    }

    // ---------- Podpowiedzi przy zakupach ----------
    /** Jedna podpowiedź pod listą (zestaw, „weź jeszcze”, próg kwotowy). */
    var hint by mutableStateOf<String?>(null)
        private set

    fun dismissHint() { hint = null; activity() }

    private fun updateHint(line: Line, product: Product) {
        if (!settings.on(Opt.Hints) || cashierMode) { hint = null; return }
        val now = System.currentTimeMillis()
        val promos = shop.promotions.all.toList()
        val current = lines.firstOrNull { it.id == line.id } ?: line
        hint = Suggestions.multiBuyMissing(current, promos, now, loyaltyActive)?.let { (n, p) -> tr(S.HintMulti, n, p.describe) }
            ?: Suggestions.crossSell(product, lines.toList(), promos, shop.products.all.toList(), now, loyaltyActive)
                ?.let { (other, p) -> tr(S.HintBundle, other.name, p.describe) }
            ?: Suggestions.thresholdMissing(totals.regular - totals.lineDiscount, promos, now, loyaltyActive)
                ?.let { (missing, p) -> tr(S.HintThreshold, formatPrice(missing), p.describe) }
            ?: Suggestions.boughtTogether(product.code, shop.sales.allSales, lines.map { it.product.code }.toSet())
                ?.let { shop.products.find(it) }?.takeIf { !it.withdrawn && !it.isBag }?.let { tr(S.HintTogether, it.name) }
    }

    /** Tańszy zamiennik w przeliczeniu na kg / l / szt. (karta produktu). */
    fun cheaperAlternative(p: Product): Product? = Suggestions.cheaperAlternative(p, shop.products.all.toList())

    // ---------- Historia klienta z kartą ----------
    val customerHistory: List<SaleRecord> by derivedStateOf {
        if (loyaltyActive) Suggestions.history(loyaltyPhone, shop.sales.allSales) else emptyList()
    }
    val customerFavorites: List<Product> by derivedStateOf {
        if (!loyaltyActive) emptyList()
        else Suggestions.favorites(loyaltyPhone, shop.sales.allSales).mapNotNull { shop.products.find(it) }.filter { !it.withdrawn && !it.isBag }
    }
    val customerSavedYear: Grosze by derivedStateOf {
        if (loyaltyActive) Suggestions.savedThisYear(loyaltyPhone, shop.sales.allSales, System.currentTimeMillis()) else 0
    }

    /** „Dodaj ponownie” — wszystkie sztukowe pozycje z poprzedniego paragonu. */
    fun addAgain(sale: SaleRecord) {
        activity()
        if (locked) return
        sale.items.forEach { item ->
            val p = shop.products.find(item.code) ?: return@forEach
            if (p.withdrawn || p.isWeighed || p.isBag || p.ageRestricted) return@forEach
            addPiece(shownProduct(p), item.amount.toInt().coerceIn(1, 20))
        }
    }

    /** Najbliższa nagroda za punkty, której klient jeszcze nie ma (nazwa i brakujące punkty). */
    val nextReward: Pair<String, Int>? get() {
        if (!loyaltyActive) return null
        val pts = availablePoints
        return DefaultCatalog.rewards.filter { it.points > pts }.minByOrNull { it.points }?.let { it.name to (it.points - pts) }
    }

    /** Przelicznik na euro dla turystów (null = kurs nieustawiony). */
    fun eurText(amount: Grosze): String? = pl.mostudio.kasa.data.Currency.eur(amount, settings.text(Opt.EurRate))

    /** Pomysły na danie z tego, co w koszyku (lub na paragonie). */
    fun recipesFor(names: List<String>): List<Pair<pl.mostudio.kasa.data.Recipe, String?>> =
        if (settings.on(Opt.Recipes)) pl.mostudio.kasa.data.Recipes.match(names) else emptyList()

    /** Okolicznościowe powitanie (🎄 w grudniu). */
    val seasonGreeting: String? get() = if (settings.on(Opt.SeasonalGreeting)) pl.mostudio.kasa.data.Season.greeting(System.currentTimeMillis()) else null

    /** Minuty do zamknięcia sklepu (gdy blisko). */
    var closingIn by mutableStateOf<Int?>(null)
        private set

    /** Klient zgłasza, że cena na półce jest inna — zadanie dla obsługi i powiadomienie. */
    private val reportedPrices = mutableSetOf<String>()

    fun reportShelfPrice(p: Product) {
        activity()
        if (reportedPrices.add(p.code)) {
            val now = System.currentTimeMillis()
            shop.tasks.add("Sprawdź cenę na półce: ${p.name} (w kasie ${formatPrice(p.price)})", settings.kioskName, now, auto = "price:${p.code}")
            outbox.alert("${settings.kioskName}: klient zgłasza inną cenę na półce — ${p.name} (w kasie ${formatPrice(p.price)})")
        }
        infoProduct = null
        info(tr(S.ReportPriceThanks))
    }

    // ---------- Tryb czyszczenia ekranu ----------
    var cleaningUntil by mutableStateOf(0L)
        private set

    fun startCleaning(who: String = "kasa") {
        cleaningUntil = System.currentTimeMillis() + settings.num(Opt.CleaningSeconds) * 1000L
        shop.audit.add(who, "Tryb czyszczenia ekranu", "kasa")
        showStaffPanel = false
    }

    fun endCleaning() { cleaningUntil = 0L; activity() }

    /** Kupon dla co N-tego klienta (ekran końcowy). */
    var completedMilestone by mutableStateOf<pl.mostudio.kasa.data.IssuedCoupon?>(null)
        private set

    /** Klient ma własną torbę — punkty eko. */
    var ownBag by mutableStateOf(false)
        private set

    fun useOwnBag() {
        ownBag = true
        info(tr(S.OwnBagThanks))
        closeBagsAndPay()
    }

    /** Produkt tygodnia (kod z ustawień) na ekranie startowym. */
    val productOfWeek: Product? get() = settings.text(Opt.ProductOfWeek).takeIf { it.isNotBlank() }?.let { shop.products.find(it) }?.takeIf { !it.withdrawn }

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
        onAdded(line, product, 1)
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
        val from = settings.grosze(Opt.FreeBagFrom)
        if (from > 0 && totals.regular >= from && lines.none { it.manualReason == FREE_BAG }) {
            val i = lines.indexOfFirst { it.product.code == product.code && !it.isSpecial }
            if (i >= 0 && lines[i].quantity == 1) {
                lines[i] = lines[i].copy(manualPercent = 100, manualReason = FREE_BAG)
                info(tr(S.FreeBag))
            }
        }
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
        if (settings.on(Opt.CardReminder) && !loyaltyActive && !cashierMode) paymentNote = tr(S.CardReminder)
    }

    fun backToShopping() {
        // Po zapłaceniu części kwoty trzeba dokończyć płatność
        if (paidParts.isNotEmpty()) {
            paymentNote = tr(S.SplitFinishFirst, formatPrice(remainingToPay))
            errorBeep++
            return
        }
        paymentJob?.cancel()
        returnCash()
        paymentNote = null
        partAmount = null
        qrToken = null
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
                if (settings.on(Opt.QrPayment) && panelAddress != null) add(PaymentMethod.Qr)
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
        val toPay = currentDue
        val after = cashInserted.withCash(mapOf(d to 1))
        val given = after.cashTotal()
        if (given < toPay) {
            cashInserted = after
            paymentNote = null
            scanBeep++
            return
        }
        var change = shop.cash.changeFor(given - toPay, after)
        changeVoucherAmount = 0
        if (change == null && settings.on(Opt.ChangeVoucher)) {
            // Brakuje monet: wydajemy ile się da, a resztę na bon
            val best = bestChange(given - toPay, after)
            if (best != null) {
                change = best
                changeVoucherAmount = given - toPay - best.cashTotal()
            }
        }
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
        partPaid(PaymentMethod.Cash)
    }

    /** Reszta na bon: ile reszty dostanie klient na bonie (gdy w kasecie brakuje monet). */
    var changeVoucherAmount by mutableIntStateOf(0)
        private set

    /** Największa reszta (do 5 zł mniej), którą da się wydać z kasety. */
    private fun bestChange(amount: Grosze, inserted: Map<Denomination, Int>): Map<Denomination, Int>? {
        for (less in 1..minOf(500, amount)) {
            shop.cash.changeFor(amount - less, inserted)?.let { return it }
        }
        return null
    }

    // ---------- Płatność dzielona ----------
    /** Już zapłacone części (metoda, kwota). */
    val paidParts = mutableStateListOf<Amount>()
    /** Kwota bieżącej części (null = cała reszta). */
    var partAmount by mutableStateOf<Grosze?>(null)
        private set
    val remainingToPay: Grosze get() = totals.toPay - paidParts.sumOf { it.value }
    val currentDue: Grosze get() = partAmount ?: remainingToPay
    private var splitCashGiven = 0
    private var splitChange = 0

    fun openSplit() {
        if (!settings.on(Opt.SplitPayment) || paymentState != PaymentState.ChooseMethod) return
        activity()
        paymentState = PaymentState.SplitAmount
    }

    fun choosePartAmount(amount: Grosze?) {
        activity()
        if (amount != null && (amount <= 0 || amount >= remainingToPay)) {
            paymentNote = tr(S.SplitTooMuch, formatPrice(remainingToPay))
            errorBeep++
            return
        }
        partAmount = amount
        paymentNote = amount?.let { tr(S.SplitNow, formatPrice(it)) }
        paymentState = PaymentState.ChooseMethod
    }

    /** Część albo całość zapłacona metodą [method]. */
    private fun partPaid(method: PaymentMethod) {
        val amount = currentDue
        if (paidParts.isEmpty() && partAmount == null) {
            finishTransaction()
            return
        }
        if (amount < remainingToPay) {
            paidParts += Amount(method.label, amount)
            if (method == PaymentMethod.Cash) {
                if (!settings.demoMode) shop.cash.settle(cashInserted, cashChange)
                splitCashGiven += cashInserted.cashTotal()
                splitChange += cashChange.cashTotal()
                cashInserted = emptyMap()
                cashChange = emptyMap()
            }
            if (method == PaymentMethod.Wallet && !settings.demoMode) shop.kids.pay(amount)
            partAmount = null
            paymentMethod = null
            paymentState = PaymentState.ChooseMethod
            paymentNote = tr(S.SplitPaid, formatPrice(amount), formatPrice(remainingToPay))
            say(paymentNote!!)
        } else {
            finishTransaction()
        }
    }

    // ---------- PIN na terminalu ----------
    var pinAttempts by mutableIntStateOf(0)
        private set

    /** Czy płatność kartą tej kwoty wymaga PIN-u (limit zbliżeniowy). */
    private fun needsPin(method: PaymentMethod): Boolean {
        if (method != PaymentMethod.Card) return false
        val limit = settings.grosze(Opt.ContactlessLimit)
        return limit == 0 || currentDue > limit
    }

    /** PIN wpisany na terminalu (na niby): „0000” = błędny PIN, 3 razy = odrzucenie. */
    fun submitPin(pin: String) {
        if (paymentState != PaymentState.EnterPin || pin.length != 4) return
        activity()
        paymentJob?.cancel()
        if (pin == "0000") {
            pinAttempts++
            if (pinAttempts >= 3) {
                paymentJob = viewModelScope.launch { process(approved = false, S.Authorizing) }
            } else {
                paymentNote = tr(S.TerminalPinWrong, 3 - pinAttempts)
                errorBeep++
            }
            return
        }
        paymentNote = null
        paymentJob = viewModelScope.launch { process(approved = true, S.Authorizing) }
    }

    // ---------- Płatność kodem QR (telefon w tej samej sieci Wi-Fi) ----------
    var qrToken by mutableStateOf<String?>(null)
        private set

    val qrPaymentUrl: String? get() = qrToken?.let { t -> panelAddress?.let { "$it/p?t=$t" } }

    /** Telefon klienta potwierdził płatność (strona /p). */
    fun approveQr(token: String): Boolean {
        if (paymentState != PaymentState.WaitingForQr || token.isBlank() || token != qrToken) return false
        qrToken = null
        paymentJob?.cancel()
        paymentJob = viewModelScope.launch { process(approved = true, S.Authorizing) }
        return true
    }

    /** Kwota płatności QR (dla strony na telefonie). */
    fun qrAmount(token: String): Grosze? = if (paymentState == PaymentState.WaitingForQr && token == qrToken) currentDue else null

    // ---------- Podgląd paragonu przed zapłatą ----------
    var showReceiptPreview by mutableStateOf(false)
        private set

    fun openReceiptPreview() { showReceiptPreview = true; activity() }
    fun closeReceiptPreview() { showReceiptPreview = false; activity() }

    /** Paragon tak, jak zostanie wydrukowany (bez numeru — ten dostanie po zapłacie). */
    fun previewRows(): List<ReceiptRow> {
        val t = totals
        val ctx = priceContext
        return buildList {
            add(ReceiptRow(settings.storeName, center = true, bold = true, big = true))
            add(ReceiptRow(settings.storeAddress, center = true))
            add(ReceiptRow(""))
            add(ReceiptRow("PODGLĄD — PRZED ZAPŁATĄ", center = true, bold = true))
            add(ReceiptRow("----------------------------------------"))
            lines.forEach { l ->
                add(ReceiptRow(l.product.name))
                add(ReceiptRow("  " + l.detail(), formatPrice(l.regularTotal) + " " + l.product.vat.letter))
                ctx.discounts(l).forEach { (label, v) -> add(ReceiptRow("  $label", formatPrice(-v))) }
                if (l.depositTotal > 0) add(ReceiptRow("  Kaucja za opakowanie", formatPrice(l.depositTotal)))
            }
            add(ReceiptRow("----------------------------------------"))
            t.bundles.filter { it.value > 0 }.forEach { add(ReceiptRow(it.label, formatPrice(-it.value))) }
            t.coupons.filter { it.value > 0 }.forEach { add(ReceiptRow("Kupon: ${it.label}", formatPrice(-it.value))) }
            t.rewards.filter { it.value > 0 }.forEach { add(ReceiptRow(it.label, formatPrice(-it.value))) }
            if (t.deposits > 0) add(ReceiptRow("Kaucja za opakowania", formatPrice(t.deposits)))
            t.vouchers.filter { it.value > 0 }.forEach { add(ReceiptRow(it.label, formatPrice(-it.value))) }
            t.giftCards.filter { it.value > 0 }.forEach { add(ReceiptRow(it.label, formatPrice(-it.value))) }
            if (t.donation > 0) add(ReceiptRow("Darowizna: ${settings.charityName}", formatPrice(t.donation)))
            add(ReceiptRow(""))
            add(ReceiptRow("SUMA PLN", formatPrice(t.toPay), bold = true, big = true))
            if (t.discount > 0) add(ReceiptRow("Twoja oszczędność", formatPrice(t.discount)))
        }
    }

    // ---------- Paragon: drukowany / e-paragon / bez paragonu ----------
    var receiptChoice by mutableStateOf("print")
        private set

    fun chooseReceipt(choice: String) {
        if (choice in setOf("print", "email", "none")) receiptChoice = choice
        activity()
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
        changeVoucherAmount = 0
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
                if (wallet < currentDue) {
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
                        partPaid(PaymentMethod.Wallet)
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
                partPaid(PaymentMethod.Demo)
            }
            PaymentMethod.Qr -> {
                qrToken = randomKey() + randomKey()
                paymentState = PaymentState.WaitingForQr
                say(tr(S.SayQr))
            }
            else -> {
                paymentState = PaymentState.WaitingForCard
                pinAttempts = 0
                say(tr(if (method == PaymentMethod.Phone) S.SayTapPhone else S.SayTapCard))
                paymentJob = viewModelScope.launch {
                    delay(4000)
                    if (needsPin(method)) {
                        paymentState = PaymentState.EnterPin
                        say(tr(S.SayEnterPin))
                    } else {
                        process(approved = true, S.Authorizing)
                    }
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
            partPaid(paymentMethod ?: PaymentMethod.Card)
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
        qrToken = null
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
        // Tryb szkoleniowy kasy pracownika: paragon jak prawdziwy, ale bez skutków (stany, kaseta, punkty)
        val training = cashierMode && settings.on(Opt.TrainingMode)
        val noEffects = demo || training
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
        val split = paidParts.isNotEmpty()
        val payments = if (split) paidParts.toList() + Amount(method.label, currentDue) else emptyList()
        val cashGiven = splitCashGiven + if (method == PaymentMethod.Cash) cashInserted.cashTotal() else 0
        val changeGiven = splitChange + if (method == PaymentMethod.Cash) cashChange.cashTotal() else 0
        var kidsDone = false
        var kidsTaskText = ""
        var sticker: String? = null
        if (settings.kidsMode && !cashierMode) {
            kidsDone = kidsProgress?.done == true
            kidsTaskText = shop.kids.task?.describe(Lang.PL).orEmpty()
            if (!demo && method == PaymentMethod.Wallet) shop.kids.pay(currentDue)
            sticker = shop.kids.finishShopping(kidsDone, shop.products.all, promoCodes(), now)
        }
        if (!noEffects && method == PaymentMethod.Cash) shop.cash.settle(cashInserted, cashChange)
        // Cashback: kasjer wypłaca gotówkę z kasety przy płatności kartą
        val cashbackPaid = if (method == PaymentMethod.Card && cashierMode) cashback else 0
        if (!noEffects && cashbackPaid > 0) shop.cash.changeFor(cashbackPaid, emptyMap())?.let { shop.cash.settle(emptyMap(), it) }
        // Karty podarunkowe kupione na tym paragonie
        val soldCards = if (noEffects) emptyList() else lines.filter { isGiftCardLine(it) }.flatMap { l ->
            List(l.quantity) { shop.giftCards.create(l.product.price, "Kasa") }
        }
        val changeVoucher = if (!noEffects && method == PaymentMethod.Cash && changeVoucherAmount > 0) shop.vouchers.issue(changeVoucherAmount, 0) else null
        val couponCodes = coupons.map { it.code }
        val lottery = settings.grosze(Opt.LotteryMin).let { min -> if (!noEffects && min > 0 && t.toPay >= min) "%06d".format(number) else "" }
        val scratchPrize = settings.grosze(Opt.ScratchMin).let { min ->
            if (!noEffects && !cashierMode && min > 0 && t.toPay >= min) ScratchCard.draw(number * 7919L + now / 1000) else null
        }
        val scratchCoupon = scratchPrize?.takeIf { it.wins }?.let {
            shop.issuedCoupons.issue(it.name, it.percent, it.amount, it.minBasket, "scratch", now, "Zdrapka")
        }
        mobileBaskets.forEach { shop.mobileBaskets.markUsed(it, number) }
        var newVoucher: Voucher? = null
        var pointsEarned = 0
        var pointsUsed = 0
        var balance: Int? = null
        if (!noEffects) {
            if (t.voucherRemainder > 0) newVoucher = shop.vouchers.issue(t.voucherRemainder, 0)
            vouchers.forEach { shop.vouchers.markUsed(it.code, number) }
            giftCards.forEachIndexed { i, g -> shop.giftCards.charge(g.code, t.giftCards.getOrNull(i)?.value ?: 0) }
            lines.mapNotNull { it.shortDate }.forEach { shop.labels.markUsed(it.code, number) }
            if (loyalty) {
                pointsEarned = pointsToEarn + if (ownBag) settings.num(Opt.OwnBagPoints) else 0
                pointsUsed = reservedPoints
                customer = shop.customers.recordPurchase(loyaltyPhone, t.toPay, pointsEarned, pointsUsed)
                balance = customer?.points
                if (coupons.any { it.code == Loyalty.BIRTHDAY_CODE }) {
                    shop.customers.useBirthday(loyaltyPhone, java.util.Calendar.getInstance().get(java.util.Calendar.YEAR))
                }
                if (stampsEvery > 0) {
                    val earned = Loyalty.stampsEarned(lines, stampsCategory)
                    val used = if (stampRewardTaken) stampsEvery else 0
                    if (earned != 0 || used != 0) customer = shop.customers.addStamps(loyaltyPhone, earned - used)
                }
            }
            shop.issuedCoupons.markUsed(couponCodes, number)
        }
        val record = SaleRecord(
            number = number, timestamp = now, durationMs = now - (startedAt ?: now), approvals = approvals.toList(),
            items = items, regular = t.regular, lineDiscount = t.lineDiscount,
            coupons = t.coupons.filter { it.value > 0 }, deposits = t.deposits,
            vouchers = t.vouchers.filter { it.value > 0 }, toPay = t.toPay,
            loyalty = loyalty, demo = demo, vat = t.vat,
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
            payments = payments,
            method = if (split) "Płatność dzielona" else method.label,
            lottery = lottery,
            scratchPrize = scratchPrize?.name.orEmpty(),
            scratchCode = scratchCoupon?.code,
            receiptChoice = receiptChoice,
            training = training,
            voids = receiptVoids,
            giftCardsSold = soldCards.map { it.code },
            changeVoucherCode = changeVoucher?.code,
            changeVoucherAmount = changeVoucher?.amount ?: 0,
            couponCodes = couponCodes,
            tier = customerTier?.label.orEmpty(),
        )
        shop.sales.add(record)
        if (!noEffects) {
            shop.products.adjustStocks(lines.groupBy { it.product.code }.mapValues { (_, ls) -> -ls.sumOf { it.amount } })
            outbox.checkLowStock(lines.map { it.product.code }.toSet())
            val big = settings.grosze(Opt.BigPurchase)
            if (big > 0 && t.toPay >= big) outbox.alert("${settings.kioskName}: duże zakupy ${formatPrice(t.toPay)} (paragon nr $number, ${record.method})")
            checkDailyGoal(now)
        }
        completedMilestone = null
        if (!noEffects && !training && pl.mostudio.kasa.data.Milestone.hit(number, settings.num(Opt.MilestoneEvery))) {
            val pct = settings.num(Opt.MilestonePercent)
            completedMilestone = shop.issuedCoupons.issue("Nagroda dla $number. klienta", pct, 0, 0, "milestone", now, "kasa", validDays = 60)
            outbox.alert("${settings.kioskName}: 🎉 paragon nr $number — klient dostał kupon −$pct%")
        }
        // E-paragon PDF zapisujemy w tle
        val file = shop.receiptFile(number)
        val barcode = if (settings.on(Opt.ReceiptBarcode)) "P$number" else null
        viewModelScope.launch(Dispatchers.IO) {
            runCatching { ReceiptPdf.write(ReceiptContent.forSale(record), file, barcode = barcode) }
        }
        completedGiftCards = soldCards
        completedChangeVoucher = changeVoucher
        scratched = false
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

    /** Karty podarunkowe sprzedane w ostatnich zakupach (kody na ekranie końcowym). */
    var completedGiftCards by mutableStateOf<List<GiftCard>>(emptyList())
        private set
    var completedChangeVoucher by mutableStateOf<Voucher?>(null)
        private set
    /** Zdrapka odkryta przez klienta. */
    var scratched by mutableStateOf(false)
        private set

    fun scratch() {
        if (!scratched) {
            scratched = true
            completed?.let { if (it.scratchCode != null) say(tr(S.SayScratchWin)) }
        }
    }

    /** Storna w bieżącym paragonie (kasa pracownika). */
    private var receiptVoids = 0

    private var goalReachedDay: String? = null

    private fun checkDailyGoal(now: Long) {
        val goal = settings.grosze(Opt.DailyGoal)
        if (goal <= 0) return
        val day = Dates.dayKey(now)
        if (goalReachedDay == day) return
        val from = Dates.startOfDay(now)
        val revenue = shop.sales.allSales.filter { it.timestamp >= from && !it.demo && !it.training }.sumOf { it.toPay }
        if (revenue >= goal) {
            goalReachedDay = day
            outbox.alert("${settings.kioskName}: cel dnia osiągnięty — utarg ${formatPrice(revenue)} (cel ${formatPrice(goal)})")
        }
    }

    fun rate(stars: Int) {
        val sale = completed ?: return
        shop.ratings.rate(sale.number, stars)
        if (stars <= 2 && rating == null && settings.on(Opt.BadRatingAlert) && !sale.training) {
            outbox.alert("${settings.kioskName}: niska ocena zakupów ($stars/5), paragon nr ${sale.number}")
        }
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
        hint = null
        ownBag = false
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
        // nowe funkcje
        largeText = false; highContrast = false; lowMode = false; slowVoice = false; showAccessibility = false
        checkMode = null; checkProduct = null; checkGiftCard = null; checkMissing = null
        infoProduct = null; myAllergens = emptySet(); showAllergens = false; allergenAlert = null
        budget = null; showBudget = false; budgetWarned = false
        undoLineId = null; undoUntil = 0L; doubleScan = null; lastAddCode = ""
        shoppingList = null; customerTier = null; birthdayToday = false; showPromoCode = false; showGiftSale = false
        paidParts.clear(); partAmount = null; splitCashGiven = 0; splitChange = 0; pinAttempts = 0; qrToken = null
        changeVoucherAmount = 0; receiptChoice = "print"; returnPrefill = null; receiptVoids = 0
        completedGiftCards = emptyList(); completedChangeVoucher = null; scratched = false
        managerRequest = null; lastSpoken = null; showReceiptPreview = false
        if (cashierMode && cashier != null) beginCashierTransaction()
    }

    // ---------- Co minutę: plan cen, kopie, zadania, powiadomienia, kieszonkowe, godziny ----------
    private var lastMinuteDay: String? = null
    private var expiryAlertDay: String? = null
    private var weeklyDay: String? = null
    private var batteryAlertAt = 0L

    private fun onMinute(now: Long) {
        val day = Dates.dayKey(now)
        val hour = Dates.hour(now)
        updateHours(now)
        shop.applyScheduledPrices(now).takeIf { it.isNotEmpty() }?.let { changed ->
            outbox.alert("${settings.kioskName}: weszły zaplanowane zmiany cen: ${changed.joinToString("; ")}")
        }
        if (lastMinuteDay != day) {
            lastMinuteDay = day
            if (settings.on(Opt.AutoBackup)) {
                viewModelScope.launch(Dispatchers.IO) { runCatching { AutoBackup.run(shop.backupsDir, day) { shop.backupJson() } } }
            }
        }
        // Zadania od kasy i ostrzeżenie o datach ważności — rano (albo przy pierwszym uruchomieniu po 7:00)
        if (hour >= 7 && expiryAlertDay != day) {
            expiryAlertDay = day
            val days = settings.num(Opt.ExpiryDays)
            val expiring = if (days > 0) Warehouse.expiring(shop.batches.all, shop.products.all, day, days) else emptyList()
            shop.tasks.autoGenerate(shop.products.all, expiring, now)
            if (expiring.isNotEmpty()) {
                outbox.alert("${settings.kioskName}: kończą się daty ważności:\n" + expiring.take(10).joinToString("\n") { e ->
                    val name = shop.products.find(e.batch.code)?.name ?: e.batch.code
                    "• $name — ${if (e.daysLeft < 0) "po terminie" else "do ${e.batch.expiry}"}"
                })
            }
        }
        // Podsumowanie tygodnia: niedziela o godzinie raportu
        if (settings.on(Opt.WeeklySummary) && Loyalty.weekday(now) == 7 && hour >= settings.reportHour && weeklyDay != day) {
            weeklyDay = day
            outbox.alert(telegramActions.week())
        }
        // Słaba bateria tabletu (raz na godzinę)
        val b = battery
        if (settings.on(Opt.BatteryAlert) && b != null && b <= 15 && !charging && now - batteryAlertAt > 3_600_000L) {
            batteryAlertAt = now
            outbox.alert("${settings.kioskName}: bateria tabletu $b% — podłącz ładowarkę")
        }
        kidsPocketMoney(now)
    }

    // ---------- Stan tabletu i podgląd ekranu (dla panelu) ----------
    var battery by mutableStateOf<Int?>(null)
        private set
    var charging by mutableStateOf(false)
        private set

    fun onBattery(percent: Int, plugged: Boolean) {
        battery = percent
        charging = plugged
    }

    /** Panel prosi o podgląd ekranu (zrzut robi aktywność, gdy ktoś patrzy). */
    @Volatile var previewWantedAt = 0L
    @Volatile var screenJpeg: ByteArray? = null

    // ---------- Koszyk po ponownym uruchomieniu ----------
    private fun basketData(): BasketSnapshot.Data? {
        if (cashierMode || screen != Screen.Shopping || lines.isEmpty()) return null
        return BasketSnapshot.Data(
            lines = lines.filter { it.rewardId == null && it.shortDate == null && !isGiftCardLine(it) }.map { l ->
                ParkedLine(l.product.code, l.quantity, l.grams, null, l.manualPercent, l.manualAmount, l.manualReason)
            },
            loyaltyPhone = loyaltyPhone.ifBlank { null },
            couponCodes = coupons.map { it.code }.filter { it != Loyalty.BIRTHDAY_CODE },
            lang = lang.name,
            startedAt = startedAt ?: System.currentTimeMillis(),
            savedAt = System.currentTimeMillis(),
        )
    }

    private fun restoreBasket() {
        if (!settings.on(Opt.RestoreBasket) || cashierMode) {
            shop.basketFile.delete()
            return
        }
        val d = BasketSnapshot.restore(shop.basketFile, System.currentTimeMillis()) ?: return
        screen = Screen.Shopping
        tab = ShopTab.Scan
        startedAt = d.startedAt
        lang = runCatching { Lang.valueOf(d.lang) }.getOrDefault(Lang.PL)
        d.lines.forEach { pl ->
            val p = shop.products.find(pl.code) ?: return@forEach
            lines.add(Line(nextLineId++, p, if (p.isWeighed) 1 else pl.quantity.coerceAtLeast(1), grams = pl.grams,
                manualPercent = pl.manualPercent, manualAmount = pl.manualAmount, manualReason = pl.manualReason))
        }
        d.loyaltyPhone?.let { phone ->
            loyaltyPhone = phone
            loyaltyActive = true
            customer = shop.customers.find(phone) ?: shop.customers.join(phone)
        }
        d.couponCodes.forEach { code ->
            (DefaultCatalog.coupons.firstOrNull { it.code == code } ?: shop.issuedCoupons.find(code)?.toCoupon())?.let { coupons.add(it) }
        }
        lastLineId = lines.lastOrNull()?.id
        info(tr(S.NoticeBasketRestored, itemCount(lines)))
        shop.audit.add("Kasa", "Przywrócono koszyk po ponownym uruchomieniu (${lines.size} pozycji)", "kasa")
        activity()
    }

    // ---------- Gry dla dzieci i kieszonkowe ----------
    var kidsGame by mutableStateOf<KidsGame?>(null)
        private set
    var kidsGameScore by mutableIntStateOf(0)
        private set
    private val gameRandom = Random(System.nanoTime())

    fun openKidsGame(kind: Int) {
        if (!settings.kidsMode || !settings.on(Opt.KidsGames)) return
        activity()
        kidsGame = when (kind) {
            0 -> KidsGame.ChangeGame(KidsGames.changeQuestion(shop.products.all, gameRandom))
            1 -> KidsGame.SumGame(KidsGames.sumQuestion(shop.products.all, gameRandom))
            else -> KidsGame.CheaperGame(KidsGames.cheaperQuestion(gameRandom))
        }
        say(gameQuestionText())
    }

    fun closeKidsGame() { kidsGame = null; activity() }

    fun nextKidsGame() {
        val kind = when (kidsGame) {
            is KidsGame.ChangeGame -> 0
            is KidsGame.SumGame -> 1
            else -> 2
        }
        openKidsGame(kind)
    }

    private fun gameQuestionText(): String = when (val g = kidsGame) {
        is KidsGame.ChangeGame -> tr(S.GameChangeQuestion, g.q.productName, spokenPrice(g.q.price), spokenPrice(g.q.paid))
        is KidsGame.SumGame -> tr(S.GameSumQuestion)
        is KidsGame.CheaperGame -> tr(S.GameCheaperQuestion, g.q.name)
        null -> ""
    }

    fun gamePickCoin(d: Denomination) {
        val g = kidsGame as? KidsGame.ChangeGame ?: return
        if (g.ok == true) return
        kidsGame = g.copy(picked = g.picked.withCash(mapOf(d to 1)), ok = null)
        scanBeep++
        activity()
    }

    fun gameClear() {
        when (val g = kidsGame) {
            is KidsGame.ChangeGame -> kidsGame = g.copy(picked = emptyMap(), ok = null)
            is KidsGame.SumGame -> kidsGame = g.copy(input = "", ok = null)
            else -> Unit
        }
        activity()
    }

    fun gameType(ch: Char) {
        val g = kidsGame as? KidsGame.SumGame ?: return
        if (g.ok == true || g.input.length >= 4) return
        kidsGame = g.copy(input = g.input + ch, ok = null)
        activity()
    }

    fun gameCheck() {
        val result = when (val g = kidsGame) {
            is KidsGame.ChangeGame -> (g.picked.cashTotal() == g.q.answer).also { kidsGame = g.copy(ok = it) }
            is KidsGame.SumGame -> ((g.input.toIntOrNull() ?: -1) * 100 == g.q.answer).also { kidsGame = g.copy(ok = it) }
            else -> return
        }
        gameResult(result)
    }

    fun gameChoose(i: Int) {
        val g = kidsGame as? KidsGame.CheaperGame ?: return
        if (g.ok == true) return
        val ok = i == g.q.answer
        kidsGame = g.copy(picked = i, ok = ok)
        gameResult(ok)
    }

    private fun gameResult(ok: Boolean) {
        activity()
        if (ok) {
            kidsGameScore++
            scanBeep++
            say(tr(S.GameRight))
        } else {
            errorBeep++
            say(tr(S.GameWrong))
        }
    }

    private fun kidsPocketMoney(now: Long) {
        val amount = settings.grosze(Opt.KidsPocketMoney)
        if (!settings.kidsMode || amount <= 0) return
        if (Loyalty.weekday(now) != settings.num(Opt.KidsPocketDay) || Dates.hour(now) < 8) return
        val week = Dates.dayKey(Analytics.startOfWeek(now))
        val f = shop.file("kids-pocket.txt")
        if (runCatching { f.readText().trim() }.getOrNull() == week) return
        f.writeText(week)
        shop.kids.fillWallet((shop.kids.wallet + amount).coerceAtMost(pl.mostudio.kasa.data.KidsStore.MAX_WALLET))
        shop.audit.add("Kasa", "Kieszonkowe w trybie dla dzieci: +${formatPrice(amount)}", "kasa")
    }

    // ---------- Kasa pracownika: kierownik, ceny, rabaty, odkładanie, KP/KW, zmiana, kopia ----------
    var managerRequest by mutableStateOf<ManagerRequest?>(null)
        private set

    /** Wykonuje [action] od razu (kierownik albo gdy PIN nie jest wymagany) albo prosi o PIN kierownika. */
    private fun withManager(title: String, action: (Employee) -> Unit) {
        val me = cashier ?: return
        if (me.role == pl.mostudio.kasa.data.Role.Manager || !settings.on(Opt.ManagerForDiscounts)) {
            action(me)
        } else {
            managerRequest = ManagerRequest(title, action)
        }
    }

    /** PIN kierownika w okienku. Zwraca false przy złym PIN-ie (albo gdy to nie kierownik). */
    fun managerPin(pin: String): Boolean {
        val req = managerRequest ?: return false
        val e = shop.employees.byPin(pin)?.takeIf { it.role == pl.mostudio.kasa.data.Role.Manager } ?: return false
        managerRequest = null
        req.action(e)
        return true
    }

    fun cancelManager() { managerRequest = null }

    private fun targetLine(): Line? = lines.firstOrNull { it.id == selectedLineId } ?: lines.lastOrNull()

    /** Zmiana ceny pozycji (zaznaczonej albo ostatniej). */
    fun cashierChangePrice(price: Grosze, reason: String) {
        val line = targetLine() ?: return error("Najpierw dodaj albo zaznacz pozycję")
        if (price <= 0 || price > 10_000_00) return error("Nieprawidłowa cena")
        if (line.isSpecial || isGiftCardLine(line)) return error("Tej pozycji nie można przecenić")
        withManager("Zmiana ceny: ${line.product.name}") { who ->
            val i = lines.indexOfFirst { it.id == line.id }
            if (i < 0) return@withManager
            val before = line.overriddenFrom ?: line.product.price
            lines[i] = line.copy(product = line.product.copy(price = price, loyaltyPrice = null, promo = null), overriddenFrom = before)
            approvals += "Zmiana ceny ${line.product.name}: ${formatPrice(before)} → ${formatPrice(price)} (${who.name})"
            shop.audit.add(who.name, "Zmiana ceny na paragonie: ${line.product.name} ${formatPrice(before)} → ${formatPrice(price)}" +
                (if (reason.isNotBlank()) " ($reason)" else ""), "kasa")
            cashierDialog = null
            info("Nowa cena: ${line.product.name} ${formatPrice(price)}")
        }
    }

    /** Rabat na pozycję: procent albo kwota. */
    fun cashierLineDiscount(percent: Int, amount: Grosze, reason: String) {
        val line = targetLine() ?: return error("Najpierw dodaj albo zaznacz pozycję")
        val max = settings.num(Opt.MaxDiscount)
        if (percent !in 0..max || (percent == 0 && amount <= 0)) return error("Rabat: od 1 do $max% albo kwota")
        if (line.isSpecial || isGiftCardLine(line)) return error("Na tę pozycję nie ma rabatu")
        withManager("Rabat na pozycję: ${line.product.name}") { who ->
            val i = lines.indexOfFirst { it.id == line.id }
            if (i < 0) return@withManager
            lines[i] = line.copy(manualPercent = percent, manualAmount = if (percent > 0) 0 else amount, manualReason = reason.trim().take(40))
            val what = if (percent > 0) "$percent%" else formatPrice(amount)
            approvals += "Rabat $what na ${line.product.name} (${who.name})"
            shop.audit.add(who.name, "Rabat ręczny $what: ${line.product.name}" + (if (reason.isNotBlank()) " ($reason)" else ""), "kasa")
            cashierDialog = null
        }
    }

    /** Rabat na cały paragon (jak kupon bez kodu). */
    fun cashierReceiptDiscount(percent: Int, amount: Grosze, reason: String) {
        val max = settings.num(Opt.MaxDiscount)
        if (lines.isEmpty()) return error("Paragon jest pusty")
        if (percent !in 0..max || (percent == 0 && amount <= 0)) return error("Rabat: od 1 do $max% albo kwota")
        withManager("Rabat na paragon") { who ->
            coupons.removeAll { it.code.startsWith("RABAT") }
            val what = if (percent > 0) "−$percent%" else "−${formatPrice(amount)}"
            coupons.add(Coupon("RABAT${coupons.size + 1}", "Rabat na paragon $what" + (if (reason.isNotBlank()) " (${reason.trim().take(30)})" else ""),
                percent = percent, amount = if (percent > 0) 0 else amount))
            approvals += "Rabat na paragon $what (${who.name})"
            shop.audit.add(who.name, "Rabat na paragon $what" + (if (reason.isNotBlank()) " ($reason)" else ""), "kasa")
            cashierDialog = null
        }
    }

    /** „Odłóż paragon” — klient czegoś zapomniał, obsługujemy następnego. */
    fun cashierPark(note: String) {
        val me = cashier ?: return
        if (lines.any { it.isSpecial || isGiftCardLine(it) }) return error("Paragonu z nagrodą, krótką datą albo kartą podarunkową nie można odłożyć")
        val data = lines.map { ParkedLine(it.product.code, it.quantity, it.grams, it.overriddenFrom?.let { _ -> it.product.price },
            it.manualPercent, it.manualAmount, it.manualReason) }
        shop.parked.park(me.name, data, loyaltyPhone.ifBlank { null }, totals.toPay, note.trim().take(40), System.currentTimeMillis()).fold(
            onSuccess = { r ->
                shop.audit.add(me.name, "Odłożono paragon nr ${r.id} (${formatPrice(r.total)})", "kasa")
                cashierDialog = null
                resetAll()
                info("Paragon odłożony (nr ${r.id}) — przywołasz go w menu „Odłożone”")
            },
            onFailure = { error(it.message ?: "Nie udało się odłożyć") },
        )
    }

    fun cashierRecall(id: Int) {
        val me = cashier ?: return
        if (lines.isNotEmpty()) return error("Najpierw zakończ albo odłóż bieżący paragon")
        val r = shop.parked.take(id) ?: return error("Nie ma takiego odłożonego paragonu")
        r.lines.forEach { pl ->
            val p = shop.products.find(pl.code) ?: return@forEach
            val product = pl.price?.let { p.copy(price = it, loyaltyPrice = null, promo = null) } ?: p
            lines.add(Line(nextLineId++, product, if (p.isWeighed) 1 else pl.quantity.coerceAtLeast(1), grams = pl.grams,
                overriddenFrom = pl.price?.let { p.price }, manualPercent = pl.manualPercent, manualAmount = pl.manualAmount,
                manualReason = pl.manualReason))
        }
        r.loyaltyPhone?.let { activateLoyalty(it) }
        lastLineId = lines.lastOrNull()?.id
        cashierDialog = null
        shop.audit.add(me.name, "Przywołano odłożony paragon nr ${r.id}", "kasa")
        info("Przywołano paragon nr ${r.id}")
    }

    /** KP / KW: wpłata albo wypłata gotówki z kasety. */
    fun cashierCashMove(payIn: Boolean, amount: Grosze, reason: String) {
        val me = cashier ?: return
        if (amount <= 0) return error("Podaj kwotę")
        if (reason.isBlank()) return error("Podaj powód (np. „wpłata drobnych”, „odbiór do sejfu”)")
        if (payIn) {
            shop.cash.payIn(amount)
        } else if (shop.cash.payOut(amount) == null) {
            return error("W kasecie nie da się wypłacić dokładnie ${formatPrice(amount)}")
        }
        shop.cashMoves.add(payIn, amount, reason.trim().take(60), me.name, System.currentTimeMillis())
        shop.audit.add(me.name, (if (payIn) "Wpłata do kasety (KP) " else "Wypłata z kasety (KW) ") + "${formatPrice(amount)}: $reason", "kasa")
        cashierDialog = null
        info((if (payIn) "Wpłacono " else "Wypłacono ") + formatPrice(amount))
    }

    /** Raport bieżącej zmiany kasjera (do zamknięcia zmiany). */
    fun shiftReport(): ShiftReport.Data? {
        val me = cashier ?: return null
        val shift = shop.shifts.current(me.name) ?: return null
        return ShiftReport.build(shift, shop.sales.allSales, shop.cashMoves.all, shop.voids.all, System.currentTimeMillis())
    }

    /** Zamknięcie zmiany: przeliczona kaseta, różnica, raport PDF, kasa się zamyka. */
    fun cashierCloseShift(pieces: Map<Denomination, Int>): File? {
        val me = cashier ?: return null
        if (lines.isNotEmpty()) {
            error("Najpierw zakończ albo odłóż paragon")
            return null
        }
        val report = shiftReport() ?: return null
        val closed = shop.shifts.close(report.shift.id, report.expectedCash, pieces, System.currentTimeMillis()) ?: return null
        shop.cash.replaceWithCounted(pieces)
        shop.audit.add(me.name, "Zamknięcie zmiany: w kasecie ${formatPrice(closed.counted)}, powinno być ${formatPrice(closed.expected)}" +
            ", różnica ${formatPrice(closed.difference)}", "kasa")
        val file = File(shop.receiptFile(0).parentFile, "zmiana-${closed.id}.pdf")
        val rows = CashierMath.shiftRows(report.copy(shift = closed), settings)
        viewModelScope.launch(Dispatchers.IO) { runCatching { ReceiptPdf.write(rows, file) } }
        cashierDialog = null
        cashier = null
        resetAll()
        return file
    }

    /** Kopia ostatniego paragonu (niefiskalna, z napisem „KOPIA”). */
    fun cashierCopyLast(): File? {
        val sale = lastSale ?: shop.sales.allSales.lastOrNull() ?: return null
        val file = File(shop.receiptFile(0).parentFile, "kopia-${sale.number}.pdf")
        val rows = listOf(ReceiptRow("*** KOPIA PARAGONU ***", center = true, bold = true)) + ReceiptContent.forSale(sale)
        runCatching { ReceiptPdf.write(rows, file) }
        shop.audit.add(cashier?.name ?: "Kasjer", "Wydrukowano kopię paragonu nr ${sale.number}", "kasa")
        return file
    }

    /** Anulowanie całego paragonu (z powodem, PIN kierownika). */
    fun cashierVoidReceipt(reason: String) {
        if (lines.isEmpty()) return error("Paragon jest pusty")
        if (reason.isBlank()) return error("Wybierz powód anulowania")
        withManager("Anulowanie paragonu") { who ->
            val value = totals.toPay
            shop.voids.add(VoidEntry(System.currentTimeMillis(), cashier?.name.orEmpty(), true, "Cały paragon (${lines.size} poz.)", value, reason, who.name))
            shop.audit.add(who.name, "Anulowano paragon (${formatPrice(value)}): $reason", "kasa")
            checkVoids()
            cashierDialog = null
            resetAll()
            info("Paragon anulowany")
        }
    }

    private fun checkVoids() {
        val limit = settings.num(Opt.VoidsAlert)
        val now = System.currentTimeMillis()
        if (limit > 0 && shop.voids.lastHour(now) == limit) {
            outbox.alert("${settings.kioskName}: w ostatniej godzinie było już $limit storn i anulowań — warto sprawdzić kasę")
        }
    }

    /** Klawiatura komputerowa w kasie pracownika: cyfry, Enter, Backspace, Esc i klawisze F. Zwraca true, gdy klawisz obsłużono. */
    fun cashierHardwareKey(keyCode: Int, char: Char?): Boolean {
        if (!cashierMode || cashier == null || screen != Screen.Shopping) return false
        // Okienka z polami tekstowymi dostają klawisze same
        if (cashierDialog != null || managerRequest != null) {
            if (keyCode == android.view.KeyEvent.KEYCODE_ESCAPE) { cashierDialog = null; managerRequest = null; return true }
            return false
        }
        when (keyCode) {
            android.view.KeyEvent.KEYCODE_ENTER, android.view.KeyEvent.KEYCODE_NUMPAD_ENTER -> {
                if (cashierInput.isNotBlank()) cashierPlu()
                return true
            }
            android.view.KeyEvent.KEYCODE_DEL -> { cashierBackspace(); return true }
            android.view.KeyEvent.KEYCODE_ESCAPE -> { cashierClear(); return true }
            android.view.KeyEvent.KEYCODE_FORWARD_DEL -> { cashierStorno(); return true }
            android.view.KeyEvent.KEYCODE_F1 -> { cashierQuantity(); return true }
            android.view.KeyEvent.KEYCODE_F2 -> { cashierPlu(); return true }
            android.view.KeyEvent.KEYCODE_F3 -> { cashierWeigh(); return true }
            android.view.KeyEvent.KEYCODE_F4 -> { cashierStorno(); return true }
            android.view.KeyEvent.KEYCODE_F5 -> { cashierPayCard(); return true }
            android.view.KeyEvent.KEYCODE_F6 -> { cashierPayCash(); return true }
            android.view.KeyEvent.KEYCODE_F7 -> { cashierOpen(CashierDialog.Search); return true }
            android.view.KeyEvent.KEYCODE_F8 -> { openLoyalty(); return true }
            android.view.KeyEvent.KEYCODE_F9 -> { cashierOpen(CashierDialog.LineDiscount); return true }
            android.view.KeyEvent.KEYCODE_F10 -> { cashierOpen(CashierDialog.Menu); return true }
            android.view.KeyEvent.KEYCODE_F12 -> { cashierOpen(CashierDialog.Keys); return true }
        }
        if (char != null && (char.isDigit() || char == ',' || char == '.')) {
            cashierType(if (char == '.') ',' else char)
            return true
        }
        return false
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
        shop.shifts.open(e.name, shop.cash.total, System.currentTimeMillis())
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
        receiptVoids++
        shop.voids.add(VoidEntry(System.currentTimeMillis(), cashier?.name.orEmpty(), false, line.product.name, priceContext.total(line), "storno", ""))
        shop.audit.add(cashier?.name ?: "Kasjer", "Storno: ${line.product.name} (${formatAmount(line.amount, line.isWeighed)})", "kasa")
        info("Storno: ${line.product.name}")
        checkVoids()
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

    fun cashierCloseDialog() {
        cashierDialog = null
        returnPrefill = null
    }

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
        runCatching { shop.crashLog.install() }
        restoreBasket()
        updateHours(System.currentTimeMillis())
        // Koszyk zapisuje się po każdej zmianie (wraca po ponownym uruchomieniu kasy)
        viewModelScope.launch {
            snapshotFlow { basketData() }.collect { d -> BasketSnapshot.save(shop.basketFile, d) }
        }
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
        const val FREE_BAG = "torba gratis"

        /** Nominały kart podarunkowych sprzedawanych na kasie. */
        val GIFT_AMOUNTS = listOf(2000, 5000, 10000, 20000)

        fun giftCardProduct(amount: Grosze) = Product(
            code = "KP${amount / 100}", name = "Karta podarunkowa ${formatPrice(amount)}", price = amount, emoji = "giftCard",
            vat = Vat.Z, hasBarcode = false, stock = 0.0, category = GIFT_CATEGORY, supplier = "",
        )

        const val GIFT_CATEGORY = "Karty podarunkowe"

        fun isGiftCardProduct(p: Product) = p.category == GIFT_CATEGORY && p.code.startsWith("KP")
        fun isGiftCardLine(l: Line) = isGiftCardProduct(l.product)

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
            // Ikony, wyświetlacz klienta, płatność QR i czcionki (IBM Plex, OFL)
            val web = listOf("icons.js" to ContentType.Application.JavaScript, "ekran.html" to ContentType.Text.Html,
                "pay.html" to ContentType.Text.Html).mapNotNull { (name, type) ->
                runCatching { "web/$name" to PanelAsset(type, app.assets.open("web/$name").use { it.readBytes() }) }.getOrNull()
            }
            val fonts = (runCatching { app.assets.list("fonts")?.toList() }.getOrNull() ?: emptyList()).filter { it.endsWith(".woff2") }.mapNotNull { name ->
                runCatching { "fonts/$name" to PanelAsset(ContentType("font", "woff2"), app.assets.open("fonts/$name").use { it.readBytes() }) }.getOrNull()
            }
            return (panel + mobile + web + fonts).toMap()
        }
    }
}
