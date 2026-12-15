package pl.mostudio.kasa.data

import java.util.Calendar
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

/** Sprawdza NIP (10 cyfr, suma kontrolna). */
fun isValidNip(nip: String): Boolean {
    val d = nip.filter { it.isDigit() }
    if (d.length != 10) return false
    val weights = intArrayOf(6, 5, 7, 2, 3, 4, 5, 6, 7)
    val sum = (0 until 9).sumOf { (d[it] - '0') * weights[it] }
    val check = sum % 11
    return check != 10 && check == d[9] - '0'
}

fun formatNip(nip: String): String {
    val d = nip.filter { it.isDigit() }
    return if (d.length == 10) "${d.substring(0, 3)}-${d.substring(3, 6)}-${d.substring(6, 8)}-${d.substring(8)}" else nip
}

fun maskPhone(phone: String): String = "••• ••• " + phone.takeLast(3)

enum class Vat(val letter: Char, val percent: Int) {
    A('A', 23), B('B', 8), C('C', 5),
    /** Poza VAT — np. sprzedaż karty podarunkowej (bon wielokrotnego przeznaczenia). */
    Z('Z', 0);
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
    val category: String = "",
    val supplier: String = "",
    /** 0 = brak zdjęcia; inaczej znacznik czasu zdjęcia (do odświeżania podglądu). */
    val imageVersion: Long = 0,
    /** Alergeny (pokazywane w karcie produktu i w ostrzeżeniach „Moje alergeny”). */
    val allergens: Set<Allergen> = emptySet(),
    /** Gdzie leży w sklepie, np. „Alejka 3, regał B”. */
    val location: String = "",
    /** Cena zakupu od dostawcy (brutto) — do marży. */
    val purchasePrice: Grosze? = null,
    /** Wycofany ze sprzedaży: nie ma go na liście, a skan pokazuje komunikat. */
    val withdrawn: Boolean = false,
    /** Zawartość opakowania, np. „500 g” (puste = odczyt z nazwy) — do ceny za kg / l. */
    val content: String = "",
    /** Limit sztuk na jednego klienta (0 = bez limitu), np. przy superofercie. */
    val limit: Int = 0,
    /** Kiedy produkt dodano w panelu (0 = produkt startowy) — znaczek „Nowość” przez 14 dni. */
    val addedAt: Long = 0,
) {
    val isWeighed: Boolean get() = unit == SaleUnit.Kilogram

    fun isNew(now: Long): Boolean = addedAt > 0 && now - addedAt < 14L * 24 * 3600 * 1000

    /** „Ostatnie sztuki” — mało na stanie, ale jeszcze jest. */
    val lastPieces: Boolean get() = !isWeighed && !isBag && stock > 0 && stock <= 3
    val isLowStock: Boolean get() = stock <= minStock

    /** Marża w procentach ceny sprzedaży (null, gdy nie znamy ceny zakupu). */
    val marginPercent: Double? get() = purchasePrice?.takeIf { price > 0 }?.let { (price - it) * 100.0 / price }
}

/** Etykieta „krótka data” — naklejana na produkt, obniża cenę jednej sztuki. */
data class ShortDateLabel(
    val code: String,
    val productCode: String,
    val percent: Int,
    val createdAt: Long,
    val usedInSale: Int? = null,
)

data class Line(
    val id: Long,
    val product: Product,
    val quantity: Int = 1,
    /** Tylko dla produktów na wagę. */
    val grams: Int = 0,
    /** Sztuka z etykietą „krótka data”. */
    val shortDate: ShortDateLabel? = null,
    /** Produkt odebrany za punkty (gratis). */
    val rewardId: String? = null,
    /** Kasa pracownika: cena zmieniona ręcznie (cena przed zmianą). */
    val overriddenFrom: Grosze? = null,
    /** Kasa pracownika: rabat ręczny na pozycję (% albo kwota) i jego powód. */
    val manualPercent: Int = 0,
    val manualAmount: Grosze = 0,
    val manualReason: String = "",
) {
    val isWeighed: Boolean get() = product.isWeighed
    val amount: Double get() = if (isWeighed) grams / 1000.0 else quantity.toDouble()
    val isSpecial: Boolean get() = shortDate != null || rewardId != null

    /** Wartość pozycji przy podanej cenie jednostkowej (za sztukę albo kilogram). */
    fun valueFor(unitPrice: Grosze): Grosze =
        if (isWeighed) (unitPrice * grams / 1000.0).roundToInt() else unitPrice * quantity

    val regularTotal: Grosze get() = valueFor(product.price)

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

/** Karta podarunkowa z saldem — można płacić nią wiele razy, aż do wyczerpania. */
data class GiftCard(
    val number: Int,
    val code: String,
    val initial: Grosze,
    val balance: Grosze,
    val createdAt: Long,
    val createdBy: String,
    val lastUsedAt: Long? = null,
)

/** Nagroda za punkty: rabat kwotowy albo produkt gratis. */
data class Reward(
    val id: String,
    val name: String,
    val emoji: String,
    val points: Int,
    val amount: Grosze = 0,
    val productCode: String? = null,
)

/** Klient z kartą stałego klienta (identyfikowany numerem telefonu). */
data class Customer(
    val phone: String,
    val points: Int,
    val visits: Int,
    val spent: Grosze,
    val joinedAt: Long,
    val lastVisit: Long,
    /** „Moje alergeny” zapisane na karcie. */
    val allergens: Set<Allergen> = emptySet(),
    /** Urodziny „MM-dd” (bez roku) — kupon urodzinowy. */
    val birthday: String? = null,
    /** W którym roku wykorzystano już rabat urodzinowy. */
    val birthdayUsedYear: Int = 0,
    /** Pieczątki na karcie (co N-ty produkt z kategorii gratis). */
    val stamps: Int = 0,
)

enum class PromoKind(val label: String) {
    Percent("Rabat procentowy"),
    MultiBuy("Kup X, zapłać za Y"),
    SecondHalf("Drugi 50% taniej"),
    Bundle("Zestaw taniej"),
    /** Próg: „−10 zł przy zakupach od 100 zł” — liczony od całego koszyka. */
    Threshold("Próg kwotowy"),
}

/** Promocja ze sklepu: na produkty lub kategorię, opcjonalnie w dniach od–do i w godzinach (happy hours). */
data class Promotion(
    val id: String,
    val name: String,
    val kind: PromoKind,
    val productCodes: List<String> = emptyList(),
    val category: String = "",
    val percent: Int = 0,
    val buy: Int = 3,
    val pay: Int = 2,
    /** Dla zestawu: o ile taniej za komplet. Dla progu: o ile taniej cały koszyk. */
    val bundleDiscount: Grosze = 0,
    /** Dla progu: od jakiej kwoty koszyka. */
    val minBasket: Grosze = 0,
    val loyaltyOnly: Boolean = false,
    /** "rrrr-mm-dd" albo null = bez ograniczenia. */
    val validFrom: String? = null,
    val validTo: String? = null,
    /** Happy hours: od godziny (włącznie) do godziny (bez niej), np. 19–21. */
    val hourFrom: Int? = null,
    val hourTo: Int? = null,
    val active: Boolean = true,
) {
    fun appliesTo(p: Product): Boolean = kind != PromoKind.Threshold &&
        ((productCodes.isNotEmpty() && p.code in productCodes) || (category.isNotBlank() && p.category == category))

    /** Czy promocja obowiązuje teraz (bez sprawdzania karty klienta). */
    fun isRunning(now: Long): Boolean {
        if (!active) return false
        val day = Dates.dayKey(now)
        if (validFrom != null && day < validFrom) return false
        if (validTo != null && day > validTo) return false
        if (hourFrom != null && hourTo != null) {
            val h = Calendar.getInstance().apply { timeInMillis = now }.get(Calendar.HOUR_OF_DAY)
            val inside = if (hourFrom <= hourTo) h in hourFrom until hourTo else h >= hourFrom || h < hourTo
            if (!inside) return false
        }
        return true
    }

    fun isActive(now: Long, loyalty: Boolean): Boolean = isRunning(now) && (!loyaltyOnly || loyalty)

    val describe: String
        get() = when (kind) {
            PromoKind.Percent -> "−$percent%"
            PromoKind.MultiBuy -> "$buy za $pay"
            PromoKind.SecondHalf -> "drugi −50%"
            PromoKind.Bundle -> "zestaw −${formatPrice(bundleDiscount)}"
            PromoKind.Threshold -> "−${formatPrice(bundleDiscount)} od ${formatPrice(minBasket)}"
        }

    val whenText: String
        get() = buildList {
            if (validFrom != null || validTo != null) add("${validFrom ?: "…"} – ${validTo ?: "…"}")
            if (hourFrom != null && hourTo != null) add("godz. $hourFrom:00–$hourTo:00")
            if (loyaltyOnly) add("z kartą")
        }.joinToString(", ")
}

enum class PaymentMethod(val label: String, val emoji: String, val selectable: Boolean = true) {
    Card("Karta płatnicza", "💳"),
    Blik("BLIK", "📱"),
    Phone("Telefon / zegarek", "⌚"),
    /** Gotówka na niby: banknoty i monety na ekranie, kasa wydaje resztę. */
    Cash("Gotówka", "💵", selectable = false),
    /** Portfel z kieszonkowym w trybie dla dzieci. */
    Wallet("Portfel", "👛", selectable = false),
    Demo("Bez płatności (demo)", "🧪", selectable = false),
    /** Kod QR na ekranie — klient płaci telefonem w tej samej sieci Wi-Fi (na niby). */
    Qr("Kod QR (telefon)", "📲", selectable = false),
    VoucherOnly("Bon / karta podarunkowa", "🎫", selectable = false),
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
    /** Po ilu sekundach bez dotyku kasa pyta „Czy nadal tu jesteś?” (0 = nigdy). */
    val inactivitySeconds: Int = 60,
    /** Losowa kontrola: średnio co N-ta transakcja (0 = wyłączona). */
    val randomCheckEvery: Int = 10,
    val charityEnabled: Boolean = true,
    val charityName: String = "Schronisko dla zwierząt",
    /** Okienko z zachętą do wsparcia celu na początku zakupów. */
    val charityPopup: Boolean = true,
    val pointsPerZloty: Int = 1,
    val kioskName: String = "Kasa 1",
    // ---- Własny sklep: nazwa, adres na paragonie, logo i kolor
    val storeName: String = DefaultCatalog.STORE_NAME,
    val storeAddress: String = DefaultCatalog.STORE_ADDRESS,
    val storeLogo: String = "🛒",
    val storeColor: String = "teal",
    // ---- Płatności i tryby kasy
    /** Gotówka na niby (banknoty i monety na ekranie). */
    val cashEnabled: Boolean = true,
    /** "self" — kasa samoobsługowa, "cashier" — kasa pracownika (z kasjerem). */
    val kioskMode: String = "self",
    /** Kasa ekspresowa: najwyżej tyle produktów (0 = zwykła kasa). */
    val expressLimit: Int = 0,
    /** Numerki do kolejki na ekranie powitalnym. */
    val queueEnabled: Boolean = false,
    val queuePrefix: String = "A",
    /** Tryb dla dzieci: zadania, portfel i naklejki. */
    val kidsMode: Boolean = false,
    /** Rozpoznawanie owoców i warzyw kamerą w zakładce „Bez kodu”. */
    val produceCamera: Boolean = true,
    /** „Skanuj i kupuj” telefonem klienta. */
    val mobileEnabled: Boolean = true,
    // ---- Powiadomienia na telefon i raport do Arkuszy Google
    /** "" (wyłączone), "telegram" albo "ntfy". */
    val notifyService: String = "",
    val telegramToken: String = "",
    val telegramChatId: String = "",
    val ntfyTopic: String = "",
    val notifyHelp: Boolean = true,
    val notifyLowStock: Boolean = true,
    val notifyDaily: Boolean = true,
    /** Adres aplikacji internetowej Google Apps Script podpiętej do arkusza. */
    val sheetsUrl: String = "",
    /** O której godzinie wysłać raport dnia. */
    val reportHour: Int = 21,
    /** Ustawienia nowych funkcji (patrz [Opt]). */
    val opts: Map<String, Any> = emptyMap(),
)

/** Ustawienia w pliku JSON — brakujące pola biorą wartości domyślne (starsze wersje kasy). */
fun Settings.toJson(): org.json.JSONObject = org.json.JSONObject().apply {
    put("demoMode", demoMode); put("voiceEnabled", voiceEnabled); put("outOfOrder", outOfOrder)
    put("outOfOrderMessage", outOfOrderMessage); put("depositRate", depositRate)
    put("lockAfterUnknown", lockAfterUnknown); put("inactivitySeconds", inactivitySeconds)
    put("randomCheckEvery", randomCheckEvery); put("charityEnabled", charityEnabled)
    put("charityName", charityName); put("pointsPerZloty", pointsPerZloty); put("kioskName", kioskName)
    put("charityPopup", charityPopup)
    put("storeName", storeName); put("storeAddress", storeAddress); put("storeLogo", storeLogo); put("storeColor", storeColor)
    put("cashEnabled", cashEnabled); put("expressLimit", expressLimit); put("queueEnabled", queueEnabled)
    put("kioskMode", kioskMode)
    put("queuePrefix", queuePrefix); put("kidsMode", kidsMode); put("produceCamera", produceCamera)
    put("mobileEnabled", mobileEnabled); put("notifyService", notifyService); put("telegramToken", telegramToken)
    put("telegramChatId", telegramChatId); put("ntfyTopic", ntfyTopic); put("notifyHelp", notifyHelp)
    put("notifyLowStock", notifyLowStock); put("notifyDaily", notifyDaily); put("sheetsUrl", sheetsUrl)
    put("reportHour", reportHour)
    put("opts", optsToJson(opts))
}

fun settingsFromJson(o: org.json.JSONObject): Settings {
    val d = Settings()
    return Settings(
        demoMode = o.optBoolean("demoMode", d.demoMode),
        voiceEnabled = o.optBoolean("voiceEnabled", d.voiceEnabled),
        outOfOrder = o.optBoolean("outOfOrder", d.outOfOrder),
        outOfOrderMessage = o.optString("outOfOrderMessage", d.outOfOrderMessage),
        depositRate = o.optInt("depositRate", d.depositRate),
        lockAfterUnknown = o.optInt("lockAfterUnknown", d.lockAfterUnknown),
        inactivitySeconds = o.optInt("inactivitySeconds", d.inactivitySeconds),
        randomCheckEvery = o.optInt("randomCheckEvery", d.randomCheckEvery),
        charityEnabled = o.optBoolean("charityEnabled", d.charityEnabled),
        charityName = o.optString("charityName", d.charityName),
        charityPopup = o.optBoolean("charityPopup", d.charityPopup),
        pointsPerZloty = o.optInt("pointsPerZloty", d.pointsPerZloty),
        kioskName = o.optString("kioskName", d.kioskName),
        storeName = o.optString("storeName", d.storeName).ifBlank { d.storeName },
        storeAddress = o.optString("storeAddress", d.storeAddress),
        storeLogo = o.optString("storeLogo", d.storeLogo).ifBlank { d.storeLogo },
        storeColor = o.optString("storeColor", d.storeColor),
        cashEnabled = o.optBoolean("cashEnabled", d.cashEnabled),
        kioskMode = o.optString("kioskMode", d.kioskMode).takeIf { it == "self" || it == "cashier" } ?: d.kioskMode,
        expressLimit = o.optInt("expressLimit", d.expressLimit),
        queueEnabled = o.optBoolean("queueEnabled", d.queueEnabled),
        queuePrefix = o.optString("queuePrefix", d.queuePrefix).ifBlank { d.queuePrefix },
        kidsMode = o.optBoolean("kidsMode", d.kidsMode),
        produceCamera = o.optBoolean("produceCamera", d.produceCamera),
        mobileEnabled = o.optBoolean("mobileEnabled", d.mobileEnabled),
        notifyService = o.optString("notifyService", d.notifyService),
        telegramToken = o.optString("telegramToken", d.telegramToken),
        telegramChatId = o.optString("telegramChatId", d.telegramChatId),
        ntfyTopic = o.optString("ntfyTopic", d.ntfyTopic),
        notifyHelp = o.optBoolean("notifyHelp", d.notifyHelp),
        notifyLowStock = o.optBoolean("notifyLowStock", d.notifyLowStock),
        notifyDaily = o.optBoolean("notifyDaily", d.notifyDaily),
        sheetsUrl = o.optString("sheetsUrl", d.sheetsUrl),
        reportHour = o.optInt("reportHour", d.reportHour),
        opts = optsFromJson(o.optJSONObject("opts")),
    )
}

enum class OrderStatus(val label: String) { Draft("Szkic"), Ordered("Zamówione"), Received("Przyjęte") }

data class OrderLine(val code: String, val name: String, val quantity: Double, val weighed: Boolean)

data class PurchaseOrder(
    val id: Int,
    val supplier: String,
    val createdAt: Long,
    val createdBy: String,
    val status: OrderStatus,
    val lines: List<OrderLine>,
    val note: String = "",
    val orderedAt: Long? = null,
    val receivedAt: Long? = null,
)

data class InventoryLine(val code: String, val name: String, val before: Double, val counted: Double, val weighed: Boolean)

data class InventoryRecord(val id: Int, val time: Long, val employee: String, val lines: List<InventoryLine>)

data class InvoiceRecord(
    val id: Int,
    val number: String,
    val saleNumber: Int,
    val time: Long,
    val nip: String,
    val company: String,
    val address: String,
    val employee: String,
)

data class Rating(val saleNumber: Int, val stars: Int, val time: Long)
