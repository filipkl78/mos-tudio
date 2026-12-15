package pl.mostudio.kasa.server

import android.os.StatFs
import org.json.JSONArray
import org.json.JSONObject
import pl.mostudio.kasa.data.Analytics
import pl.mostudio.kasa.data.AutoBackup
import pl.mostudio.kasa.data.CashierMath
import pl.mostudio.kasa.data.Dates
import pl.mostudio.kasa.data.Employee
import pl.mostudio.kasa.data.Opt
import pl.mostudio.kasa.data.ShopData
import pl.mostudio.kasa.data.Warehouse
import pl.mostudio.kasa.data.formatAmount
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.data.grosze
import pl.mostudio.kasa.data.maskPhone
import pl.mostudio.kasa.data.num
import pl.mostudio.kasa.data.on
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.PaymentState
import pl.mostudio.kasa.ui.Screen
import pl.mostudio.kasa.ui.screens.detail
import pl.mostudio.kasa.ui.theme.BrandColor
import androidx.compose.ui.graphics.toArgb
import kotlin.math.roundToInt

/**
 * Nowe funkcje panelu: biuro (notatki, zadania, cel dnia, diagnostyka, kopie, podgląd ekranu), analizy,
 * magazyn (daty ważności, straty, karta magazynowa, plan cen), kupony i loteria, wyświetlacz klienta, płatność QR
 * i listy zakupów z telefonu. Wszystko w głównym wątku.
 */
class OfficeBridge(private val vm: KasaViewModel, private val shop: ShopData) {

    private fun result(ok: Boolean, message: String) =
        JSONObject().put("type", "result").put("ok", ok).put("message", message).toString()

    private fun customerKey(phone: String) = "k" + Integer.toHexString(("kasa:$phone").hashCode())

    // ================================================================ Wiadomość „office” do paneli

    fun officeJson(): String {
        shop.notes.version; shop.tasks.version; shop.batches.version; shop.writeOffs.version; shop.scheduledPrices.version
        shop.issuedCoupons.version; shop.lottery.version; shop.parked.version; shop.shifts.version; shop.cashMoves.version
        shop.products.version; shop.sales.version; shop.schedule.version; shop.suppliers.version
        vm.minuteTick
        val s = shop.settings.value
        val now = System.currentTimeMillis()
        val today = Dates.dayKey(now)
        val from = Dates.startOfDay(now)
        val revenue = shop.sales.allSales.filter { it.timestamp >= from && !it.demo && !it.training }.sumOf { it.toPay }
        val name = { code: String -> shop.products.find(code)?.name ?: code }
        return JSONObject().apply {
            put("type", "office")
            put("goal", JSONObject().put("goal", s.grosze(Opt.DailyGoal)).put("revenue", revenue)
                .put("goalText", formatPrice(s.grosze(Opt.DailyGoal))).put("revenueText", formatPrice(revenue)))
            put("notes", JSONArray().apply {
                shop.notes.all.takeLast(60).reversed().forEach { put(JSONObject().put("id", it.id).put("time", it.time).put("who", it.who).put("text", it.text)) }
            })
            put("tasks", JSONArray().apply {
                shop.tasks.all.sortedWith(compareBy({ it.done }, { -it.createdAt })).forEach {
                    put(JSONObject().put("id", it.id).put("text", it.text).put("createdAt", it.createdAt).put("createdBy", it.createdBy)
                        .put("done", it.done).put("doneBy", it.doneBy).put("doneAt", it.doneAt ?: JSONObject.NULL).put("auto", it.auto.isNotEmpty()))
                }
            })
            val expiring = Warehouse.expiring(shop.batches.all, shop.products.all, today, maxOf(7, s.num(Opt.ExpiryDays)))
            put("expiring", JSONArray().apply {
                expiring.forEach { e ->
                    put(JSONObject().put("id", e.batch.id).put("code", e.batch.code).put("name", name(e.batch.code)).put("expiry", e.batch.expiry)
                        .put("daysLeft", e.daysLeft).put("left", e.left))
                }
            })
            put("writeOffs", JSONArray().apply {
                shop.writeOffs.all.takeLast(60).reversed().forEach { w ->
                    put(JSONObject().put("id", w.id).put("time", w.time).put("name", w.name).put("amount", formatAmount(w.amount, w.weighed))
                        .put("reason", w.reason).put("value", formatPrice(w.value)).put("who", w.who))
                }
            })
            put("scheduled", JSONArray().apply {
                shop.scheduledPrices.all.filter { !it.applied }.sortedBy { it.day }.forEach { sp ->
                    put(JSONObject().put("id", sp.id).put("code", sp.code).put("name", name(sp.code)).put("price", formatPrice(sp.price)).put("day", sp.day)
                        .put("current", shop.products.find(sp.code)?.let { formatPrice(it.price) } ?: ""))
                }
            })
            put("coupons", JSONArray().apply {
                shop.issuedCoupons.all.takeLast(80).reversed().forEach { c ->
                    put(JSONObject().put("code", c.code).put("name", c.name).put("source", c.source).put("phone", c.phone?.let(::maskPhone) ?: "")
                        .put("validTo", c.validTo ?: "").put("uses", c.uses).put("maxUses", c.maxUses).put("active", c.active)
                        .put("problem", c.problem(now, c.phone) ?: ""))
                }
            })
            put("lottery", JSONArray().apply {
                shop.lottery.all.reversed().forEach { d ->
                    put(JSONObject().put("id", d.id).put("time", d.time).put("from", d.from).put("to", d.to).put("sale", d.saleNumber)
                        .put("ticket", d.ticket).put("who", d.who).put("tickets", d.tickets))
                }
            })
            put("parked", JSONArray().apply {
                shop.parked.all.forEach { r -> put(JSONObject().put("id", r.id).put("time", r.time).put("cashier", r.cashier).put("total", formatPrice(r.total)).put("note", r.note)) }
            })
            put("shifts", JSONArray().apply {
                shop.shifts.all.takeLast(20).reversed().forEach { sh ->
                    put(JSONObject().put("id", sh.id).put("cashier", sh.cashier).put("openedAt", sh.openedAt).put("closedAt", sh.closedAt ?: JSONObject.NULL)
                        .put("expected", formatPrice(sh.expected)).put("counted", formatPrice(sh.counted)).put("difference", sh.difference)
                        .put("differenceText", formatPrice(sh.difference)))
                }
            })
            put("cashMoves", JSONArray().apply {
                shop.cashMoves.all.takeLast(30).reversed().forEach { m ->
                    put(JSONObject().put("time", m.time).put("in", m.payIn).put("amount", formatPrice(m.amount)).put("reason", m.reason).put("who", m.who))
                }
            })
            put("schedule", JSONArray().apply {
                val week = Dates.dayKey(Dates.addDays(now, -1))
                shop.schedule.all.filter { it.day >= week }.sortedWith(compareBy({ it.day }, { it.from })).forEach {
                    put(JSONObject().put("id", it.id).put("employee", it.employee).put("day", it.day).put("from", it.from).put("to", it.to)
                        .put("note", it.note))
                }
            })
            put("employees", JSONArray(shop.employees.all.map { it.name }))
            put("suppliers", JSONArray().apply {
                val names = (shop.products.all.map { it.supplier } + shop.suppliers.all.map { it.name }).filter { it.isNotBlank() }
                    .distinctBy { it.lowercase() }.sorted()
                names.forEach { n ->
                    val sup = shop.suppliers.find(n)
                    val products = shop.products.all.filter { it.supplier.equals(n, ignoreCase = true) }
                    put(JSONObject().put("name", n).put("phone", sup?.phone.orEmpty()).put("email", sup?.email.orEmpty())
                        .put("note", sup?.note.orEmpty()).put("products", products.size)
                        .put("low", products.count { it.minStock > 0 && it.stock <= it.minStock }))
                }
            })
            put("birthdays", JSONArray().apply {
                val days = (0..7).map { java.text.SimpleDateFormat("MM-dd", java.util.Locale.ROOT).format(java.util.Date(Dates.addDays(now, it))) }
                shop.customers.all.filter { it.birthday in days }.sortedBy { days.indexOf(it.birthday) }.forEach {
                    put(JSONObject().put("phone", maskPhone(it.phone)).put("birthday", it.birthday).put("inDays", days.indexOf(it.birthday))
                        .put("visits", it.visits))
                }
            })
            put("diagnostics", diagnostics())
            put("backups", JSONArray().apply {
                AutoBackup.list(shop.backupsDir).forEach { f -> put(JSONObject().put("name", f.name).put("size", f.length())) }
            })
        }.toString()
    }

    private fun diagnostics(): JSONObject {
        val app = vm.getApplication<android.app.Application>()
        val dir = app.filesDir
        val stat = runCatching { StatFs(dir.path) }.getOrNull()
        val version = runCatching { app.packageManager.getPackageInfo(app.packageName, 0).versionName }.getOrNull() ?: "?"
        return JSONObject().apply {
            put("battery", vm.battery ?: JSONObject.NULL)
            put("charging", vm.charging)
            put("freeMb", stat?.let { it.availableBytes / 1_048_576 } ?: JSONObject.NULL)
            put("totalMb", stat?.let { it.totalBytes / 1_048_576 } ?: JSONObject.NULL)
            put("version", version)
            put("android", android.os.Build.VERSION.RELEASE)
            put("device", android.os.Build.MANUFACTURER + " " + android.os.Build.MODEL)
            put("address", vm.panelAddress ?: "")
            put("files", JSONArray().apply {
                (dir.listFiles()?.filter { it.isFile }?.sortedByDescending { it.length() } ?: emptyList()).take(30).forEach {
                    put(JSONObject().put("name", it.name).put("size", it.length()))
                }
            })
            put("crashes", JSONArray().apply {
                shop.crashLog.entries().takeLast(10).reversed().forEach { put(JSONObject().put("time", it.time).put("text", it.text)) }
            })
            put("products", shop.products.all.size)
            put("sales", shop.sales.allSales.size)
            put("customers", shop.customers.all.size)
        }
    }

    // ================================================================ Analizy (na żądanie)

    private fun analyticsJson(from: Long, to: Long): String {
        val sales = shop.sales.allSales
        val products = shop.products.all
        val now = System.currentTimeMillis()
        val w = Analytics.weekCompare(sales, now)
        fun kpi(k: Analytics.Kpi) = JSONObject().put("revenue", formatPrice(k.revenue)).put("revenueValue", k.revenue).put("count", k.count)
            .put("avg", formatPrice(k.avgBasket)).put("items", "%.1f".format(java.util.Locale.ROOT, k.itemsPerBasket).replace('.', ','))
        fun pct(v: Double?) = v?.let { (if (it >= 0) "+" else "") + "%.0f%%".format(java.util.Locale.ROOT, it) } ?: "—"
        return JSONObject().apply {
            put("type", "analytics")
            put("week", JSONObject().put("days", w.days).put("now", kpi(w.thisWeek)).put("before", kpi(w.lastWeek))
                .put("revenueChange", pct(w.revenueChange)).put("countChange", pct(w.countChange)).put("avgChange", pct(w.avgChange)))
            put("heatmap", JSONArray().apply { Analytics.heatmap(sales, now).forEach { put(JSONArray(it)) } })
            put("categories", JSONArray().apply {
                Analytics.byCategory(sales, products, from, to).forEach {
                    put(JSONObject().put("category", it.category).put("revenue", formatPrice(it.revenue)).put("revenueValue", it.revenue)
                        .put("share", it.share.roundToInt()))
                }
            })
            put("basket", JSONArray().apply {
                Analytics.basketTrend(sales, now, 30).forEach {
                    put(JSONObject().put("day", it.day).put("count", it.count).put("avg", it.avgBasket).put("items", it.itemsPerBasket))
                }
            })
            put("margin", JSONArray().apply {
                Analytics.margin(sales, products, from, to).take(40).forEach {
                    put(JSONObject().put("name", it.name).put("revenue", formatPrice(it.revenue)).put("cost", it.cost?.let(::formatPrice) ?: "—")
                        .put("margin", it.margin?.let(::formatPrice) ?: "—").put("percent", it.percent?.let { p -> "%.0f%%".format(java.util.Locale.ROOT, p) } ?: "—"))
                }
            })
            put("cashiers", JSONArray().apply {
                Analytics.cashiers(sales, from, to).forEach {
                    put(JSONObject().put("name", it.name).put("receipts", it.receipts).put("revenue", formatPrice(it.revenue))
                        .put("avgTime", pl.mostudio.kasa.data.formatDuration(it.avgDurationMs)).put("voids", it.voids)
                        .put("perMinute", "%.1f".format(java.util.Locale.ROOT, it.itemsPerMinute).replace('.', ',')))
                }
            })
            put("losses", JSONArray().apply {
                Analytics.losses(shop.writeOffs.all, from, to).forEach { put(JSONObject().put("reason", it.reason).put("count", it.count).put("value", formatPrice(it.value))) }
            })
            put("abc", JSONArray().apply {
                Analytics.abc(sales, from, to).take(60).forEach {
                    put(JSONObject().put("name", it.name).put("revenue", formatPrice(it.revenue)).put("share", "%.1f%%".format(java.util.Locale.ROOT, it.share))
                        .put("cumulative", it.cumulative.roundToInt()).put("klass", it.klass.toString()))
                }
            })
            put("slow", JSONArray().apply {
                Analytics.slowMovers(sales, products, now, 14).take(40).forEach {
                    put(JSONObject().put("name", it.name).put("stock", formatAmount(it.stock, it.weighed)).put("lastSale", it.lastSale ?: JSONObject.NULL))
                }
            })
            put("forecast", JSONArray().apply {
                Analytics.forecast(sales, products, now, 14).take(40).forEach {
                    put(JSONObject().put("name", it.name).put("stock", formatAmount(it.stock, it.weighed))
                        .put("perDay", "%.1f".format(java.util.Locale.ROOT, it.perDay).replace('.', ','))
                        .put("daysLeft", if (it.daysLeft > 999) 999 else it.daysLeft.roundToInt()))
                }
            })
        }.toString()
    }

    // ================================================================ Polecenia z panelu

    /** Obsługuje nowe polecenia. Zwraca null, gdy to nie jest polecenie biura. */
    fun handle(type: String, msg: JSONObject, me: Employee, manager: Boolean): List<String>? {
        fun managerOnly() = listOf(result(false, "Tylko kierownik może to zrobić"))
        fun done(error: String?, ok: String) = listOf(result(error == null, error ?: ok))
        val now = System.currentTimeMillis()
        return when (type) {
            "cleanScreen" -> { vm.startCleaning(me.name); listOf(result(true, "Kasa w trybie czyszczenia ekranu")) }
            "screenMessage" -> listOf(result(true, vm.showPanelMessage(msg.optString("text"), msg.optInt("seconds", 30), me)))
            "scheduleAdd" -> {
                if (!manager) return managerOnly()
                done(shop.schedule.add(msg.optString("employee"), msg.optString("day"), msg.optString("from"), msg.optString("to"), msg.optString("note")),
                    "Dodano zmianę w grafiku")
            }
            "scheduleDelete" -> {
                if (!manager) return managerOnly()
                done(if (shop.schedule.delete(msg.optInt("id"))) null else "Nie ma takiej zmiany", "Usunięto zmianę")
            }
            "supplierSave" -> {
                if (!manager) return managerOnly()
                done(shop.suppliers.save(pl.mostudio.kasa.data.Supplier(msg.optString("name"), msg.optString("phone"), msg.optString("email"),
                    msg.optString("note"))), "Zapisano dostawcę")
            }
            "supplierDelete" -> {
                if (!manager) return managerOnly()
                done(if (shop.suppliers.delete(msg.optString("name"))) null else "Nie ma takiego dostawcy", "Usunięto dane dostawcy")
            }
            "noteAdd" -> done(shop.notes.add(msg.optString("text"), me.name, now), "Dodano notatkę")
            "noteDelete" -> done(if (shop.notes.delete(msg.optInt("id"))) null else "Nie ma takiej notatki", "Usunięto notatkę")
            "taskAdd" -> done(shop.tasks.add(msg.optString("text"), me.name, now), "Dodano zadanie")
            "taskDone" -> done(if (shop.tasks.setDone(msg.optInt("id"), msg.optBoolean("done", true), me.name, now)) null else "Nie ma takiego zadania",
                if (msg.optBoolean("done", true)) "Zadanie zrobione" else "Zadanie znów do zrobienia")
            "taskDelete" -> done(if (shop.tasks.delete(msg.optInt("id"))) null else "Nie ma takiego zadania", "Usunięto zadanie")
            "tasksAuto" -> {
                val days = shop.settings.value.num(Opt.ExpiryDays)
                val n = shop.tasks.autoGenerate(shop.products.all, Warehouse.expiring(shop.batches.all, shop.products.all, Dates.dayKey(now), maxOf(days, 1)), now)
                listOf(result(true, if (n == 0) "Nie ma nowych zadań" else "Dodano zadań: $n"))
            }
            "writeOff" -> shop.writeOff(msg.optString("code"), msg.optDouble("amount", 0.0), msg.optString("reason"), me).fold(
                onSuccess = { listOf(result(true, "Odpisano: ${it.name} ${formatAmount(it.amount, it.weighed)} (${formatPrice(it.value)})")) },
                onFailure = { listOf(result(false, it.message ?: "Błąd")) },
            )
            "schedulePrice" -> {
                if (!manager) return managerOnly()
                val p = shop.products.find(msg.optString("code")) ?: return listOf(result(false, "Nie ma takiego produktu"))
                val price = msg.optInt("price", -1)
                val day = msg.optString("day")
                when {
                    price !in 1..10_000_000 -> listOf(result(false, "Podaj nową cenę"))
                    Dates.parseDay(day) == null -> listOf(result(false, "Wybierz dzień"))
                    else -> {
                        shop.scheduledPrices.add(p.code, price, day, me.name)
                        shop.audit.add(me.name, "Zaplanowano cenę ${p.name}: ${formatPrice(price)} od $day", "panel")
                        if (day <= Dates.dayKey(now)) shop.applyScheduledPrices(now)
                        listOf(result(true, "Zaplanowano: ${p.name} ${formatPrice(price)} od $day"))
                    }
                }
            }
            "scheduleDelete" -> if (!manager) managerOnly() else done(if (shop.scheduledPrices.delete(msg.optInt("id"))) null else "Nie można usunąć", "Usunięto plan zmiany ceny")
            "bulkPrice" -> {
                if (!manager) return managerOnly()
                shop.bulkPrice(msg.optString("category"), msg.optInt("percent"), msg.optBoolean("nines", true), me).fold(
                    onSuccess = { listOf(result(true, "Zmieniono ceny: $it produktów")) },
                    onFailure = { listOf(result(false, it.message ?: "Błąd")) },
                )
            }
            "duplicateProduct" -> {
                if (!manager) return managerOnly()
                shop.duplicateProduct(msg.optString("code"), msg.optString("newCode"), me).fold(
                    onSuccess = { listOf(result(true, "Utworzono kopię: ${it.name}"), JSONObject().put("type", "productCopied").put("code", it.code).toString()) },
                    onFailure = { listOf(result(false, it.message ?: "Błąd")) },
                )
            }
            "stockCard" -> {
                val p = shop.products.find(msg.optString("code")) ?: return listOf(result(false, "Nie ma takiego produktu"))
                val moves = Warehouse.stockCard(p.code, shop.moves.all, shop.sales.allSales, shop.sales.allReturns)
                listOf(JSONObject().apply {
                    put("type", "stockCard"); put("code", p.code); put("name", p.name); put("stock", formatAmount(p.stock, p.isWeighed))
                    put("moves", JSONArray().apply {
                        moves.forEach { m ->
                            put(JSONObject().put("time", m.time).put("kind", m.kind).put("delta", (if (m.delta > 0) "+" else "−") + formatAmount(kotlin.math.abs(m.delta), p.isWeighed))
                                .put("note", m.note).put("who", m.who))
                        }
                    })
                    put("prices", JSONArray().apply {
                        shop.priceLog.all.filter { it.code == p.code }.reversed().forEach { c ->
                            put(JSONObject().put("time", c.time).put("old", formatPrice(c.oldPrice)).put("new", formatPrice(c.newPrice)).put("who", c.who).put("source", c.source))
                        }
                    })
                }.toString())
            }
            "promoCodeAdd" -> {
                if (!manager) return managerOnly()
                val validTo = msg.optString("validTo").takeIf { it.isNotBlank() }
                val error = shop.issuedCoupons.addPromoCode(msg.optString("code"), msg.optString("name"), msg.optInt("percent"), msg.optInt("amount"),
                    msg.optInt("minBasket"), validTo, msg.optInt("maxUses"), now, me.name)
                if (error == null) shop.audit.add(me.name, "Dodano kod rabatowy ${msg.optString("code").uppercase()}", "panel")
                done(error, "Dodano kod rabatowy")
            }
            "namedCoupon" -> {
                if (!manager) return managerOnly()
                val c = shop.customers.all.firstOrNull { customerKey(it.phone) == msg.optString("key") } ?: return listOf(result(false, "Nie ma takiego klienta"))
                val percent = msg.optInt("percent")
                val amount = msg.optInt("amount")
                if (percent !in 0..90 || (percent == 0 && amount <= 0)) return listOf(result(false, "Podaj rabat w % albo kwotę"))
                val name = msg.optString("name").trim().ifBlank { if (percent > 0) "Rabat −$percent% dla Ciebie" else "−${formatPrice(amount)} dla Ciebie" }
                shop.issuedCoupons.issue(name, percent, if (percent > 0) 0 else amount, msg.optInt("minBasket"), "named", now, me.name,
                    phone = c.phone, validDays = msg.optInt("days", 30).coerceIn(1, 365))
                shop.audit.add(me.name, "Kupon imienny dla karty ${maskPhone(c.phone)}: $name", "panel")
                listOf(result(true, "Kupon czeka na klienta w „Moja karta”"))
            }
            "couponToggle" -> if (!manager) managerOnly() else done(if (shop.issuedCoupons.setActive(msg.optString("code"), msg.optBoolean("active"))) null else "Nie ma takiego kuponu",
                if (msg.optBoolean("active")) "Kupon włączony" else "Kupon wyłączony")
            "couponDelete" -> if (!manager) managerOnly() else done(if (shop.issuedCoupons.delete(msg.optString("code"))) null else "Nie ma takiego kuponu", "Usunięto kupon")
            "lotteryDraw" -> {
                if (!manager) return managerOnly()
                shop.lottery.draw(shop.sales.allSales, msg.optString("from"), msg.optString("to"), me.name, now).fold(
                    onSuccess = { d ->
                        shop.audit.add(me.name, "Losowanie loterii paragonowej: wygrał los nr ${d.ticket} (paragon ${d.saleNumber})", "panel")
                        listOf(result(true, "Wygrywa los nr ${d.ticket} (paragon nr ${d.saleNumber}) — spośród ${d.tickets}"))
                    },
                    onFailure = { listOf(result(false, it.message ?: "Błąd")) },
                )
            }
            "analytics" -> {
                val from = Dates.parseDay(msg.optString("from")) ?: Analytics.monthStart(now)
                val to = Dates.addDays(Dates.startOfDay(Dates.parseDay(msg.optString("to")) ?: now), 1)
                listOf(analyticsJson(Dates.startOfDay(from), to))
            }
            "clearCrashLog" -> if (!manager) managerOnly() else { shop.crashLog.clear(); listOf(result(true, "Wyczyszczono dziennik błędów")) }
            "runBackup" -> {
                if (!manager) return managerOnly()
                val day = Dates.dayKey(now) + "-" + Dates.time(now).replace(":", "")
                AutoBackup.run(shop.backupsDir, day) { shop.backupJson() }
                listOf(result(true, "Zapisano kopię na tablecie"))
            }
            "previewOn" -> { vm.previewWantedAt = now; emptyList() }
            else -> null
        }
    }

    // ================================================================ Publiczne API: wyświetlacz klienta, płatność QR, listy

    fun api(method: String, name: String, query: Map<String, String>, body: ByteArray): ApiReply? {
        fun ok(o: JSONObject) = ApiReply(200, o.put("ok", true).toString(), cors = true)
        fun fail(status: Int, message: String) = ApiReply(status, JSONObject().put("ok", false).put("message", message).toString())
        val s = shop.settings.value
        return when (name) {
            "ekran" -> {
                if (!s.on(Opt.CustomerDisplay)) return fail(403, "Wyświetlacz klienta jest wyłączony")
                val t = vm.totals
                val ctx = vm.priceContext
                val brand = BrandColor.of(s.storeColor)
                ok(JSONObject().apply {
                    put("store", s.storeName); put("kiosk", s.kioskName)
                    put("color", "#%06X".format(brand.main.toArgb() and 0xFFFFFF))
                    put("screen", vm.screen.name); put("lang", vm.lang.name)
                    put("cashier", vm.cashier?.let { CashierMath.shortName(it.name) } ?: "")
                    put("lines", JSONArray().apply {
                        vm.lines.forEach { l ->
                            put(JSONObject().put("name", l.product.name).put("detail", l.detail()).put("total", formatPrice(ctx.total(l)))
                                .put("discount", ctx.discounts(l).sumOf { it.second }.takeIf { it > 0 }?.let { formatPrice(-it) } ?: ""))
                        }
                    })
                    put("count", vm.count)
                    put("discount", if (t.discount > 0) formatPrice(-t.discount) else "")
                    put("toPay", formatPrice(t.toPay))
                    put("paying", vm.screen == Screen.Payment)
                    put("message", vm.panelMessage ?: "")
                    vm.completed?.takeIf { vm.screen == Screen.Finished }?.let { r ->
                        put("finished", JSONObject().put("number", r.number).put("total", formatPrice(r.toPay)).put("change", if (r.change > 0) formatPrice(r.change) else "")
                            .put("receipt", vm.receiptUrl(r) ?: ""))
                    }
                })
            }
            "platnosc" -> {
                val token = if (method == "POST") runCatching { JSONObject(String(body)).optString("t") }.getOrDefault("") else query["t"].orEmpty()
                val amount = vm.qrAmount(token) ?: return fail(404, "Ta płatność jest już nieaktualna — wróć do kasy")
                if (method == "POST") {
                    if (!vm.approveQr(token)) return fail(409, "Nie udało się — spróbuj jeszcze raz")
                    ok(JSONObject().put("paid", true).put("amount", formatPrice(amount)))
                } else {
                    ok(JSONObject().put("amount", formatPrice(amount)).put("store", s.storeName).put("kiosk", s.kioskName)
                        .put("waiting", vm.paymentState == PaymentState.WaitingForQr))
                }
            }
            "lista" -> {
                if (!s.on(Opt.ShoppingLists)) return fail(403, "Listy zakupów są wyłączone w tym sklepie")
                if (method != "POST") return fail(405, "Wyślij listę metodą POST")
                val arr = runCatching { JSONObject(String(body)).getJSONArray("lines") }.getOrNull() ?: return fail(400, "Pusta lista")
                val lines = (0 until arr.length()).map { arr.getJSONObject(it).let { o -> o.optString("code") to o.optInt("q", 1) } }
                shop.shoppingLists.create(lines, shop.products.all, System.currentTimeMillis()).fold(
                    onSuccess = { ok(JSONObject().put("code", it.code).put("items", it.items.size)) },
                    onFailure = { fail(400, it.message ?: "Błąd") },
                )
            }
            else -> null
        }
    }

    /** Pliki: podgląd ekranu kasy i kopie zapasowe z tabletu (tylko po zalogowaniu). */
    fun download(kind: String, name: String): Download? = when (kind) {
        "podglad" -> {
            vm.previewWantedAt = System.currentTimeMillis()
            vm.screenJpeg?.let { Download(it, "image/jpeg", "ekran.jpg", inline = true) }
        }
        "kopia" -> AutoBackup.list(shop.backupsDir).firstOrNull { it.name == name }?.let { Download(it.readBytes(), "application/json", it.name, inline = false) }
        else -> null
    }
}
