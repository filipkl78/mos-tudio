package pl.mostudio.kasa.server

import io.ktor.http.ContentType
import io.ktor.server.application.install
import io.ktor.server.cio.CIO
import io.ktor.server.engine.EmbeddedServer
import io.ktor.server.engine.embeddedServer
import io.ktor.server.response.respondText
import io.ktor.server.routing.get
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

/**
 * Serwer na tablecie: pod "/" strona panelu, pod "/ws" połączenie WebSocket.
 * Kasa wysyła stan do wszystkich otwartych paneli natychmiast po każdej zmianie,
 * panel odsyła polecenia (zatwierdź, odrzuć, usuń produkt…).
 */
class PanelServer(
    private val port: Int,
    private val pageHtml: String,
    /** Wywoływane dla każdego polecenia z panelu (poza "ping"). */
    private val onCommand: suspend (JSONObject) -> Unit,
) {
    private val sessions = ConcurrentHashMap.newKeySet<DefaultWebSocketServerSession>()
    private var server: EmbeddedServer<*, *>? = null

    @Volatile
    var latestState: String = "{}"
        private set

    val connectedPanels: Int get() = sessions.size

    fun start() {
        server = embeddedServer(CIO, port = port, host = "0.0.0.0") {
            install(WebSockets) {
                pingPeriod = 10.seconds
            }
            routing {
                get("/") { call.respondText(pageHtml, ContentType.Text.Html) }
                webSocket("/ws") {
                    sessions += this
                    try {
                        send(Frame.Text(latestState))
                        for (frame in incoming) {
                            if (frame !is Frame.Text) continue
                            val msg = runCatching { JSONObject(frame.readText()) }.getOrNull() ?: continue
                            if (msg.optString("type") == "ping") {
                                // Echo do pomiaru opóźnienia w panelu
                                send(Frame.Text(JSONObject().put("type", "pong").put("t", msg.opt("t")).toString()))
                            } else {
                                onCommand(msg)
                            }
                        }
                    } finally {
                        sessions -= this
                    }
                }
            }
        }.start(wait = false)
    }

    /** Wysyła nowy stan do wszystkich paneli. */
    suspend fun publish(stateJson: String) {
        latestState = stateJson
        for (s in sessions) {
            runCatching { s.send(Frame.Text(stateJson)) }.onFailure { sessions -= s }
        }
    }

    fun stop() {
        runCatching { server?.stop(200, 500) }
        server = null
    }

    companion object {
        /** Adres IP tabletu w sieci lokalnej (Wi-Fi), np. 192.168.1.25. */
        fun localIpAddress(): String? = runCatching {
            NetworkInterface.getNetworkInterfaces().toList()
                .filter { it.isUp && !it.isLoopback }
                .flatMap { it.inetAddresses.toList() }
                .filterIsInstance<Inet4Address>()
                .firstOrNull { it.isSiteLocalAddress }
                ?.hostAddress
        }.getOrNull()
    }
}
