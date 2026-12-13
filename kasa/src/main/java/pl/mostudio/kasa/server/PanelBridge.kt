package pl.mostudio.kasa.server

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import pl.mostudio.kasa.data.DefaultCatalog
import pl.mostudio.kasa.data.Dates
import pl.mostudio.kasa.data.Employee
import pl.mostudio.kasa.data.Exports
import pl.mostudio.kasa.data.ReceiptContent
import pl.mostudio.kasa.data.ReceiptPdf
import pl.mostudio.kasa.data.Role
import pl.mostudio.kasa.data.SaleRecord
import pl.mostudio.kasa.data.ShopData
import pl.mostudio.kasa.data.Summary
import pl.mostudio.kasa.data.formatAmount
import pl.mostudio.kasa.data.formatDuration
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.data.formatWeight
import pl.mostudio.kasa.data.productFromJson
import pl.mostudio.kasa.data.toJson
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.StaffAction
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap

/**
 * Łączy kasę z panelem w przeglądarce: buduje wiadomości ze stanem kasy, sprzedażą i magazynem,
 * obsługuje polecenia z panelu i pliki do pobrania. Wszystko na danych kasy dzieje się w głównym wątku.
 */
class PanelBridge(
    private val vm: KasaViewModel,
    private val shop: ShopData,
    private val scope: CoroutineScope,
    assets: Map<String, PanelAsset>,
) : PanelBackend {

    private val server = PanelServer(PORT, assets, this)

    /** token -> id pracownika */
    private val tokens = ConcurrentHashMap<String, String>()

    /** Zmienia się o północy, żeby statystyki „dziś” przeliczyły się same. */
    private var today by mutableStateOf(Dates.dayKey(System.currentTimeMillis()))

    val connectedPanels: Int get() = server.connectedPanels

    fun start(onError: (String) -> Unit) {
        scope.launch(Dispatchers.IO) {
            runCatching { server.start() }.onFailure {
                withContext(Dispatchers.Main) { onError("Nie udało się uruchomić panelu: ${it.message}") }
            }
        }
        publish("state") { stateJson() }
        publish("products") { productsJson() }
        publish("sales") { salesJson() }
        publish("employees") { employeesJson() }
        publish("log") { logJson() }
        publish("settings") { settingsJson() }
        scope.launch {
            while (true) {
                delay(60_000)
                today = Dates.dayKey(System.currentTimeMillis())
            }
        }
    }

    fun stop() = server.stop()

    /** Każda zmiana danych, które czyta [build], od razu trafia do paneli. */
    private fun publish(type: String, build: () -> String) {
        scope.launch { snapshotFlow { build() }.collectLatest { server.publish(type, it) } }
    }

    // ================================================================ Wiadomości do panelu

    private fun stateJson(): String {
        val s = shop.settings.value
        val t = vm.totals
        val loyalty = vm.loyaltyActive
        shop.products.version // nierozpoznane kody znikają, gdy dodamy produkt
        return JSONObject().apply {
            put("type", "state")
            put("screen", vm.screen.name)
            put("tab", vm.tab.name)
            put("locked", vm.locked)
            put("lockReason", vm.lockReason)
            put("outOfOrder", s.outOfOrder)
            put("demo", s.demoMode)
            put("voice", s.voiceEnabled)
            put("loyalty", loyalty)
            put("elapsedMs", vm.startedAt?.let { System.currentTimeMillis() - it } ?: JSONObject.NULL)
            put("count", vm.count)
            put("lastLineId", vm.lastLineId ?: -1)
            put("needsAgeCheck", vm.needsAgeCheck)
            put("lines", JSONArray().apply {
                vm.lines.forEach { l ->
                    put(JSONObject().apply {
                        put("id", l.id)
                        put("name", l.product.name)
                        put("emoji", l.product.emoji)
                        put("detail", if (l.isWeighed) "${formatWeight(l.grams)} × ${formatPrice(l.product.price)}/kg"
                        else "${l.quantity} × ${formatPrice(l.product.price)}")
                        put("total", formatPrice(l.total(loyalty)))
                        put("discounts", JSONArray(l.discounts(loyalty).map { "${it.first} ${formatPrice(-it.second)}" }))
                        put("deposit", if (l.depositTotal > 0) "+ kaucja ${formatPrice(l.depositTotal)}" else "")
                        put("age", l.product.ageRestricted)
                    })
                }
            })
            put("coupons", JSONArray().apply {
                t.coupons.forEach { put(JSONObject().put("label", it.label).put("value", formatPrice(-it.value))) }
            })
            put("vouchers", JSONArray().apply {
                t.vouchers.forEach { put(JSONObject().put("label", it.label).put("value", formatPrice(-it.value))) }
            })
            put("containers", JSONObject().put("count", vm.containers.size).put("value", formatPrice(vm.containersValue)))
            put("totals", JSONObject().apply {
                put("regular", formatPrice(t.regular))
                put("discount", if (t.discount > 0) formatPrice(-t.discount) else "")
                put("deposits", if (t.deposits > 0) formatPrice(t.deposits) else "")
                put("vouchers", if (t.voucherTotal > 0) formatPrice(-t.voucherTotal) else "")
                put("toPay", formatPrice(t.toPay))
            })
            val req = vm.pendingStaffAction
            put("request", if (req == null) JSONObject.NULL else JSONObject().put("id", vm.staffRequestId).put("label", requestLabel(req)))
            put("payment", JSONObject().put("state", vm.paymentState.name).put("method", vm.paymentMethod?.label ?: ""))
            put("unknown", JSONArray().apply {
                vm.unknownCodes.filter { shop.products.find(it.code) == null }.reversed().forEach {
                    put(JSONObject().put("code", it.code).put("time", it.time))
                }
            })
        }.toString()
    }

    private fun requestLabel(a: StaffAction): String = when (a) {
        is StaffAction.RemoveLine -> "Usunięcie produktu: " + (vm.lines.firstOrNull { it.id == a.lineId }?.product?.name ?: "?")
        StaffAction.VerifyAge -> "Weryfikacja wieku (alkohol 18+)"
        StaffAction.CancelTransaction -> "Anulowanie całych zakupów"
        StaffAction.Help -> "Klient wzywa pomocy"
        StaffAction.Unlock -> "Odblokowanie wstrzymanej transakcji"
        StaffAction.EndOutOfOrder -> "Wyłączenie trybu awarii"
    }

    private fun productsJson(): String {
        shop.products.version
        return JSONObject().apply {
            put("type", "products")
            put("items", JSONArray().apply { shop.products.all.forEach { put(it.toJson()) } })
            put("coupons", JSONArray().apply {
                DefaultCatalog.coupons.forEach {
                    put(JSONObject().put("code", it.code).put("name", it.name).put("emoji", it.emoji).put("conditions", it.conditions))
                }
            })
        }.toString()
    }

    private fun summaryJson(s: Summary, label: String): JSONObject = JSONObject().apply {
        put("label", label)
        put("revenue", formatPrice(s.revenue))
        put("count", s.count)
        put("avg", formatPrice(s.avg))
        put("discounts", formatPrice(s.discounts))
        put("deposits", formatPrice(s.deposits))
        put("vouchersUsed", formatPrice(s.vouchersUsed))
        put("returns", formatPrice(s.returnsTotal))
        put("returnsCount", s.returnsCount)
        put("net", formatPrice(s.net))
        put("demoCount", s.demoCount)
        put("avgDuration", if (s.count == 0) "–" else formatDuration(s.avgDurationMs))
        put("vouchersIssued", s.vouchersIssued)
        put("vouchersIssuedValue", formatPrice(s.vouchersIssuedValue))
        put("containers", s.containers)
        put("methods", JSONArray().apply {
            s.methods.forEach { put(JSONObject().put("method", it.method).put("count", it.count).put("total", formatPrice(it.total))) }
        })
        put("vat", JSONArray().apply {
            s.vat.forEach {
                put(JSONObject().put("rate", "${it.vat.letter} ${it.vat.percent}%").put("gross", formatPrice(it.gross)).put("tax", formatPrice(it.tax)))
            }
        })
        put("top", JSONArray().apply {
            s.top.forEach {
                put(JSONObject().put("name", it.name).put("emoji", it.emoji)
                    .put("amount", formatAmount(it.amount, it.isWeighed)).put("revenue", formatPrice(it.revenue)))
            }
        })
        put("days", JSONArray().apply {
            s.days.forEach { put(JSONObject().put("day", it.day).put("count", it.count).put("revenue", formatPrice(it.revenue))) }
        })
    }

    private fun saleRowJson(r: SaleRecord, returned: Set<Int>): JSONObject = JSONObject().apply {
        put("number", r.number)
        put("time", r.timestamp)
        put("total", formatPrice(r.toPay))
        put("method", r.method)
        put("items", r.items.size)
        put("loyalty", r.loyalty)
        put("demo", r.demo)
        put("key", r.receiptKey)
        put("duration", formatDuration(r.durationMs))
        put("returned", r.number in returned)
    }

    private fun salesJson(): String {
        today
        shop.sales.version
        shop.vouchers.version
        val from = Dates.startOfDay(System.currentTimeMillis())
        val summary = shop.sales.summary(from, Dates.addDays(from, 1), shop.vouchers.all)
        val returned = shop.sales.allReturns.map { it.saleNumber }.toSet()
        val open = shop.vouchers.all.filter { !it.isUsed }
        return JSONObject().apply {
            put("type", "sales")
            put("today", summaryJson(summary, "Dziś"))
            put("recent", JSONArray().apply { shop.sales.allSales.takeLast(60).reversed().forEach { put(saleRowJson(it, returned)) } })
            put("returns", JSONArray().apply {
                shop.sales.allReturns.takeLast(30).reversed().forEach { r ->
                    put(JSONObject().put("id", r.id).put("saleNumber", r.saleNumber).put("time", r.timestamp)
                        .put("employee", r.employee).put("reason", r.reason).put("method", r.method)
                        .put("total", formatPrice(r.total)))
                }
            })
            put("vouchers", JSONObject().apply {
                put("openCount", open.size)
                put("openValue", formatPrice(open.sumOf { it.amount }))
                put("recent", JSONArray().apply {
                    shop.vouchers.all.takeLast(15).reversed().forEach { v ->
                        put(JSONObject().put("number", v.number).put("code", v.code).put("amount", formatPrice(v.amount))
                            .put("containers", v.containers).put("time", v.createdAt).put("usedInSale", v.usedInSale ?: JSONObject.NULL))
                    }
                })
            })
        }.toString()
    }

    private fun employeesJson(): String {
        shop.employees.version
        return JSONObject().apply {
            put("type", "employees")
            put("items", JSONArray().apply {
                shop.employees.all.forEach {
                    put(JSONObject().put("id", it.id).put("name", it.name).put("role", it.role.name).put("roleLabel", it.role.label))
                }
            })
        }.toString()
    }

    private fun logJson(): String {
        shop.audit.version
        return JSONObject().apply {
            put("type", "log")
            put("items", JSONArray().apply {
                shop.audit.entries.takeLast(300).reversed().forEach {
                    put(JSONObject().put("time", it.time).put("who", it.who).put("action", it.action).put("source", it.source))
                }
            })
        }.toString()
    }

    private fun settingsJson(): String {
        val s = shop.settings.value
        return JSONObject().apply {
            put("type", "settings")
            put("demoMode", s.demoMode)
            put("voiceEnabled", s.voiceEnabled)
            put("outOfOrder", s.outOfOrder)
            put("outOfOrderMessage", s.outOfOrderMessage)
            put("depositRate", s.depositRate)
        }.toString()
    }

    // ================================================================ Polecenia z panelu

    override suspend fun hello(): String = withContext(Dispatchers.Main) {
        JSONObject().apply {
            put("type", "hello")
            put("store", DefaultCatalog.STORE_NAME)
            put("employees", JSONArray().apply {
                shop.employees.all.forEach { put(JSONObject().put("id", it.id).put("name", it.name).put("role", it.role.label)) }
            })
        }.toString()
    }

    override suspend fun onCommand(session: PanelSession, msg: JSONObject): List<String> =
        withContext(Dispatchers.Main) { handle(session, msg) }

    private fun result(ok: Boolean, message: String) =
        JSONObject().put("type", "result").put("ok", ok).put("message", message).toString()

    private fun authOk(e: Employee, token: String) = JSONObject().put("type", "authOk").put("token", token)
        .put("employee", JSONObject().put("id", e.id).put("name", e.name).put("role", e.role.name).put("roleLabel", e.role.label))
        .toString()

    private val authFailed = JSONObject().put("type", "authFailed").toString()

    private fun handle(session: PanelSession, msg: JSONObject): List<String> {
        when (msg.optString("type")) {
            "login" -> {
                val e = shop.employees.byId(msg.optString("employeeId"))
                if (e == null || e.pin != msg.optString("pin")) {
                    return listOf(JSONObject().put("type", "loginError").put("message", "Nieprawidłowy PIN").toString())
                }
                val token = UUID.randomUUID().toString()
                tokens[token] = e.id
                session.employeeId = e.id
                session.token = token
                shop.audit.add(e.name, "Zalogowano do panelu", "panel")
                return listOf(authOk(e, token)) + server.latestMessages()
            }
            "auth" -> {
                val token = msg.optString("token")
                val e = shop.employees.byId(tokens[token]) ?: return listOf(authFailed)
                session.employeeId = e.id
                session.token = token
                return listOf(authOk(e, token)) + server.latestMessages()
            }
        }

        val me = shop.employees.byId(session.employeeId) ?: return listOf(authFailed)
        val manager = me.role == Role.Manager
        fun managerOnly() = result(false, "Tylko kierownik może to zrobić")

        return when (msg.optString("type")) {
            "logout" -> {
                session.token?.let { tokens.remove(it) }
                session.employeeId = null
                session.token = null
                listOf(authFailed)
            }
            "approve" -> listOf(result(true, vm.panelApprove(msg.optInt("requestId"), me)))
            "reject" -> listOf(result(true, vm.panelReject(msg.optInt("requestId"), me)))
            "removeLine" -> listOf(result(true, vm.panelRemoveLine(msg.optLong("lineId"), me)))
            "verifyAge" -> listOf(result(true, vm.panelVerifyAge(me)))
            "cancelTransaction" -> listOf(result(true, vm.panelCancel(me)))
            "lock" -> listOf(result(true, vm.panelLock(msg.optString("reason"), me)))
            "unlock" -> listOf(result(true, vm.panelUnlock(me)))
            "dismissUnknown" -> {
                vm.dismissUnknown(msg.optString("code"))
                emptyList()
            }
            "setSettings" -> {
                if (msg.has("demoMode")) vm.setDemoMode(msg.getBoolean("demoMode"), me, "panel")
                if (msg.has("voiceEnabled")) vm.setVoice(msg.getBoolean("voiceEnabled"), me, "panel")
                if (msg.has("outOfOrder")) {
                    vm.setOutOfOrder(msg.getBoolean("outOfOrder"), me, "panel", msg.optString("outOfOrderMessage", "").takeIf { msg.has("outOfOrderMessage") })
                }
                if (msg.has("depositRate")) {
                    if (!manager) return listOf(managerOnly())
                    val rate = msg.optInt("depositRate", -1)
                    if (rate !in 1..1000) return listOf(result(false, "Nieprawidłowa kwota kaucji"))
                    vm.setDepositRate(rate, me)
                }
                listOf(result(true, "Zapisano ustawienia"))
            }
            "saveProduct" -> {
                if (!manager) return listOf(managerOnly())
                val product = runCatching { productFromJson(msg.getJSONObject("product")) }.getOrNull()
                    ?: return listOf(result(false, "Nieprawidłowe dane produktu"))
                val original = msg.optString("originalCode").takeIf { it.isNotBlank() }
                val before = original?.let { shop.products.find(it) }
                val error = shop.products.save(product, original)
                if (error != null) return listOf(result(false, error))
                vm.dismissUnknown(product.code)
                val what = when {
                    before == null -> "Dodano produkt: ${product.name} (${formatPrice(product.price)})"
                    before.price != product.price -> "Zmieniono cenę: ${product.name} ${formatPrice(before.price)} → ${formatPrice(product.price)}"
                    else -> "Zmieniono produkt: ${product.name}"
                }
                shop.audit.add(me.name, what, "panel")
                listOf(result(true, "Zapisano: ${product.name}"))
            }
            "deleteProduct" -> {
                if (!manager) return listOf(managerOnly())
                val p = shop.products.find(msg.optString("code")) ?: return listOf(result(false, "Nie ma takiego produktu"))
                shop.products.delete(p.code)
                shop.audit.add(me.name, "Usunięto produkt: ${p.name}", "panel")
                listOf(result(true, "Usunięto: ${p.name}"))
            }
            "delivery" -> {
                val error = shop.receiveDelivery(msg.optString("code"), msg.optDouble("amount", 0.0), msg.optString("note"), me)
                listOf(result(error == null, error ?: "Przyjęto dostawę"))
            }
            "getSale" -> {
                val sale = shop.sales.find(msg.optInt("number")) ?: return listOf(result(false, "Nie ma paragonu nr ${msg.optInt("number")}"))
                val returned = shop.sales.returnedAmounts(sale.number)
                listOf(JSONObject().apply {
                    put("type", "sale")
                    put("number", sale.number)
                    put("time", sale.timestamp)
                    put("demo", sale.demo)
                    put("total", formatPrice(sale.toPay))
                    put("method", sale.method)
                    put("items", JSONArray().apply {
                        sale.items.forEachIndexed { i, item ->
                            val back = returned[i] ?: 0.0
                            put(JSONObject().put("index", i).put("name", item.name).put("emoji", item.emoji)
                                .put("amount", item.amount).put("weighed", item.isWeighed)
                                .put("amountText", formatAmount(item.amount, item.isWeighed))
                                .put("paid", formatPrice(item.paid + item.deposit))
                                .put("left", item.amount - back)
                                .put("returnedText", if (back > 0) formatAmount(back, item.isWeighed) else ""))
                        }
                    })
                }.toString())
            }
            "return" -> {
                val itemsArr = msg.optJSONArray("items") ?: JSONArray()
                val items = (0 until itemsArr.length()).associate { i ->
                    val o = itemsArr.getJSONObject(i)
                    o.getInt("index") to o.optDouble("amount", 0.0)
                }
                val saleNumber = msg.optInt("saleNumber")
                shop.registerReturn(saleNumber, items, msg.optString("reason"), msg.optString("method"), me).fold(
                    onSuccess = { record ->
                        val sale = shop.sales.find(saleNumber)
                        val file = shop.returnFile(record.id)
                        scope.launch(Dispatchers.IO) { runCatching { ReceiptPdf.write(ReceiptContent.forReturn(record, sale), file) } }
                        listOf(result(true, "Zwrot nr ${record.id} zapisany: ${formatPrice(record.total)} do zwrotu klientowi"))
                    },
                    onFailure = { listOf(result(false, it.message ?: "Nie udało się zapisać zwrotu")) },
                )
            }
            "report" -> {
                val from = Dates.parseDay(msg.optString("from")) ?: return listOf(result(false, "Wybierz datę początkową"))
                val toDay = Dates.parseDay(msg.optString("to")) ?: from
                val to = Dates.addDays(Dates.startOfDay(toDay), 1)
                val label = if (msg.optString("from") == msg.optString("to")) msg.optString("from")
                else "${msg.optString("from")} – ${msg.optString("to")}"
                val s = shop.sales.summary(Dates.startOfDay(from), to, shop.vouchers.all)
                listOf(JSONObject().put("type", "report").put("from", msg.optString("from")).put("to", msg.optString("to"))
                    .put("summary", summaryJson(s, label)).toString())
            }
            "saveEmployee" -> {
                if (!manager) return listOf(managerOnly())
                val role = runCatching { Role.valueOf(msg.optString("role")) }.getOrDefault(Role.Cashier)
                val id = msg.optString("id").takeIf { it.isNotBlank() }
                val error = shop.employees.save(id, msg.optString("name"), msg.optString("pin"), role)
                if (error == null) shop.audit.add(me.name, (if (id == null) "Dodano" else "Zmieniono") + " pracownika: ${msg.optString("name")} (${role.label})", "panel")
                listOf(result(error == null, error ?: "Zapisano pracownika"))
            }
            "deleteEmployee" -> {
                if (!manager) return listOf(managerOnly())
                val e = shop.employees.byId(msg.optString("id"))
                val error = shop.employees.delete(msg.optString("id"))
                if (error == null && e != null) {
                    tokens.entries.removeAll { it.value == e.id }
                    shop.audit.add(me.name, "Usunięto pracownika: ${e.name}", "panel")
                }
                listOf(result(error == null, error ?: "Usunięto pracownika"))
            }
            "clearSales" -> {
                if (!manager) return listOf(managerOnly())
                shop.clearHistory()
                shop.audit.add(me.name, "Wyczyszczono historię sprzedaży, zwrotów i bonów", "panel")
                listOf(result(true, "Historia wyczyszczona"))
            }
            else -> listOf(result(false, "Nieznane polecenie"))
        }
    }

    // ================================================================ Pliki do pobrania

    override suspend fun download(path: String, query: Map<String, String>): Download? {
        val parts = path.trim('/').split('/')
        val name = parts.getOrNull(1) ?: return null
        return when (parts[0]) {
            // E-paragon dla klienta: /paragon/12-abcdefgh.pdf (bez logowania, chroniony losowym kluczem)
            "paragon" -> {
                val base = name.removeSuffix(".pdf")
                val number = base.substringBefore('-').toIntOrNull() ?: return null
                val key = base.substringAfter('-', "")
                val sale = withContext(Dispatchers.Main) { shop.sales.find(number) } ?: return null
                if (sale.receiptKey != key) return null
                val file = shop.receiptFile(number)
                if (!file.exists()) ReceiptPdf.write(ReceiptContent.forSale(sale), file, barcode = "P$number")
                Download(file.readBytes(), "application/pdf", "paragon-$number.pdf", inline = true)
            }
            "zwrot" -> {
                if (!authorized(query["t"])) return null
                val id = name.removeSuffix(".pdf").toIntOrNull() ?: return null
                val file = shop.returnFile(id)
                if (!file.exists()) {
                    val (record, sale) = withContext(Dispatchers.Main) {
                        val r = shop.sales.allReturns.firstOrNull { it.id == id }
                        r to r?.let { shop.sales.find(it.saleNumber) }
                    }
                    record ?: return null
                    ReceiptPdf.write(ReceiptContent.forReturn(record, sale), file)
                }
                Download(file.readBytes(), "application/pdf", "zwrot-$id.pdf", inline = true)
            }
            "export" -> {
                if (!authorized(query["t"])) return null
                val from = query["from"]?.let(Dates::parseDay)
                val to = query["to"]?.let(Dates::parseDay)?.let { Dates.addDays(it, 1) }
                fun inRange(t: Long) = (from == null || t >= from) && (to == null || t < to)
                val bytes = withContext(Dispatchers.Main) {
                    when (name) {
                        "transakcje.csv" -> Exports.transactions(shop.sales.allSales.filter { inRange(it.timestamp) })
                        "pozycje.csv" -> Exports.items(shop.sales.allSales.filter { inRange(it.timestamp) })
                        "zwroty.csv" -> Exports.returns(shop.sales.allReturns.filter { inRange(it.timestamp) })
                        "magazyn.csv" -> Exports.stock(shop.products.all)
                        else -> null
                    }
                } ?: return null
                Download(bytes, "text/csv; charset=utf-8", name, inline = false)
            }
            else -> null
        }
    }

    private suspend fun authorized(token: String?): Boolean {
        val id = token?.let { tokens[it] } ?: return false
        return withContext(Dispatchers.Main) { shop.employees.byId(id) != null }
    }

    companion object {
        const val PORT = 8080
    }
}
