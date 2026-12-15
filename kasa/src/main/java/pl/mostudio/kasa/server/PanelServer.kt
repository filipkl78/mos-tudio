package pl.mostudio.kasa.server

import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.server.application.ApplicationCall
import io.ktor.server.application.install
import io.ktor.server.cio.CIO
import io.ktor.server.engine.EmbeddedServer
import io.ktor.server.engine.embeddedServer
import io.ktor.server.request.receive
import io.ktor.server.request.receiveText
import io.ktor.server.response.header
import io.ktor.server.response.respondBytes
import io.ktor.server.response.respondText
import io.ktor.server.routing.get
import io.ktor.server.routing.post
import io.ktor.server.routing.routing
import io.ktor.server.websocket.DefaultWebSocketServerSession
import io.ktor.server.websocket.WebSockets
import io.ktor.server.websocket.pingPeriod
import io.ktor.server.websocket.webSocket
import io.ktor.websocket.Frame
import io.ktor.websocket.readText
import org.json.JSONObject
import java.net.Inet4Address
import java.net.NetworkInterface
import java.util.concurrent.ConcurrentHashMap
import kotlin.time.Duration.Companion.seconds

class PanelAsset(val contentType: ContentType, val bytes: ByteArray)

class Download(val bytes: ByteArray, val contentType: String, val fileName: String, val inline: Boolean)

/** Odpowiedź publicznego API (telefony klientów, inne kasy). [cors] — można czytać z panelu innej kasy. */
class ApiReply(val status: Int, val json: String, val cors: Boolean = false)

/** Jedno otwarte okno panelu w przeglądarce. */
class PanelSession(val ws: DefaultWebSocketServerSession) {
    @Volatile var employeeId: String? = null
    @Volatile var token: String? = null
}

interface PanelBackend {
    /** Pierwsza wiadomość po połączeniu (lista pracowników do logowania). */
    suspend fun hello(): String

    /** Polecenie z panelu. Zwraca wiadomości do wysłania tylko tej przeglądarce. */
    suspend fun onCommand(session: PanelSession, msg: JSONObject): List<String>

    /** Pliki do pobrania: e-paragony PDF, faktury, zdjęcia, kopia zapasowa, eksport CSV. */
    suspend fun download(path: String, query: Map<String, String>): Download?

    /** Wysłanie pliku z przeglądarki (przywracanie kopii zapasowej). Zwraca JSON z wynikiem. */
    suspend fun upload(path: String, query: Map<String, String>, body: String): String

    /** Publiczne API bez logowania: /api/katalog, /api/koszyk, /api/zdjecie (telefon klienta), /api/stan (inne kasy). */
    suspend fun api(method: String, name: String, query: Map<String, String>, body: ByteArray): ApiReply
}

/**
 * Serwer na tablecie: strona panelu (HTML/JS/CSS), połączenie na żywo (WebSocket) i pliki do pobrania.
 * Stan kasy trafia do wszystkich zalogowanych paneli od razu po każdej zmianie.
 */
class PanelServer(
    private val port: Int,
    private val assets: Map<String, PanelAsset>,
    private val backend: PanelBackend,
) {
    private val sessions = ConcurrentHashMap.newKeySet<PanelSession>()
    private val latest = ConcurrentHashMap<String, String>()
    private var server: EmbeddedServer<*, *>? = null

    val connectedPanels: Int get() = sessions.count { it.employeeId != null }

    fun start() {
        server = embeddedServer(CIO, port = port, host = "0.0.0.0") {
            install(WebSockets) {
                pingPeriod = 10.seconds
            }
            routing {
                get("/") { serveAsset(call, "index.html") }
                // Strona „Skanuj i kupuj” na telefon klienta
                get("/m") { serveAsset(call, "m/index.html") }
                get("/m/") { serveAsset(call, "m/index.html") }
                get("/m/app.js") { serveAsset(call, "m/app.js") }
                get("/m/style.css") { serveAsset(call, "m/style.css") }
                get("/api/{name}") { serveApi(call, "GET", ByteArray(0)) }
                post("/api/{name}") {
                    val length = call.request.headers[HttpHeaders.ContentLength]?.toLongOrNull() ?: 0L
                    if (length > MAX_UPLOAD) {
                        call.respondText("{\"ok\":false,\"message\":\"Plik jest za duży\"}", ContentType.Application.Json, HttpStatusCode.PayloadTooLarge)
                        return@post
                    }
                    serveApi(call, "POST", call.receive<ByteArray>())
                }
                get("/app.js") { serveAsset(call, "app.js") }
                // Ikony i czcionki wspólne dla panelu, telefonu i wyświetlacza klienta
                get("/icons.js") { serveAsset(call, "web/icons.js") }
                get("/fonts/{file}") { serveAsset(call, "fonts/" + call.parameters["file"]) }
                // Wyświetlacz klienta (drugi ekran) i płatność kodem QR telefonem
                get("/ekran") { serveAsset(call, "web/ekran.html") }
                get("/p") { serveAsset(call, "web/pay.html") }
                get("/podglad/{file}") { serveDownload(call, "podglad/" + call.parameters["file"]) }
                get("/kopia/{file}") { serveDownload(call, "kopia/" + call.parameters["file"]) }
                get("/style.css") { serveAsset(call, "style.css") }
                get("/paragon/{file}") { serveDownload(call, "paragon/" + call.parameters["file"]) }
                get("/zwrot/{file}") { serveDownload(call, "zwrot/" + call.parameters["file"]) }
                get("/export/{file}") { serveDownload(call, "export/" + call.parameters["file"]) }
                get("/faktura/{file}") { serveDownload(call, "faktura/" + call.parameters["file"]) }
                get("/img/{file}") { serveDownload(call, "img/" + call.parameters["file"]) }
                get("/backup/{file}") { serveDownload(call, "backup/" + call.parameters["file"]) }
                post("/restore") {
                    val query = call.request.queryParameters.entries().associate { it.key to (it.value.firstOrNull() ?: "") }
                    val result = runCatching { backend.upload("restore", query, call.receiveText()) }.getOrElse {
                        JSONObject().put("ok", false).put("message", "Błąd: ${it.message}").toString()
                    }
                    call.respondText(result, ContentType.Application.Json)
                }
                webSocket("/ws") {
                    val session = PanelSession(this)
                    sessions += session
                    try {
                        send(Frame.Text(backend.hello()))
                        for (frame in incoming) {
                            if (frame !is Frame.Text) continue
                            val msg = runCatching { JSONObject(frame.readText()) }.getOrNull() ?: continue
                            if (msg.optString("type") == "ping") {
                                // Echo do pomiaru opóźnienia w panelu
                                send(Frame.Text(JSONObject().put("type", "pong").put("t", msg.opt("t")).toString()))
                                continue
                            }
                            val replies = runCatching { backend.onCommand(session, msg) }.getOrElse {
                                listOf(JSONObject().put("type", "result").put("ok", false)
                                    .put("message", "Błąd: ${it.message}").toString())
                            }
                            replies.forEach { send(Frame.Text(it)) }
                        }
                    } finally {
                        sessions -= session
                    }
                }
            }
        }.start(wait = false)
    }

    private suspend fun serveAsset(call: ApplicationCall, name: String) {
        val asset = assets[name]
        if (asset == null) {
            call.respondText("Brak pliku $name", status = HttpStatusCode.NotFound)
            return
        }
        call.response.header(HttpHeaders.CacheControl, "no-cache")
        call.respondBytes(asset.bytes, asset.contentType)
    }

    private suspend fun serveApi(call: ApplicationCall, method: String, body: ByteArray) {
        val query = call.request.queryParameters.entries().associate { it.key to (it.value.firstOrNull() ?: "") }
        val reply = runCatching { backend.api(method, call.parameters["name"].orEmpty(), query, body) }.getOrElse {
            ApiReply(500, JSONObject().put("ok", false).put("message", "Błąd: ${it.message}").toString())
        }
        if (reply.cors) call.response.header("Access-Control-Allow-Origin", "*")
        call.response.header(HttpHeaders.CacheControl, "no-store")
        call.respondText(reply.json, ContentType.Application.Json, HttpStatusCode.fromValue(reply.status))
    }

    private suspend fun serveDownload(call: ApplicationCall, path: String) {
        val query = call.request.queryParameters.entries().associate { it.key to (it.value.firstOrNull() ?: "") }
        val d = runCatching { backend.download(path, query) }.getOrNull()
        if (d == null) {
            call.respondText("Nie znaleziono pliku albo brak dostępu.", status = HttpStatusCode.NotFound)
            return
        }
        call.response.header(HttpHeaders.ContentDisposition, (if (d.inline) "inline" else "attachment") + "; filename=\"${d.fileName}\"")
        if (d.contentType.startsWith("image/")) call.response.header(HttpHeaders.CacheControl, "max-age=86400")
        call.respondBytes(d.bytes, ContentType.parse(d.contentType))
    }

    /** Ostatnie wiadomości każdego typu — wysyłane przeglądarce zaraz po zalogowaniu. */
    fun latestMessages(): List<String> = latest.values.toList()

    /** Wysyła nowy stan do wszystkich zalogowanych paneli. */
    suspend fun publish(type: String, json: String) {
        latest[type] = json
        for (s in sessions) {
            if (s.employeeId == null) continue
            runCatching { s.ws.send(Frame.Text(json)) }.onFailure { sessions -= s }
        }
    }

    fun stop() {
        runCatching { server?.stop(200, 500) }
        server = null
    }

    companion object {
        /** Największe zdjęcie z telefonu (telefon i tak je zmniejsza przed wysłaniem). */
        const val MAX_UPLOAD = 4L * 1024 * 1024

        /** Adres IP tabletu w sieci lokalnej (Wi-Fi), np. 192.168.1.25. */
        fun localIpAddress(): String? = runCatching {
            NetworkInterface.getNetworkInterfaces().toList()
                .filter { it.isUp && !it.isLoopback }
                .sortedByDescending { it.name.startsWith("wlan") }
                .flatMap { it.inetAddresses.toList() }
                .filterIsInstance<Inet4Address>()
                .firstOrNull { it.isSiteLocalAddress }
                ?.hostAddress
        }.getOrNull()
    }
}
