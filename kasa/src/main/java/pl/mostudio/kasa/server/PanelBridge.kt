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
import pl.mostudio.kasa.data.Amount
import pl.mostudio.kasa.data.CustomerStore
import pl.mostudio.kasa.data.Dates
import pl.mostudio.kasa.data.DefaultCatalog
import pl.mostudio.kasa.data.Employee
import pl.mostudio.kasa.data.Exports
import pl.mostudio.kasa.data.InvoicePdf
import pl.mostudio.kasa.data.OrderLine
import pl.mostudio.kasa.data.ReceiptContent
import pl.mostudio.kasa.data.ReceiptPdf
import pl.mostudio.kasa.data.Role
import pl.mostudio.kasa.data.SaleRecord
import pl.mostudio.kasa.data.ShopData
import pl.mostudio.kasa.data.Summary
import pl.mostudio.kasa.data.formatAmount
import pl.mostudio.kasa.data.formatDuration
import pl.mostudio.kasa.data.formatNip
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.data.formatWeight
import pl.mostudio.kasa.data.maskPhone
import pl.mostudio.kasa.data.productFromJson
import pl.mostudio.kasa.data.promotionFromJson
import pl.mostudio.kasa.data.toJson
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.Screen
import pl.mostudio.kasa.ui.StaffAction
import java.util.Base64
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap

/**
 * Łączy kasę z panelem w przeglądarce: buduje wiadomości ze stanem kasy, sprzedażą, magazynem, promocjami
 * i klientami, obsługuje polecenia z panelu i pliki. Wszystko na danych kasy dzieje się w głównym wątku.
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
        publish("promotions") { promotionsJson() }
        publish("customers") { customersJson() }
        publish("orders") { ordersJson() }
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

    private fun amounts(list: List<Amount>) = JSONArray().apply {
        list.forEach { put(JSONObject().put("label", it.label).put("value", formatPrice(-it.value))) }
    }

    // ================================================================ Wiadomości do panelu

    private fun stateJson(): String {
        val s = shop.settings.value
        val t = vm.totals
        val ctx = vm.priceContext
        shop.products.version // nierozpoznane kody znikają, gdy dodamy produkt
        return JSONObject().apply {
            put("type", "state")
            put("screen", vm.screen.name)
            put("tab", vm.tab.name)
            put("lang", vm.lang.name)
            put("locked", vm.locked)
            put("lockReason", vm.lockReason)
            put("outOfOrder", s.outOfOrder)
            put("demo", s.demoMode)
            put("voice", s.voiceEnabled)
            put("kiosk", s.kioskName)
            put("loyalty", vm.loyaltyActive)
            put("points", if (vm.loyaltyActive) JSONObject().put("available", vm.availablePoints).put("toEarn", vm.pointsToEarn) else JSONObject.NULL)
            put("stillHere", vm.stillHereSeconds ?: JSONObject.NULL)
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
                        put("code", l.product.code)
                        put("image", l.product.imageVersion)
                        put("detail", if (l.isWeighed) "${formatWeight(l.grams)} × ${formatPrice(l.product.price)}/kg"
                        else "${l.quantity} × ${formatPrice(l.product.price)}")
                        put("total", formatPrice(ctx.total(l)))
                        put("discounts", JSONArray(ctx.discounts(l).map { "${it.first} ${formatPrice(-it.second)}" }))
                        put("deposit", if (l.depositTotal > 0) "+ kaucja ${formatPrice(l.depositTotal)}" else "")
                        put("age", l.product.ageRestricted)
                        put("tag", when {
                            l.rewardId != null -> "⭐ nagroda za punkty"
                            l.shortDate != null -> "⏳ krótka data −${l.shortDate.percent}%"
                            else -> ""
                        })
                    })
                }
            })
            put("bundles", amounts(t.bundles))
            put("coupons", amounts(t.coupons))
            put("rewards", amounts(t.rewards))
            put("vouchers", amounts(t.vouchers))
            put("giftCards", amounts(t.giftCards))
            put("containers", JSONObject().put("count", vm.containers.size).put("value", formatPrice(vm.containersValue)))
            put("nip", vm.buyerNip?.let(::formatNip) ?: JSONObject.NULL)
            put("totals", JSONObject().apply {
                put("regular", formatPrice(t.regular))
                put("discount", if (t.discount > 0) formatPrice(-t.discount) else "")
                put("deposits", if (t.deposits > 0) formatPrice(t.deposits) else "")
                put("vouchers", if (t.voucherTotal + t.giftCardTotal > 0) formatPrice(-(t.voucherTotal + t.giftCardTotal)) else "")
                put("donation", if (t.donation > 0) formatPrice(t.donation) else "")
                put("toPay", formatPrice(t.toPay))
            })
            val req = vm.pendingStaffAction
            put("request", if (req == null) JSONObject.NULL else JSONObject().put("id", vm.staffRequestId).put("label", requestLabel(req)))
            put("payment", JSONObject().put("state", vm.paymentState.name).put("method", vm.paymentMethod?.label ?: ""))
            put("inventory", if (vm.screen == Screen.Inventory) JSONObject().put("by", vm.inventoryBy?.name ?: "").put("count", vm.inventoryCounts.size) else JSONObject.NULL)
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
        StaffAction.Unlock -> "Odblokowanie wstrzymanej transakcji" + if (vm.lockReason.isNotBlank()) " (${vm.lockReason})" else ""
        StaffAction.EndOutOfOrder -> "Wyłączenie trybu awarii"
    }

    private fun productsJson(): String {
        shop.products.version
        return JSONObject().apply {
            put("type", "products")
            put("items", JSONArray().apply { shop.products.all.forEach { put(it.toJson()) } })
            put("categories", JSONArray(shop.products.categories))
            put("suppliers", JSONArray(shop.products.suppliers))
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
        put("revenueValue", s.revenue)
        put("count", s.count)
        put("avg", formatPrice(s.avg))
        put("discounts", formatPrice(s.discounts))
        put("deposits", formatPrice(s.deposits))
        put("vouchersUsed", formatPrice(s.vouchersUsed))
        put("giftCardsUsed", formatPrice(s.giftCardsUsed))
        put("returns", formatPrice(s.returnsTotal))
        put("returnsCount", s.returnsCount)
        put("net", formatPrice(s.net))
        put("demoCount", s.demoCount)
        put("avgDuration", if (s.count == 0) "–" else formatDuration(s.avgDurationMs))
        put("vouchersIssued", s.vouchersIssued)
        put("vouchersIssuedValue", formatPrice(s.vouchersIssuedValue))
        put("containers", s.containers)
        put("donations", formatPrice(s.donations))
        put("donationsCount", s.donationsCount)
        put("hourCounts", JSONArray(s.hourCounts))
        put("hourRevenue", JSONArray(s.hourRevenue))
        put("ratingCount", s.ratingCount)
        put("ratingAvg", if (s.ratingCount == 0) "–" else "%.1f".format(java.util.Locale.ROOT, s.ratingAvg).replace('.', ','))
        put("ratingDist", JSONArray(s.ratingDist))
        put("pointsEarned", s.pointsEarned)
        put("pointsUsed", s.pointsUsed)
        put("loyaltyCount", s.loyaltyCount)
        put("methods", JSONArray().apply {
            s.methods.forEach { put(JSONObject().put("method", it.method).put("count", it.count).put("total", formatPrice(it.total))) }
        })
        put("vat", JSONArray().apply {
            s.vat.forEach {
                put(JSONObject().put("rate", "${it.vat.letter} ${it.vat.percent}%").put("gross", formatPrice(it.gross))
                    .put("net", formatPrice(it.gross - it.tax)).put("tax", formatPrice(it.tax)))
            }
        })
        put("top", JSONArray().apply {
            s.top.forEach {
                put(JSONObject().put("name", it.name).put("emoji", it.emoji)
                    .put("amount", formatAmount(it.amount, it.isWeighed)).put("revenue", formatPrice(it.revenue)))
            }
        })
        put("days", JSONArray().apply {
            s.days.forEach {
                put(JSONObject().put("day", it.day).put("count", it.count).put("revenue", formatPrice(it.revenue)).put("revenueValue", it.revenue))
            }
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
        put("nip", r.buyerNip?.let(::formatNip) ?: JSONObject.NULL)
        put("donation", if (r.donation > 0) formatPrice(r.donation) else "")
        val invoice = shop.invoices.forSale(r.number)
        put("invoice", if (invoice == null) JSONObject.NULL else JSONObject().put("id", invoice.id).put("number", invoice.number))
    }

    private fun salesJson(): String {
        today
        shop.sales.version
        shop.vouchers.version
        shop.ratings.version
        shop.invoices.version
        val from = Dates.startOfDay(System.currentTimeMillis())
        val summary = shop.sales.summary(from, Dates.addDays(from, 1), shop.vouchers.all, shop.ratings.all)
        val returned = shop.sales.allReturns.map { it.saleNumber }.toSet()
        val open = shop.vouchers.all.filter { !it.isUsed }
        return JSONObject().apply {
            put("type", "sales")
            put("today", summaryJson(summary, "Dziś"))
            put("recent", JSONArray().apply { shop.sales.allSales.takeLast(80).reversed().forEach { put(saleRowJson(it, returned)) } })
            put("returns", JSONArray().apply {
                shop.sales.allReturns.takeLast(30).reversed().forEach { r ->
                    put(JSONObject().put("id", r.id).put("saleNumber", r.saleNumber).put("time", r.timestamp)
                        .put("employee", r.employee).put("reason", r.reason).put("method", r.method)
                        .put("total", formatPrice(r.total)))
                }
            })
            put("invoices", JSONArray().apply {
                shop.invoices.all.takeLast(30).reversed().forEach { i ->
                    put(JSONObject().put("id", i.id).put("number", i.number).put("saleNumber", i.saleNumber).put("time", i.time)
                        .put("nip", formatNip(i.nip)).put("company", i.company).put("employee", i.employee))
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

    private fun promotionsJson(): String {
        shop.promotions.version
        shop.giftCards.version
        shop.labels.version
        shop.products.version
        vm.minuteTick
        val now = System.currentTimeMillis()
        fun productName(code: String) = shop.products.find(code)?.let { "${it.emoji} ${it.name}" } ?: code
        return JSONObject().apply {
            put("type", "promotions")
            put("items", JSONArray().apply {
                shop.promotions.all.forEach { p ->
                    put(p.toJson().apply {
                        put("running", p.isRunning(now))
                        put("kindLabel", p.kind.label)
                        put("describe", p.describe)
                        put("whenText", p.whenText)
                        put("targets", if (p.productCodes.isNotEmpty()) p.productCodes.joinToString(" + ") { productName(it) } else "kategoria: ${p.category}")
                    })
                }
            })
            put("rewards", JSONArray().apply {
                DefaultCatalog.rewards.forEach { r ->
                    put(JSONObject().put("id", r.id).put("name", r.name).put("emoji", r.emoji).put("points", r.points))
                }
            })
            put("giftCards", JSONArray().apply {
                shop.giftCards.all.takeLast(60).reversed().forEach { g ->
                    put(JSONObject().put("number", g.number).put("code", g.code).put("initial", formatPrice(g.initial))
                        .put("balance", formatPrice(g.balance)).put("empty", g.balance <= 0).put("createdAt", g.createdAt)
                        .put("createdBy", g.createdBy).put("lastUsedAt", g.lastUsedAt ?: JSONObject.NULL))
                }
            })
            put("labels", JSONArray().apply {
                shop.labels.all.takeLast(60).reversed().forEach { l -> put(labelJson(l)) }
            })
        }.toString()
    }

    private fun labelJson(l: pl.mostudio.kasa.data.ShortDateLabel): JSONObject {
        val p = shop.products.find(l.productCode)
        val price = p?.price ?: 0
        return JSONObject().put("code", l.code).put("product", p?.name ?: l.productCode).put("emoji", p?.emoji ?: "📦")
            .put("percent", l.percent).put("createdAt", l.createdAt).put("usedInSale", l.usedInSale ?: JSONObject.NULL)
            .put("oldPrice", formatPrice(price)).put("newPrice", formatPrice(price - price * l.percent / 100))
    }

    private fun customersJson(): String {
        shop.customers.version
        val all = shop.customers.all
        return JSONObject().apply {
            put("type", "customers")
            put("count", all.size)
            put("points", all.sumOf { it.points })
            put("spent", formatPrice(all.sumOf { it.spent }))
            put("welcomeBonus", CustomerStore.WELCOME_BONUS)
            put("items", JSONArray().apply {
                all.sortedByDescending { it.lastVisit }.forEach { c ->
                    put(JSONObject().put("key", customerKey(c.phone)).put("phone", maskPhone(c.phone)).put("points", c.points)
                        .put("visits", c.visits).put("spent", formatPrice(c.spent)).put("joinedAt", c.joinedAt).put("lastVisit", c.lastVisit))
                }
            })
        }.toString()
    }

    private fun customerKey(phone: String) = "k" + Integer.toHexString(("kasa:$phone").hashCode())

    private fun ordersJson(): String {
        shop.orders.version
        shop.inventories.version
        shop.products.version
        return JSONObject().apply {
            put("type", "orders")
            put("items", JSONArray().apply {
                shop.orders.all.sortedByDescending { it.id }.forEach { o ->
                    put(JSONObject().apply {
                        put("id", o.id); put("supplier", o.supplier); put("createdAt", o.createdAt); put("createdBy", o.createdBy)
                        put("status", o.status.name); put("statusLabel", o.status.label); put("note", o.note)
                        put("orderedAt", o.orderedAt ?: JSONObject.NULL); put("receivedAt", o.receivedAt ?: JSONObject.NULL)
                        put("lines", JSONArray().apply {
                            o.lines.forEach { l ->
                                val p = shop.products.find(l.code)
                                put(JSONObject().put("code", l.code).put("name", l.name).put("quantity", l.quantity).put("weighed", l.weighed)
                                    .put("emoji", p?.emoji ?: "📦").put("stock", p?.stock ?: 0.0).put("minStock", p?.minStock ?: 0.0))
                            }
                        })
                    })
                }
            })
            put("inventories", JSONArray().apply {
                shop.inventories.all.takeLast(20).reversed().forEach { r ->
                    put(JSONObject().apply {
                        put("id", r.id); put("time", r.time); put("employee", r.employee); put("count", r.lines.size)
                        put("lines", JSONArray().apply {
                            r.lines.forEach { l ->
                                put(JSONObject().put("name", l.name).put("before", formatAmount(l.before, l.weighed))
                                    .put("counted", formatAmount(l.counted, l.weighed))
                                    .put("diff", if (kotlin.math.abs(l.counted - l.before) < 1e-9) "" else
                                        (if (l.counted > l.before) "+" else "−") + formatAmount(kotlin.math.abs(l.counted - l.before), l.weighed)))
                            }
                        })
                    })
                }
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
            put("lockAfterUnknown", s.lockAfterUnknown)
            put("inactivitySeconds", s.inactivitySeconds)
            put("randomCheckEvery", s.randomCheckEvery)
            put("charityEnabled", s.charityEnabled)
            put("charityName", s.charityName)
            put("pointsPerZloty", s.pointsPerZloty)
            put("kioskName", s.kioskName)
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
        fun managerOnly() = listOf(result(false, "Tylko kierownik może to zrobić"))
        fun done(error: String?, ok: String) = listOf(result(error == null, error ?: ok))

        return when (msg.optString("type")) {
            "logout" -> {
                session.token?.let { tokens.remove(it) }
                session.employeeId = null
                session.token = null
                listOf(authFailed)
            }
            // ---- Na żywo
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
            "setSettings" -> setSettings(msg, me, manager)
            // ---- Produkty i magazyn
            "saveProduct" -> {
                if (!manager) return managerOnly()
                val product = runCatching { productFromJson(msg.getJSONObject("product")) }.getOrNull()
                    ?: return listOf(result(false, "Nieprawidłowe dane produktu"))
                val original = msg.optString("originalCode").takeIf { it.isNotBlank() }
                val before = original?.let { shop.products.find(it) }
                val error = shop.products.upsert(product, original)
                if (error != null) return listOf(result(false, error))
                if (original != null && original != product.code) shop.renameImage(original, product.code)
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
                if (!manager) return managerOnly()
                val p = shop.products.find(msg.optString("code")) ?: return listOf(result(false, "Nie ma takiego produktu"))
                shop.products.delete(p.code)
                shop.imageFile(p.code).delete()
                shop.audit.add(me.name, "Usunięto produkt: ${p.name}", "panel")
                listOf(result(true, "Usunięto: ${p.name}"))
            }
            "setImage" -> {
                if (!manager) return managerOnly()
                val data = msg.optString("data")
                val bytes = if (data.isBlank()) null else runCatching { Base64.getDecoder().decode(data.substringAfter("base64,")) }.getOrNull()
                    ?: return listOf(result(false, "Nie udało się odczytać zdjęcia"))
                if (bytes != null && bytes.size > 1_500_000) return listOf(result(false, "Zdjęcie jest za duże"))
                done(shop.setImage(msg.optString("code"), bytes, me), if (bytes == null) "Usunięto zdjęcie" else "Zapisano zdjęcie")
            }
            "importProducts" -> {
                if (!manager) return managerOnly()
                val arr = msg.optJSONArray("products") ?: return listOf(result(false, "Brak produktów do importu"))
                val parsed = (0 until arr.length()).mapNotNull { runCatching { productFromJson(arr.getJSONObject(it)) }.getOrNull() }
                val (added, updated, errors) = shop.products.importMany(parsed)
                shop.audit.add(me.name, "Import produktów z Excela: dodano $added, zmieniono $updated", "panel")
                listOf(result(errors.isEmpty(), "Import: dodano $added, zaktualizowano $updated" +
                    if (errors.isNotEmpty()) ". Pominięto ${errors.size}: " + errors.take(3).joinToString("; ") else ""))
            }
            "delivery" -> done(shop.receiveDelivery(msg.optString("code"), msg.optDouble("amount", 0.0), msg.optString("note"), me), "Przyjęto dostawę")
            "createLabels" -> shop.createShortDateLabels(msg.optString("code"), msg.optInt("percent"), msg.optInt("count"), me).fold(
                onSuccess = { labels ->
                    listOf(
                        result(true, "Utworzono etykiety: ${labels.size}"),
                        JSONObject().put("type", "labelsCreated").put("labels", JSONArray().apply { labels.forEach { put(labelJson(it)) } }).toString(),
                    )
                },
                onFailure = { listOf(result(false, it.message ?: "Błąd")) },
            )
            // ---- Zamówienia
            "createOrders" -> {
                val created = shop.createOrdersFromLowStock(me)
                listOf(result(created.isNotEmpty(), if (created.isEmpty()) "Brak nowych braków do zamówienia" else "Utworzono zamówienia: ${created.size}"))
            }
            "saveOrder" -> {
                val arr = msg.optJSONArray("lines") ?: JSONArray()
                val order = shop.orders.find(msg.optInt("id")) ?: return listOf(result(false, "Nie ma takiego zamówienia"))
                val lines = (0 until arr.length()).mapNotNull { i ->
                    val o = arr.getJSONObject(i)
                    val existing = order.lines.firstOrNull { it.code == o.optString("code") }
                    val p = shop.products.find(o.optString("code"))
                    val name = existing?.name ?: p?.name ?: return@mapNotNull null
                    OrderLine(o.optString("code"), name, o.optDouble("quantity", 0.0), existing?.weighed ?: (p?.isWeighed ?: false))
                }
                done(shop.updateOrder(order.id, lines, msg.optString("note"), me), "Zapisano zamówienie")
            }
            "orderSent" -> done(shop.markOrdered(msg.optInt("id"), me), "Zamówienie oznaczone jako wysłane")
            "receiveOrder" -> done(shop.receiveOrder(msg.optInt("id"), me), "Dostawa przyjęta — stany zaktualizowane")
            "deleteOrder" -> done(shop.deleteOrder(msg.optInt("id"), me), "Usunięto zamówienie")
            // ---- Promocje i lojalność
            "savePromotion" -> {
                if (!manager) return managerOnly()
                val p = runCatching { promotionFromJson(msg.getJSONObject("promotion")) }.getOrNull()
                    ?: return listOf(result(false, "Nieprawidłowe dane promocji"))
                val error = shop.promotions.upsert(p)
                if (error == null) shop.audit.add(me.name, (if (p.id.isBlank()) "Dodano" else "Zmieniono") + " promocję: ${p.name}", "panel")
                done(error, "Zapisano promocję: ${p.name}")
            }
            "togglePromotion" -> {
                if (!manager) return managerOnly()
                val p = shop.promotions.setActive(msg.optString("id"), msg.optBoolean("active"))
                    ?: return listOf(result(false, "Nie ma takiej promocji"))
                shop.audit.add(me.name, (if (p.active) "Włączono" else "Wyłączono") + " promocję: ${p.name}", "panel")
                listOf(result(true, (if (p.active) "Włączono: " else "Wyłączono: ") + p.name))
            }
            "deletePromotion" -> {
                if (!manager) return managerOnly()
                val p = shop.promotions.delete(msg.optString("id")) ?: return listOf(result(false, "Nie ma takiej promocji"))
                shop.audit.add(me.name, "Usunięto promocję: ${p.name}", "panel")
                listOf(result(true, "Usunięto promocję: ${p.name}"))
            }
            "createGiftCard" -> shop.createGiftCard(msg.optInt("amount"), me).fold(
                onSuccess = { g ->
                    listOf(
                        result(true, "Wydano kartę podarunkową nr ${g.number} na ${formatPrice(g.initial)}"),
                        JSONObject().put("type", "giftCardCreated").put("number", g.number).put("code", g.code)
                            .put("amount", formatPrice(g.initial)).toString(),
                    )
                },
                onFailure = { listOf(result(false, it.message ?: "Błąd")) },
            )
            "adjustPoints" -> {
                if (!manager) return managerOnly()
                val c = shop.customers.all.firstOrNull { customerKey(it.phone) == msg.optString("key") }
                    ?: return listOf(result(false, "Nie ma takiego klienta"))
                val delta = msg.optInt("delta")
                shop.customers.adjustPoints(c.phone, delta)
                shop.audit.add(me.name, "Korekta punktów karty ${maskPhone(c.phone)}: ${if (delta > 0) "+" else ""}$delta", "panel")
                listOf(result(true, "Punkty zmienione"))
            }
            // ---- Sprzedaż, zwroty, faktury
            "getSale" -> {
                val sale = shop.sales.find(msg.optInt("number")) ?: return listOf(result(false, "Nie ma paragonu nr ${msg.optInt("number")}"))
                val returned = shop.sales.returnedAmounts(sale.number)
                listOf(JSONObject().apply {
                    put("type", "sale")
                    put("purpose", msg.optString("purpose", "return"))
                    put("number", sale.number)
                    put("time", sale.timestamp)
                    put("demo", sale.demo)
                    put("total", formatPrice(sale.toPay))
                    put("method", sale.method)
                    put("nip", sale.buyerNip ?: "")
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
            "invoice" -> shop.createInvoice(msg.optInt("saleNumber"), msg.optString("nip"), msg.optString("company"), msg.optString("address"), me).fold(
                onSuccess = { inv ->
                    val sale = shop.sales.find(inv.saleNumber)
                    val file = shop.invoiceFile(inv.id)
                    if (sale != null) scope.launch(Dispatchers.IO) { runCatching { InvoicePdf.write(inv, sale, file) } }
                    listOf(
                        result(true, "Wystawiono fakturę ${inv.number}"),
                        JSONObject().put("type", "invoiceCreated").put("id", inv.id).put("number", inv.number).toString(),
                    )
                },
                onFailure = { listOf(result(false, it.message ?: "Nie udało się wystawić faktury")) },
            )
            "report" -> {
                val from = Dates.parseDay(msg.optString("from")) ?: return listOf(result(false, "Wybierz datę początkową"))
                val toDay = Dates.parseDay(msg.optString("to")) ?: from
                val to = Dates.addDays(Dates.startOfDay(toDay), 1)
                val label = if (msg.optString("from") == msg.optString("to")) msg.optString("from")
                else "${msg.optString("from")} – ${msg.optString("to")}"
                val s = shop.sales.summary(Dates.startOfDay(from), to, shop.vouchers.all, shop.ratings.all)
                listOf(JSONObject().put("type", "report").put("from", msg.optString("from")).put("to", msg.optString("to"))
                    .put("summary", summaryJson(s, label)).toString())
            }
            // ---- Pracownicy i dane
            "saveEmployee" -> {
                if (!manager) return managerOnly()
                val role = runCatching { Role.valueOf(msg.optString("role")) }.getOrDefault(Role.Cashier)
                val id = msg.optString("id").takeIf { it.isNotBlank() }
                val error = shop.employees.upsert(id, msg.optString("name"), msg.optString("pin"), role)
                if (error == null) shop.audit.add(me.name, (if (id == null) "Dodano" else "Zmieniono") + " pracownika: ${msg.optString("name")} (${role.label})", "panel")
                done(error, "Zapisano pracownika")
            }
            "deleteEmployee" -> {
                if (!manager) return managerOnly()
                val e = shop.employees.byId(msg.optString("id"))
                val error = shop.employees.delete(msg.optString("id"))
                if (error == null && e != null) {
                    tokens.entries.removeAll { it.value == e.id }
                    shop.audit.add(me.name, "Usunięto pracownika: ${e.name}", "panel")
                }
                done(error, "Usunięto pracownika")
            }
            "clearSales" -> {
                if (!manager) return managerOnly()
                shop.clearHistory()
                shop.audit.add(me.name, "Wyczyszczono historię sprzedaży, zwrotów, bonów, faktur i ocen", "panel")
                listOf(result(true, "Historia wyczyszczona"))
            }
            else -> listOf(result(false, "Nieznane polecenie"))
        }
    }

    private fun setSettings(msg: JSONObject, me: Employee, manager: Boolean): List<String> {
        if (msg.has("demoMode")) vm.setDemoMode(msg.getBoolean("demoMode"), me, "panel")
        if (msg.has("voiceEnabled")) vm.setVoice(msg.getBoolean("voiceEnabled"), me, "panel")
        if (msg.has("outOfOrder")) {
            vm.setOutOfOrder(msg.getBoolean("outOfOrder"), me, "panel", msg.optString("outOfOrderMessage", "").takeIf { msg.has("outOfOrderMessage") })
        }
        val managerKeys = listOf("depositRate", "inactivitySeconds", "randomCheckEvery", "charityEnabled", "charityName",
            "pointsPerZloty", "kioskName", "lockAfterUnknown")
        if (managerKeys.any { msg.has(it) }) {
            if (!manager) return listOf(result(false, "Tylko kierownik może to zmienić"))
            val s = shop.settings.value
            val rate = if (msg.has("depositRate")) msg.optInt("depositRate", -1) else s.depositRate
            val inactivity = if (msg.has("inactivitySeconds")) msg.optInt("inactivitySeconds", -1) else s.inactivitySeconds
            val random = if (msg.has("randomCheckEvery")) msg.optInt("randomCheckEvery", -1) else s.randomCheckEvery
            val points = if (msg.has("pointsPerZloty")) msg.optInt("pointsPerZloty", -1) else s.pointsPerZloty
            val lockAfter = if (msg.has("lockAfterUnknown")) msg.optInt("lockAfterUnknown", -1) else s.lockAfterUnknown
            when {
                rate !in 1..1000 -> return listOf(result(false, "Kaucja: od 0,01 do 10,00 zł"))
                inactivity != 0 && inactivity !in 20..600 -> return listOf(result(false, "Czas bezczynności: 0 (wyłączone) albo 20–600 s"))
                random !in 0..1000 -> return listOf(result(false, "Losowa kontrola: 0 (wyłączona) albo co 1–1000 transakcji"))
                points !in 0..100 -> return listOf(result(false, "Punkty za złotówkę: 0–100"))
                lockAfter !in 1..20 -> return listOf(result(false, "Blokada po nierozpoznanych kodach: 1–20"))
            }
            vm.updateSettings(me, "Zmieniono ustawienia kasy") {
                it.copy(
                    depositRate = rate,
                    inactivitySeconds = inactivity,
                    randomCheckEvery = random,
                    charityEnabled = if (msg.has("charityEnabled")) msg.getBoolean("charityEnabled") else it.charityEnabled,
                    charityName = if (msg.has("charityName")) msg.optString("charityName").trim().ifBlank { it.charityName } else it.charityName,
                    pointsPerZloty = points,
                    kioskName = if (msg.has("kioskName")) msg.optString("kioskName").trim().ifBlank { it.kioskName } else it.kioskName,
                    lockAfterUnknown = lockAfter,
                )
            }
        }
        return listOf(result(true, "Zapisano ustawienia"))
    }

    // ================================================================ Pliki do pobrania i wysyłane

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
            // Zdjęcia produktów (publiczne, jak w sklepie internetowym)
            "img" -> {
                val code = name.removeSuffix(".jpg")
                val file = shop.imageFile(code)
                if (!file.exists()) return null
                Download(file.readBytes(), "image/jpeg", file.name, inline = true)
            }
            "zwrot" -> {
                if (authorized(query["t"]) == null) return null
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
            "faktura" -> {
                if (authorized(query["t"]) == null) return null
                val id = name.removeSuffix(".pdf").toIntOrNull() ?: return null
                val file = shop.invoiceFile(id)
                if (!file.exists()) {
                    val (invoice, sale) = withContext(Dispatchers.Main) {
                        val inv = shop.invoices.find(id)
                        inv to inv?.let { shop.sales.find(it.saleNumber) }
                    }
                    if (invoice == null || sale == null) return null
                    InvoicePdf.write(invoice, sale, file)
                }
                Download(file.readBytes(), "application/pdf", "faktura-$id.pdf", inline = true)
            }
            "backup" -> {
                val who = authorized(query["t"]) ?: return null
                if (who.role != Role.Manager) return null
                val json = withContext(Dispatchers.Main) {
                    shop.audit.add(who.name, "Pobrano kopię zapasową danych", "panel")
                    shop.backupJson()
                }
                Download(json.toByteArray(), "application/json", "kasa-kopia-${Dates.dayKey(System.currentTimeMillis())}.json", inline = false)
            }
            "export" -> {
                if (authorized(query["t"]) == null) return null
                val from = query["from"]?.let(Dates::parseDay)
                val to = query["to"]?.let(Dates::parseDay)?.let { Dates.addDays(it, 1) }
                fun inRange(t: Long) = (from == null || t >= from) && (to == null || t < to)
                val bytes = withContext(Dispatchers.Main) {
                    when {
                        name == "transakcje.csv" -> Exports.transactions(shop.sales.allSales.filter { inRange(it.timestamp) })
                        name == "pozycje.csv" -> Exports.items(shop.sales.allSales.filter { inRange(it.timestamp) })
                        name == "zwroty.csv" -> Exports.returns(shop.sales.allReturns.filter { inRange(it.timestamp) })
                        name == "magazyn.csv" -> Exports.stock(shop.products.all)
                        name == "klienci.csv" -> Exports.customers(shop.customers.all)
                        name.startsWith("zamowienie-") -> name.removePrefix("zamowienie-").removeSuffix(".csv").toIntOrNull()
                            ?.let { shop.orders.find(it) }?.let { Exports.order(it) }
                        else -> null
                    }
                } ?: return null
                Download(bytes, "text/csv; charset=utf-8", name, inline = false)
            }
            else -> null
        }
    }

    override suspend fun upload(path: String, query: Map<String, String>, body: String): String {
        fun reply(ok: Boolean, message: String) = JSONObject().put("ok", ok).put("message", message).toString()
        if (path != "restore") return reply(false, "Nieznana operacja")
        val who = authorized(query["t"]) ?: return reply(false, "Zaloguj się ponownie")
        if (who.role != Role.Manager) return reply(false, "Tylko kierownik może przywrócić kopię")
        return withContext(Dispatchers.Main) {
            vm.resetAll()
            val error = shop.restore(body)
            if (error == null) {
                shop.audit.add(who.name, "Przywrócono kopię zapasową danych", "panel")
                reply(true, "Przywrócono kopię zapasową")
            } else {
                reply(false, error)
            }
        }
    }

    private suspend fun authorized(token: String?): Employee? {
        val id = token?.let { tokens[it] } ?: return null
        return withContext(Dispatchers.Main) { shop.employees.byId(id) }
    }

    companion object {
        const val PORT = 8080
    }
}
