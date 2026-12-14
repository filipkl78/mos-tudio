package pl.mostudio.kasa.server

import android.content.Context
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ConcurrentLinkedQueue
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Inne kasy w tej samej sieci Wi-Fi (Android NSD / mDNS). Każda kasa ogłasza się jako usługa „_kasa-mostudio._tcp”
 * i szuka pozostałych. Panel na laptopie pokazuje wtedy wszystkie kasy naraz.
 * Niektóre routery blokują takie ogłoszenia — wtedy kasę dodaje się w panelu ręcznie, po adresie.
 */
class PeerDiscovery(context: Context, private val port: Int) {
    private val nsd = context.applicationContext.getSystemService(Context.NSD_SERVICE) as? NsdManager

    /** Nazwa usługi -> adres panelu tej kasy, np. http://192.168.1.31:8080 */
    val peers = ConcurrentHashMap<String, String>()

    @Volatile private var ownName: String? = null
    private var registration: NsdManager.RegistrationListener? = null
    private var discovery: NsdManager.DiscoveryListener? = null
    private val toResolve = ConcurrentLinkedQueue<NsdServiceInfo>()
    private val resolving = AtomicBoolean(false)

    fun start(name: String) {
        val manager = nsd ?: return
        runCatching {
            val info = NsdServiceInfo().apply {
                serviceName = name.take(40).ifBlank { "Kasa" }
                serviceType = TYPE
                setPort(port)
            }
            registration = object : NsdManager.RegistrationListener {
                override fun onServiceRegistered(info: NsdServiceInfo) { ownName = info.serviceName }
                override fun onRegistrationFailed(info: NsdServiceInfo, errorCode: Int) = Unit
                override fun onServiceUnregistered(info: NsdServiceInfo) = Unit
                override fun onUnregistrationFailed(info: NsdServiceInfo, errorCode: Int) = Unit
            }.also { manager.registerService(info, NsdManager.PROTOCOL_DNS_SD, it) }

            discovery = object : NsdManager.DiscoveryListener {
                override fun onServiceFound(info: NsdServiceInfo) {
                    if (info.serviceName == ownName) return
                    toResolve += info
                    resolveNext()
                }
                override fun onServiceLost(info: NsdServiceInfo) { peers.remove(info.serviceName) }
                override fun onDiscoveryStarted(serviceType: String) = Unit
                override fun onDiscoveryStopped(serviceType: String) = Unit
                override fun onStartDiscoveryFailed(serviceType: String, errorCode: Int) = Unit
                override fun onStopDiscoveryFailed(serviceType: String, errorCode: Int) = Unit
            }.also { manager.discoverServices(TYPE, NsdManager.PROTOCOL_DNS_SD, it) }
        }
    }

    /** Starsze Androidy rozwiązują adresy po jednym naraz. */
    @Suppress("DEPRECATION")
    private fun resolveNext() {
        val manager = nsd ?: return
        if (!resolving.compareAndSet(false, true)) return
        val next = toResolve.poll()
        if (next == null) {
            resolving.set(false)
            return
        }
        runCatching {
            manager.resolveService(next, object : NsdManager.ResolveListener {
                override fun onServiceResolved(info: NsdServiceInfo) {
                    val host = info.host?.hostAddress
                    if (host != null && info.serviceName != ownName && !host.contains(':')) {
                        peers[info.serviceName] = "http://$host:${info.port}"
                    }
                    resolving.set(false)
                    resolveNext()
                }

                override fun onResolveFailed(info: NsdServiceInfo, errorCode: Int) {
                    resolving.set(false)
                    resolveNext()
                }
            })
        }.onFailure {
            resolving.set(false)
        }
    }

    fun stop() {
        val manager = nsd ?: return
        runCatching { registration?.let(manager::unregisterService) }
        runCatching { discovery?.let(manager::stopServiceDiscovery) }
        registration = null
        discovery = null
    }

    companion object {
        const val TYPE = "_kasa-mostudio._tcp."
    }
}
