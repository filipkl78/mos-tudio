package pl.mostudio.kasa.data

import org.json.JSONArray
import org.json.JSONObject

/** Rodzaj ustawienia: włącz/wyłącz, liczba, kwota w złotych, tekst. */
enum class OptKind { Bool, Int, Zl, Text, Days }

/**
 * Ustawienia nowych funkcji. Kasa opisuje je panelowi (nazwa, grupa, zakres), a panel sam rysuje formularz.
 * W pliku ustawień leżą w obiekcie „opts” — brakujące klucze biorą wartość domyślną.
 */
enum class Opt(
    val key: String,
    val group: String,
    val label: String,
    val kind: OptKind,
    val def: Any,
    val min: Int = 0,
    val max: Int = 0,
    val hint: String = "",
) {
    // ---- Zakupy przy kasie samoobsługowej
    PriceCheck("priceCheck", "Zakupy", "Przycisk „Sprawdź cenę”", OptKind.Bool, true),
    UnitPrices("unitPrices", "Zakupy", "Cena za kg / l / szt. przy produktach", OptKind.Bool, true),
    AllergenWarnings("allergenWarnings", "Zakupy", "Ostrzeżenia o alergenach („Moje alergeny”)", OptKind.Bool, true),
    Budget("budget", "Zakupy", "Budżet zakupów (klient ustawia limit)", OptKind.Bool, true),
    UndoSeconds("undoSeconds", "Zakupy", "„Cofnij” ostatni produkt bez obsługi przez (s)", OptKind.Int, 15, 0, 60, "0 = wyłączone"),
    QuickTiles("quickTiles", "Zakupy", "Kafelki „Popularne” (najczęściej kupowane bez kodu)", OptKind.Bool, true),
    DoubleScan("doubleScan", "Zakupy", "Pytaj, gdy ten sam kod zeskanowano dwa razy w sekundę", OptKind.Bool, true),
    ReceiptChoice("receiptChoice", "Zakupy", "Pytaj: paragon drukowany, e-paragon albo bez paragonu", OptKind.Bool, true),
    RestoreBasket("restoreBasket", "Zakupy", "Przywróć koszyk po ponownym uruchomieniu kasy", OptKind.Bool, true),
    ShoppingLists("shoppingLists", "Zakupy", "Listy zakupów z telefonu (odhaczane na kasie)", OptKind.Bool, true),
    Hints("hints", "Zakupy", "Podpowiedzi: zestaw, „weź jeszcze 1”, „brakuje do progu”", OptKind.Bool, true),
    CardReminder("cardReminder", "Zakupy", "Przypomnij o karcie klienta przy płatności", OptKind.Bool, true),
    FreeBagFrom("freeBagFrom", "Zakupy", "Torba gratis przy zakupach od (zł)", OptKind.Zl, 0, 0, 1000, "0 = wyłączone"),
    Recipes("recipes", "Zakupy", "Pomysł na danie z koszyka (np. naleśniki 🥞)", OptKind.Bool, true),
    OwnBagPoints("ownBagPoints", "Lojalność", "Punkty za własną torbę (przycisk „Mam swoją torbę”)", OptKind.Int, 5, 0, 100, "0 = bez przycisku"),
    SeasonalGreeting("seasonalGreeting", "Ekran", "Świąteczne powitania (🎄 Boże Narodzenie, 🎃 Halloween…)", OptKind.Bool, true),
    ClosingWarning("closingWarning", "Ekran", "Ostrzeżenie „zamykamy za … min” (minuty przed zamknięciem)", OptKind.Int, 15, 0, 120, "0 = bez ostrzeżenia"),
    EurRate("eurRate", "Płatności", "Kurs euro do przelicznika dla turystów (np. 4,30)", OptKind.Text, "", max = 6, hint = "puste = bez przelicznika"),
    MilestoneEvery("milestoneEvery", "Lojalność", "Nagroda dla co N-tego klienta (np. co 100. paragon) 🎉", OptKind.Int, 0, 0, 100000, "0 = wyłączone"),
    MilestonePercent("milestonePercent", "Lojalność", "Rabat na następne zakupy dla wyróżnionego klienta (%)", OptKind.Int, 20, 1, 90),
    CleaningSeconds("cleaningSeconds", "Ekran", "Tryb czyszczenia ekranu — jak długo dotyk jest wyłączony (s)", OptKind.Int, 30, 10, 300),
    ProductOfWeek("productOfWeek", "Ekran", "Produkt tygodnia na ekranie startowym (kod)", OptKind.Text, "", max = 20, hint = "puste = bez"),
    QuietHours("quietHours", "Ekran", "Cisza nocna — bez komunikatów głosowych (np. 22-6)", OptKind.Text, "", max = 11, hint = "puste = zawsze głos"),

    // ---- Ekran
    ScreensaverMinutes("screensaverMinutes", "Ekran", "Wygaszacz z promocjami po (min)", OptKind.Int, 3, 0, 60, "0 = wyłączony"),
    Ticker("ticker", "Ekran", "Pasek ogłoszeń na ekranie startowym", OptKind.Text, "", max = 300, hint = "każda linia to osobne ogłoszenie"),
    OpeningHours("openingHours", "Ekran", "Godziny otwarcia", OptKind.Text, "", max = 120,
        hint = "np. „pn-pt 7-21, sb 8-20, nd -” (puste = zawsze otwarte)"),
    DimWhenClosed("dimWhenClosed", "Ekran", "Przygaś ekran, gdy sklep jest zamknięty", OptKind.Bool, true),
    PinScreen("pinScreen", "Ekran", "Przypnij aplikację (klient nie wyjdzie z kasy)", OptKind.Bool, false),

    // ---- Płatności
    SplitPayment("splitPayment", "Płatności", "Płatność dzielona (część kartą, część gotówką…)", OptKind.Bool, true),
    ContactlessLimit("contactlessLimit", "Płatności", "Limit płatności zbliżeniowej bez PIN-u (zł)", OptKind.Zl, 100, 0, 1000, "0 = PIN zawsze"),
    QrPayment("qrPayment", "Płatności", "Płatność kodem QR telefonem", OptKind.Bool, true),
    GiftCardSales("giftCardSales", "Płatności", "Sprzedaż kart podarunkowych na kasie", OptKind.Bool, true),
    ChangeVoucher("changeVoucher", "Płatności", "Reszta na bon, gdy w kasecie brakuje monet", OptKind.Bool, true),
    ReceiptBarcode("receiptBarcode", "Płatności", "Kod kreskowy na paragonie (szybki zwrot)", OptKind.Bool, true),

    // ---- Kasa pracownika
    TrainingMode("trainingMode", "Kasa pracownika", "Tryb szkoleniowy (sprzedaż się nie liczy)", OptKind.Bool, false),
    ManagerForDiscounts("managerForDiscounts", "Kasa pracownika", "Zmiana ceny i rabaty wymagają PIN-u kierownika", OptKind.Bool, true),
    MaxDiscount("maxDiscount", "Kasa pracownika", "Największy rabat ręczny (%)", OptKind.Int, 50, 1, 100),

    // ---- Lojalność
    Tiers("tiers", "Lojalność", "Poziomy karty: Brąz, Srebro, Złoto (więcej punktów)", OptKind.Bool, true),
    StampsEvery("stampsEvery", "Lojalność", "Karta z pieczątkami: co który produkt gratis", OptKind.Int, 10, 0, 30, "0 = wyłączona"),
    StampsCategory("stampsCategory", "Lojalność", "Pieczątki za produkty z kategorii", OptKind.Text, "Kawa i herbata", max = 40),
    BirthdayPercent("birthdayPercent", "Lojalność", "Rabat urodzinowy (%)", OptKind.Int, 10, 0, 50, "0 = wyłączony"),
    DoublePointsDays("doublePointsDays", "Lojalność", "Podwójne punkty w dni", OptKind.Days, ""),
    LotteryMin("lotteryMin", "Lojalność", "Loteria paragonowa: los od kwoty (zł)", OptKind.Zl, 30, 0, 1000, "0 = wyłączona"),
    ScratchMin("scratchMin", "Lojalność", "Zdrapka po zakupach od kwoty (zł)", OptKind.Zl, 50, 0, 1000, "0 = wyłączona"),

    // ---- Powiadomienia
    BigPurchase("bigPurchase", "Powiadomienia", "Powiadom o zakupach powyżej (zł)", OptKind.Zl, 300, 0, 100000, "0 = wyłączone"),
    VoidsAlert("voidsAlert", "Powiadomienia", "Powiadom, gdy w godzinę jest tyle anulowań i storn", OptKind.Int, 3, 0, 50, "0 = wyłączone"),
    ExpiryDays("expiryDays", "Powiadomienia", "Ostrzegaj o datach ważności na (dni) przed końcem", OptKind.Int, 2, 0, 30, "0 = wyłączone"),
    WeeklySummary("weeklySummary", "Powiadomienia", "Podsumowanie tygodnia w niedzielę", OptKind.Bool, true),
    BatteryAlert("batteryAlert", "Powiadomienia", "Powiadom, gdy bateria tabletu jest słaba", OptKind.Bool, true),
    BadRatingAlert("badRatingAlert", "Powiadomienia", "Powiadom o ocenie zakupów 1–2 (niezadowolony klient)", OptKind.Bool, true),
    QueueAlert("queueAlert", "Powiadomienia", "Powiadom, gdy w kolejce czeka tyle osób", OptKind.Int, 5, 0, 50, "0 = wyłączone"),
    DailyGoal("dailyGoal", "Powiadomienia", "Cel dzienny utargu (zł)", OptKind.Zl, 0, 0, 1000000, "0 = bez celu"),

    // ---- Panel i bezpieczeństwo
    PanelTimeout("panelTimeout", "Panel", "Wyloguj z panelu po bezczynności (min)", OptKind.Int, 30, 0, 480, "0 = nigdy"),
    AutoBackup("autoBackup", "Panel", "Automatyczna kopia zapasowa co dzień (7 ostatnich)", OptKind.Bool, true),
    CustomerDisplay("customerDisplay", "Panel", "Wyświetlacz klienta na drugim urządzeniu (/ekran)", OptKind.Bool, true),
    ScreenPreview("screenPreview", "Panel", "Podgląd ekranu kasy w panelu", OptKind.Bool, true),

    // ---- Tryb dla dzieci
    KidsRoundPrices("kidsRoundPrices", "Dzieci", "Ceny w pełnych złotych w trybie dla dzieci", OptKind.Bool, false),
    KidsGames("kidsGames", "Dzieci", "Gry: „Policz resztę”, „Ile razem?”, „Co tańsze?”", OptKind.Bool, true),
    KidsPocketMoney("kidsPocketMoney", "Dzieci", "Kieszonkowe co tydzień (zł)", OptKind.Zl, 0, 0, 100, "0 = wyłączone"),
    KidsPocketDay("kidsPocketDay", "Dzieci", "Dzień kieszonkowego (1 = pn … 7 = nd)", OptKind.Int, 6, 1, 7),
    ;

    /** Sprawdza i zamienia wartość z panelu. Zwraca (wartość, błąd). */
    fun parse(raw: Any?): Pair<Any?, String?> = when (kind) {
        OptKind.Bool -> when (raw) {
            is Boolean -> raw to null
            "true", "1" -> true to null
            "false", "0", "" -> false to null
            else -> null to "$label: wybierz tak albo nie"
        }
        OptKind.Int, OptKind.Zl -> {
            val n = when (raw) {
                is Number -> raw.toDouble()
                is String -> raw.trim().replace(',', '.').toDoubleOrNull()
                else -> null
            }
            when {
                n == null || n != Math.floor(n) -> null to "$label: wpisz liczbę całkowitą"
                n < min || n > max -> null to "$label: od $min do $max"
                else -> n.toInt() to null
            }
        }
        OptKind.Text -> {
            val s = raw?.toString()?.trim() ?: ""
            if (s.length > max) null to "$label: najwyżej $max znaków" else s to null
        }
        OptKind.Days -> {
            val s = raw?.toString()?.trim() ?: ""
            val days = parseWeekdays(s)
            if (days == null) null to "$label: wybierz dni tygodnia" else days.sorted().joinToString(",") to null
        }
    }

    companion object {
        fun byKey(key: String): Opt? = entries.firstOrNull { it.key == key }

        /** „1,3,6” → {1,3,6}; puste → pusty zbiór; błąd → null. 1 = poniedziałek … 7 = niedziela. */
        fun parseWeekdays(s: String): Set<Int>? {
            if (s.isBlank()) return emptySet()
            val parts = s.split(',', ' ').filter { it.isNotBlank() }
            val days = parts.map { it.toIntOrNull() ?: return null }
            return if (days.all { it in 1..7 }) days.toSet() else null
        }

        /** Opis wszystkich opcji dla panelu (do zbudowania formularza). */
        fun describe(s: Settings): JSONArray = JSONArray().apply {
            entries.forEach { o ->
                put(JSONObject().apply {
                    put("key", o.key); put("group", o.group); put("label", o.label); put("kind", o.kind.name)
                    put("min", o.min); put("max", o.max); put("hint", o.hint)
                    put("value", s.opt(o))
                })
            }
        }
    }
}

/** Wartość ustawienia (z domyślną, gdy nie ustawiono). */
fun Settings.opt(o: Opt): Any = opts[o.key] ?: o.def

fun Settings.on(o: Opt): Boolean = (opt(o) as? Boolean) ?: (o.def as Boolean)

fun Settings.num(o: Opt): Int = (opt(o) as? Number)?.toInt() ?: (o.def as Int)

/** Kwota z ustawienia „w złotych” w groszach. */
fun Settings.grosze(o: Opt): Grosze = num(o) * 100

fun Settings.text(o: Opt): String = opt(o) as? String ?: o.def as String

fun Settings.weekdays(o: Opt): Set<Int> = Opt.parseWeekdays(text(o)) ?: emptySet()

fun optsToJson(opts: Map<String, Any>): JSONObject = JSONObject().apply { opts.forEach { (k, v) -> put(k, v) } }

fun optsFromJson(o: JSONObject?): Map<String, Any> {
    if (o == null) return emptyMap()
    return buildMap {
        o.keys().forEach { k ->
            val opt = Opt.byKey(k) ?: return@forEach
            val (v, error) = opt.parse(o.opt(k))
            if (error == null && v != null) put(k, v)
        }
    }
}
