package pl.mostudio.kasa.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder

data class HttpResult(val code: Int, val body: String) {
    val ok: Boolean get() = code in 200..299
}

object Http {
    /** Zwykłe zapytanie HTTP(S). Przekierowania (np. z Google Apps Script) są wykonywane automatycznie. */
    fun request(method: String, url: String, body: String? = null, timeoutMs: Int = 10_000): HttpResult {
        val c = URL(url).openConnection() as HttpURLConnection
        try {
            c.requestMethod = method
            c.connectTimeout = timeoutMs
            c.readTimeout = timeoutMs
            c.instanceFollowRedirects = true
            c.setRequestProperty("User-Agent", "KasaSamoobslugowa/1.0")
            if (body != null) {
                c.doOutput = true
                c.setRequestProperty("Content-Type", "application/json; charset=utf-8")
                c.outputStream.use { it.write(body.toByteArray(Charsets.UTF_8)) }
            }
            val code = c.responseCode
            val stream = if (code < 400) c.inputStream else c.errorStream
            return HttpResult(code, stream?.bufferedReader(Charsets.UTF_8)?.use { it.readText() }.orEmpty())
        } finally {
            c.disconnect()
        }
    }
}

/** Wiadomości przez bota Telegrama. Token daje @BotFather, numer czatu — [findChat] po napisaniu do bota. */
class Telegram(private val apiBase: String = "https://api.telegram.org") {
    /** Wiadomość; [buttons] to przyciski pod nią: (napis, polecenie). */
    fun send(token: String, chatId: String, text: String, buttons: List<Pair<String, String>> = emptyList()): HttpResult =
        Http.request("POST", "$apiBase/bot$token/sendMessage",
            JSONObject().put("chat_id", chatId).put("text", text).put("disable_web_page_preview", true).apply {
                if (buttons.isNotEmpty()) {
                    put("reply_markup", JSONObject().put("inline_keyboard", JSONArray().put(JSONArray().apply {
                        buttons.forEach { (label, data) -> put(JSONObject().put("text", label).put("callback_data", data)) }
                    })))
                }
            }.toString())

    /** Nowe wiadomości i kliknięcia przycisków (długie oczekiwanie do [timeoutSec] sekund). */
    fun getUpdates(token: String, offset: Long, timeoutSec: Int): HttpResult {
        val allowed = URLEncoder.encode("[\"message\",\"callback_query\"]", "UTF-8")
        return Http.request("GET", "$apiBase/bot$token/getUpdates?offset=$offset&timeout=$timeoutSec&allowed_updates=$allowed",
            timeoutMs = (timeoutSec + 10) * 1000)
    }

    /** Potwierdzenie kliknięcia przycisku (Telegram przestaje kręcić kółkiem). */
    fun answerCallback(token: String, callbackId: String, text: String): HttpResult =
        Http.request("POST", "$apiBase/bot$token/answerCallbackQuery",
            JSONObject().put("callback_query_id", callbackId).put("text", text).toString())

    /** Czat, który ostatnio napisał do bota: (numer czatu, nazwa). */
    fun findChat(token: String): Result<Pair<String, String>> = runCatching {
        val r = Http.request("GET", "$apiBase/bot$token/getUpdates")
        if (r.code == 401 || r.code == 404) error("Telegram nie zna tego tokenu — skopiuj go jeszcze raz od @BotFather")
        if (!r.ok) error("Telegram odpowiedział błędem ${r.code}")
        val updates = JSONObject(r.body).optJSONArray("result") ?: JSONArray()
        (updates.length() - 1 downTo 0).asSequence()
            .mapNotNull { i ->
                val u = updates.getJSONObject(i)
                (u.optJSONObject("message") ?: u.optJSONObject("channel_post") ?: u.optJSONObject("my_chat_member"))?.optJSONObject("chat")
            }
            .map { chat ->
                val name = listOf(chat.optString("title"), chat.optString("first_name"), chat.optString("username")).firstOrNull { it.isNotBlank() }.orEmpty()
                chat.get("id").toString() to name
            }
            .firstOrNull() ?: error("Bot nie dostał jeszcze żadnej wiadomości — napisz do niego coś na Telegramie i spróbuj ponownie")
    }
}

/** Co kierownik może zrobić z Telegrama (wykonywane na danych kasy, w głównym wątku). */
interface ShopActions {
    /** Tworzy i wysyła zamówienia do dostawców z braków. Zwraca opis dla kierownika. */
    fun orderLowStock(): String

    /** Lista braków i informacja, czy jest co zamówić. */
    fun lowStock(): Pair<String, Boolean>

    /** Podsumowanie dzisiejszej sprzedaży. */
    fun today(): String

    /** /cena kod albo nazwa — cena, cena z kartą, stan. */
    fun price(query: String): String = "Ta kasa nie obsługuje tego polecenia"

    /** /zmien kod cena — nowa cena produktu. */
    fun setPrice(args: String): String = "Ta kasa nie obsługuje tego polecenia"

    /** /stan — co się teraz dzieje na kasie. */
    fun status(): String = "Ta kasa nie obsługuje tego polecenia"

    /** /blokuj (true) i /odblokuj (false). */
    fun lock(on: Boolean): String = "Ta kasa nie obsługuje tego polecenia"

    /** /kasa — gotówka w kasecie. */
    fun cash(): String = "Ta kasa nie obsługuje tego polecenia"

    /** /tydzien — podsumowanie tygodnia. */
    fun week(): String = "Ta kasa nie obsługuje tego polecenia"

    /** /grafik — kto dziś i jutro pracuje. */
    fun schedule(): String = "Ta kasa nie obsługuje tego polecenia"

    /** /dostawcy — telefony dostawców. */
    fun suppliers(): String = "Ta kasa nie obsługuje tego polecenia"

    /** /zadania — zadania do zrobienia. */
    fun tasks(): String = "Ta kasa nie obsługuje tego polecenia"

    /** /notatka tekst — wpis do zeszytu zmiany. */
    fun note(text: String): String = "Ta kasa nie obsługuje tego polecenia"

    /** /promocje — promocje, które teraz działają. */
    fun promotions(): String = "Ta kasa nie obsługuje tego polecenia"

    /** /miesiac — utarg od początku miesiąca. */
    fun month(): String = "Ta kasa nie obsługuje tego polecenia"

    /** /klienci — karty klienta: dziś, nowe, razem. */
    fun customers(): String = "Ta kasa nie obsługuje tego polecenia"

    /** /top — najlepiej sprzedające się produkty dziś. */
    fun top(): String = "Ta kasa nie obsługuje tego polecenia"

    /** /terminy — produkty z kończącą się datą. */
    fun expiring(): String = "Ta kasa nie obsługuje tego polecenia"
}

/** Powiadomienia przez ntfy (darmowa aplikacja ntfy na telefon, bez zakładania konta). */
class Ntfy(private val server: String = "https://ntfy.sh") {
    fun send(topic: String, title: String, text: String, tags: List<String>): HttpResult =
        Http.request("POST", server.trimEnd('/'),
            JSONObject().put("topic", topic).put("title", title).put("message", text).put("tags", JSONArray(tags)).toString())
}

private fun zl(g: Grosze): Double = g / 100.0

/** Raport dnia do Arkuszy Google i na telefon. */
data class DailyReport(val day: String, val store: String, val kiosk: String, val summary: Summary) {
    private fun method(vararg labels: String): Grosze = summary.methods.filter { it.method in labels }.sumOf { it.total }

    fun toJson(): JSONObject = JSONObject().apply {
        put("type", "dailyReport")
        put("date", day); put("store", store); put("kiosk", kiosk)
        put("transactions", summary.count); put("revenue", zl(summary.revenue)); put("average", zl(summary.avg))
        put("cash", zl(method(PaymentMethod.Cash.label)))
        put("card", zl(method(PaymentMethod.Card.label, PaymentMethod.Phone.label)))
        put("blik", zl(method(PaymentMethod.Blik.label)))
        put("returns", zl(summary.returnsTotal)); put("deposits", zl(summary.deposits))
        put("discounts", zl(summary.discounts)); put("donations", zl(summary.donations))
        put("topProduct", summary.top.firstOrNull()?.name.orEmpty())
        put("rating", if (summary.ratingCount == 0) JSONObject.NULL else Math.round(summary.ratingAvg * 10) / 10.0)
        put("methods", JSONObject().apply { summary.methods.forEach { put(it.method, zl(it.total)) } })
    }

    fun message(): String = buildString {
        append("📊 $store · $kiosk — ${Dates.date(Dates.parseDay(day) ?: 0)}\n")
        if (summary.count == 0) {
            append("Dziś bez sprzedaży.")
            return@buildString
        }
        append("Transakcje: ${summary.count}\n")
        append("Utarg: ${formatPrice(summary.revenue)} (średnio ${formatPrice(summary.avg)})\n")
        summary.methods.forEach { append("• ${it.method}: ${formatPrice(it.total)}\n") }
        if (summary.returnsCount > 0) append("Zwroty: ${formatPrice(summary.returnsTotal)}\n")
        summary.top.firstOrNull()?.let { append("Najlepiej sprzedaje się: ${it.emoji} ${it.name}\n") }
        if (summary.ratingCount > 0) append("Ocena klientów: %.1f / 5".format(java.util.Locale.ROOT, summary.ratingAvg).replace('.', ','))
    }.trimEnd()
}

/**
 * Wszystko, co kasa wysyła na zewnątrz: powiadomienia na telefon (Telegram albo ntfy)
 * i codzienny raport do Arkuszy Google. Wywoływane z głównego wątku; sieć działa w tle.
 */
class Outbox(
    private val shop: ShopData,
    private val scope: CoroutineScope,
    private val telegram: Telegram = Telegram(),
    private val ntfy: Ntfy = Ntfy(),
    private val io: kotlin.coroutines.CoroutineContext = Dispatchers.IO,
) {
    private val stateFile = shop.file("outbox.json")
    private var sheetsDay = ""
    private var phoneDay = ""
    private var retryAt = 0L
    private val lastSent = HashMap<String, Long>()
    private val lowStockDay = HashMap<String, String>()

    /** Ostatni wynik wysyłki (do panelu): np. „Raport z 14.12 wysłany do arkusza”. */
    var lastResult by mutableStateOf("")
        private set

    init {
        runCatching { JSONObject(stateFile.readText()) }.getOrNull()?.let {
            sheetsDay = it.optString("sheetsDay"); phoneDay = it.optString("phoneDay"); lastResult = it.optString("lastResult")
        }
    }

    private fun saveState() {
        stateFile.writeAtomically(JSONObject().put("sheetsDay", sheetsDay).put("phoneDay", phoneDay).put("lastResult", lastResult).toString())
    }

    private val settings: Settings get() = shop.settings.value

    val phoneReady: Boolean
        get() = when (settings.notifyService) {
            "telegram" -> settings.telegramToken.isNotBlank() && settings.telegramChatId.isNotBlank()
            "ntfy" -> settings.ntfyTopic.isNotBlank()
            else -> false
        }

    private fun sendToPhone(s: Settings, title: String, text: String, tags: List<String>, buttons: List<Pair<String, String>> = emptyList()): HttpResult = when (s.notifyService) {
        "telegram" -> telegram.send(s.telegramToken, s.telegramChatId, "$title\n$text", buttons)
        "ntfy" -> ntfy.send(s.ntfyTopic, title, text, tags)
        else -> HttpResult(0, "Powiadomienia są wyłączone")
    }

    /** Powiadomienie w tle. Ta sama sprawa ([key]) nie częściej niż co [minGapMs]. */
    fun notify(
        key: String, text: String, tags: List<String> = listOf("shopping_cart"), minGapMs: Long = 60_000,
        now: Long = System.currentTimeMillis(), buttons: List<Pair<String, String>> = emptyList(),
    ) {
        if (!phoneReady) return
        val prev = lastSent[key]
        if (prev != null && now - prev < minGapMs) return
        lastSent[key] = now
        val s = settings
        val title = "${s.storeName} · ${s.kioskName}"
        scope.launch(io) { runCatching { sendToPhone(s, title, text, tags, buttons) } }
    }

    fun staffCall(what: String) {
        if (settings.notifyHelp) notify("staff:$what", "🔔 $what", listOf("bell"))
    }

    /** Ważna informacja dla kierownika (duże zakupy, storna, daty ważności, cel dnia, bateria, tydzień). */
    fun alert(text: String) {
        notify("alert:" + text.hashCode(), text, listOf("information_source"), minGapMs = 10 * 60_000L)
    }

    /** Po sprzedaży: produkty, które właśnie spadły do stanu minimalnego (raz dziennie na produkt). */
    fun checkLowStock(codes: Collection<String>, now: Long = System.currentTimeMillis()) {
        if (!settings.notifyLowStock || !phoneReady) return
        val today = Dates.dayKey(now)
        val low = codes.mapNotNull { shop.products.find(it) }
            .filter { it.minStock > 0 && it.stock <= it.minStock && lowStockDay[it.code] != today }
        if (low.isEmpty()) return
        low.forEach { lowStockDay[it.code] = today }
        val text = "⚠️ Kończy się towar:\n" + low.joinToString("\n") {
            "• ${it.name}: zostało ${formatAmount(it.stock, it.unit == SaleUnit.Kilogram)}"
        }
        notify("lowstock:" + low.joinToString(",") { it.code }, text, listOf("warning"), minGapMs = 0, now = now, buttons = ORDER_BUTTON)
    }

    /** Test z panelu: wysyła wiadomość od razu i zwraca wynik. */
    fun testPhone(onDone: (Boolean, String) -> Unit) {
        if (!phoneReady) return onDone(false, "Najpierw ustaw powiadomienia (Telegram: token i czat, ntfy: temat)")
        val s = settings
        scope.launch {
            val r = withContext(io) { runCatching { sendToPhone(s, "${s.storeName} · ${s.kioskName}", "✅ Test powiadomień — działa!", listOf("white_check_mark")) } }
            r.fold(
                onSuccess = { onDone(it.ok, if (it.ok) "Wysłano wiadomość testową" else "Błąd wysyłki (kod ${it.code})") },
                onFailure = { onDone(false, "Brak połączenia z internetem: ${it.message}") },
            )
        }
    }

    fun findTelegramChat(token: String, onDone: (Result<Pair<String, String>>) -> Unit) {
        // Bot i szukanie czatu nie mogą naraz pobierać wiadomości (Telegram odpowiada wtedy błędem 409).
        stopBot()
        scope.launch { onDone(withContext(io) { telegram.findChat(token.trim()) }) }
    }

    // ------------------------------------------------------------ Bot: przyciski i polecenia z Telegrama

    private var botJob: Job? = null
    private var botKey = ""

    /** Włącza odbieranie poleceń, gdy Telegram jest ustawiony (i wyłącza, gdy nie jest). Wołane co minutę i po zmianie ustawień. */
    fun ensureBot(actions: ShopActions) {
        val s = settings
        val key = if (s.notifyService == "telegram" && s.telegramToken.isNotBlank() && s.telegramChatId.isNotBlank()) {
            s.telegramToken + "|" + s.telegramChatId
        } else ""
        if (key == botKey && (key.isEmpty() || botJob?.isActive == true)) return
        botJob?.cancel()
        botKey = key
        if (key.isEmpty()) return
        botJob = scope.launch { pollTelegram(s.telegramToken, s.telegramChatId, actions) }
    }

    fun stopBot() {
        botJob?.cancel()
        botJob = null
        botKey = ""
    }

    private suspend fun pollTelegram(token: String, chatId: String, actions: ShopActions) {
        // Stare wiadomości (sprzed włączenia kasy) pomijamy — zaczynamy od najnowszej.
        var offset = withContext(io) {
            runCatching { telegram.getUpdates(token, -1, 0) }.getOrNull()?.takeIf { it.ok }?.let { r ->
                JSONObject(r.body).optJSONArray("result")?.let { a -> if (a.length() > 0) a.getJSONObject(a.length() - 1).optLong("update_id") + 1 else 0L }
            } ?: 0L
        }
        while (kotlin.coroutines.coroutineContext.isActive) {
            val started = System.currentTimeMillis()
            val res = withContext(io) { runCatching { telegram.getUpdates(token, offset, 25) }.getOrNull() }
            if (res == null || !res.ok) {
                // 409: ktoś inny pobiera wiadomości (np. „Połącz” w panelu); 401: zły token; brak internetu
                delay(if (res?.code == 409) 5_000 else 20_000)
                continue
            }
            val updates = runCatching { JSONObject(res.body).optJSONArray("result") }.getOrNull() ?: JSONArray()
            for (i in 0 until updates.length()) {
                val u = updates.getJSONObject(i)
                offset = maxOf(offset, u.optLong("update_id") + 1)
                handleUpdate(u, token, chatId, actions)
            }
            if (updates.length() == 0 && System.currentTimeMillis() - started < 1000) delay(1000)
        }
    }

    private suspend fun handleUpdate(u: JSONObject, token: String, chatId: String, actions: ShopActions) {
        val callback = u.optJSONObject("callback_query")
        val message = u.optJSONObject("message")
        val chat = (callback?.optJSONObject("message") ?: message)?.optJSONObject("chat")?.opt("id")?.toString() ?: return
        // Polecenia przyjmujemy tylko z czatu właściciela sklepu
        if (chat != chatId) return
        val full = (callback?.optString("data") ?: message?.optString("text").orEmpty()).trim()
        val command = full.lowercase().substringBefore(' ').substringBefore('@')
        val args = full.substringAfter(' ', "").trim()
        var buttons = emptyList<Pair<String, String>>()
        val reply: String? = when (command) {
            "order", "/zamow", "/zamów", "/zamowienie" -> actions.orderLowStock()
            "low", "/braki" -> actions.lowStock().let { (text, canOrder) -> if (canOrder) buttons = ORDER_BUTTON.take(1); text }
            "/raport", "/dzis", "/dziś" -> actions.today()
            "/cena" -> if (args.isBlank()) "Napisz: /cena kod albo nazwa, np. /cena mleko" else actions.price(args)
            "/zmien", "/zmień" -> actions.setPrice(args)
            "/stan" -> actions.status()
            "/blokuj" -> actions.lock(true)
            "/odblokuj" -> actions.lock(false)
            "/kasa" -> actions.cash()
            "/tydzien", "/tydzień" -> actions.week()
            "/grafik" -> actions.schedule()
            "/dostawcy" -> actions.suppliers()
            "/zadania" -> actions.tasks()
            "/notatka" -> if (args.isBlank()) "Napisz: /notatka treść, np. /notatka jutro dostawa nabiału" else actions.note(args)
            "/terminy" -> actions.expiring()
            "/top" -> actions.top()
            "/klienci" -> actions.customers()
            "/promocje" -> actions.promotions()
            "/miesiac", "/miesiąc" -> actions.month()
            "/start", "/pomoc", "/help" -> BOT_HELP
            else -> if (message != null) BOT_HELP else null
        }
        withContext(io) {
            if (callback != null) runCatching { telegram.answerCallback(token, callback.optString("id"), if (reply != null) "✓" else "") }
            if (reply != null) runCatching { telegram.send(token, chatId, reply, buttons) }
        }
    }

    fun report(day: String): DailyReport {
        val from = Dates.parseDay(day) ?: Dates.startOfDay(System.currentTimeMillis())
        val s = settings
        return DailyReport(day, s.storeName, s.kioskName,
            shop.sales.summary(from, Dates.addDays(from, 1), shop.vouchers.all, shop.ratings.all))
    }

    /** Wysyła raport dnia [day] do arkusza i/lub na telefon; [onDone] dostaje opis wyniku. */
    fun sendReport(day: String, toSheets: Boolean, toPhone: Boolean, onDone: (Boolean, String) -> Unit = { _, _ -> }) {
        val s = settings
        val report = report(day)
        val label = Dates.date(Dates.parseDay(day) ?: 0)
        scope.launch {
            val results = mutableListOf<String>()
            var allOk = true
            if (toSheets) {
                val r = withContext(io) { runCatching { Http.request("POST", s.sheetsUrl.trim(), report.toJson().toString(), timeoutMs = 20_000) } }
                val res = r.getOrNull()
                // Sukces tylko wtedy, gdy odpowiedział nasz skrypt ({"ok":true}) — strona logowania Google też ma kod 200.
                val ok = res != null && res.ok && sheetsAccepted(res.body)
                allOk = allOk && ok
                if (ok) sheetsDay = maxOf(sheetsDay, day)
                results += when {
                    ok -> "Raport z $label zapisany w arkuszu"
                    res == null -> "Arkusz: brak połączenia z internetem (${r.exceptionOrNull()?.message})"
                    res.body.contains("accounts.google.com") || res.body.contains("ServiceLogin") ->
                        "Arkusz wymaga logowania — w Apps Script ustaw „Kto ma dostęp: Każdy” i wdróż ponownie"
                    res.ok -> "Arkusz: pod tym adresem nie odpowiada skrypt raportu — wklej adres aplikacji internetowej kończący się na /exec"
                    else -> "Arkusz: błąd ${res.code}"
                }
            }
            if (toPhone) {
                val r = withContext(io) { runCatching { sendToPhone(s, "${s.storeName} · ${s.kioskName}", report.message(), listOf("bar_chart")) } }
                val ok = r.getOrNull()?.ok == true
                allOk = allOk && ok
                if (ok) phoneDay = maxOf(phoneDay, day)
                results += if (ok) "Raport z $label wysłany na telefon" else "Telefon: nie udało się wysłać raportu"
            }
            lastResult = Dates.time(System.currentTimeMillis()).take(5) + " · " + results.joinToString(" · ")
            saveState()
            onDone(allOk, results.joinToString(". "))
        }
    }

    /** Co minutę: o ustawionej godzinie wysyła raport dnia (a rano — zaległy z wczoraj, jeśli tablet był wyłączony). */
    fun onMinute(now: Long = System.currentTimeMillis()) {
        val s = settings
        val wantSheets = s.sheetsUrl.isNotBlank()
        val wantPhone = s.notifyDaily && phoneReady
        if ((!wantSheets && !wantPhone) || now < retryAt) return
        val today = Dates.dayKey(now)
        val yesterday = Dates.dayKey(Dates.addDays(Dates.startOfDay(now), -1))
        val due = when {
            Dates.hour(now) >= s.reportHour -> today
            else -> yesterday
        }
        val sheets = wantSheets && sheetsDay < due && (due == today || hadSales(yesterday))
        val phone = wantPhone && phoneDay < due && (due == today || hadSales(yesterday))
        if (!sheets && !phone) return
        retryAt = now + 10 * 60_000L // przy braku internetu spróbujemy za 10 minut
        sendReport(due, sheets, phone)
    }

    /** Nasz skrypt Apps Script odpowiada {"ok":true}. */
    private fun sheetsAccepted(body: String): Boolean =
        runCatching { JSONObject(body.trim()).optBoolean("ok") }.getOrDefault(false)

    companion object {
        val ORDER_BUTTON = listOf("🧾 Zamów towar" to "order", "📦 Pokaż braki" to "low")
        const val BOT_HELP = "Polecenia kasy:\n/zamow — zamów towar, którego brakuje\n/braki — co się kończy\n/raport — sprzedaż dzisiaj\n" +
            "/tydzien — ten tydzień i poprzedni\n/cena mleko — cena i stan\n/zmien 2000000000015 3,79 — nowa cena\n" +
            "/stan — co się dzieje na kasie\n/kasa — gotówka w kasecie\n/blokuj, /odblokuj — wyłącz albo włącz kasę\n" +
            "/grafik — kto dziś pracuje\n/zadania — co trzeba zrobić\n/notatka treść — wpis do zeszytu zmiany\n" +
            "/terminy — kończące się daty ważności\n/dostawcy — telefony dostawców\n/top — co dziś schodzi najlepiej\n/klienci — karty klienta dziś\n/promocje — co jest teraz w promocji\n/miesiac — utarg w tym miesiącu"
    }

    private fun hadSales(day: String): Boolean {
        val from = Dates.parseDay(day) ?: return false
        val to = Dates.addDays(from, 1)
        return shop.sales.allSales.any { it.timestamp in from until to && !it.demo }
    }
}
