package pl.mostudio.kasa.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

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
    fun send(token: String, chatId: String, text: String): HttpResult =
        Http.request("POST", "$apiBase/bot$token/sendMessage",
            JSONObject().put("chat_id", chatId).put("text", text).put("disable_web_page_preview", true).toString())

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

    private fun sendToPhone(s: Settings, title: String, text: String, tags: List<String>): HttpResult = when (s.notifyService) {
        "telegram" -> telegram.send(s.telegramToken, s.telegramChatId, "$title\n$text")
        "ntfy" -> ntfy.send(s.ntfyTopic, title, text, tags)
        else -> HttpResult(0, "Powiadomienia są wyłączone")
    }

    /** Powiadomienie w tle. Ta sama sprawa ([key]) nie częściej niż co [minGapMs]. */
    fun notify(key: String, text: String, tags: List<String> = listOf("shopping_cart"), minGapMs: Long = 60_000, now: Long = System.currentTimeMillis()) {
        if (!phoneReady) return
        val prev = lastSent[key]
        if (prev != null && now - prev < minGapMs) return
        lastSent[key] = now
        val s = settings
        val title = "${s.storeName} · ${s.kioskName}"
        scope.launch(io) { runCatching { sendToPhone(s, title, text, tags) } }
    }

    fun staffCall(what: String) {
        if (settings.notifyHelp) notify("staff:$what", "🔔 $what", listOf("bell"))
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
            "• ${it.emoji} ${it.name}: zostało ${formatAmount(it.stock, it.unit == SaleUnit.Kilogram)}"
        }
        notify("lowstock:" + low.joinToString(",") { it.code }, text, listOf("warning"), minGapMs = 0, now = now)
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
        scope.launch { onDone(withContext(io) { telegram.findChat(token.trim()) }) }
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

    private fun hadSales(day: String): Boolean {
        val from = Dates.parseDay(day) ?: return false
        val to = Dates.addDays(from, 1)
        return shop.sales.allSales.any { it.timestamp in from until to && !it.demo }
    }
}
