package pl.mostudio.kasa.data

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.cancel
import kotlinx.coroutines.runBlocking
import org.json.JSONObject
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.BufferedInputStream
import java.io.DataInputStream
import java.io.File
import java.net.InetAddress
import java.net.ServerSocket
import java.util.Collections
import java.util.concurrent.Executors
import java.util.Calendar
import kotlin.concurrent.thread
import kotlin.random.Random

/** Gotówka i reszta, tryb dla dzieci, numerki, „Skanuj i kupuj”, ustawienia, powiadomienia i raport do arkusza. */
class ExtrasTest {
    @get:Rule val tmp = TemporaryFolder()
    private lateinit var shop: ShopData
    private var server: ServerSocket? = null

    @Before
    fun setUp() {
        shop = ShopData(tmp.newFolder("kasa"))
    }

    @After
    fun tearDown() {
        server?.close()
    }

    private fun cash(vararg pairs: Pair<Denomination, Int>) = mapOf(*pairs)

    // ------------------------------------------------------------ Gotówka

    @Test
    fun changeUsesBiggestPiecesFirst() {
        val change = Change.make(8763, CashDrawer.FLOAT)!!
        assertEquals(8763, change.cashTotal())
        assertEquals(cash(Denomination.N50 to 1, Denomination.N20 to 1, Denomination.N10 to 1, Denomination.C5 to 1,
            Denomination.C2 to 1, Denomination.C50 to 1, Denomination.C10 to 1, Denomination.C2g to 1, Denomination.C1g to 1), change)
    }

    @Test
    fun changeFindsAnotherWayWhenACoinIsMissing() {
        // 60 gr bez monety 10 gr: zachłannie 50 + ? nie wyjdzie, ale 3 × 20 gr tak.
        val change = Change.make(60, cash(Denomination.C50 to 1, Denomination.C20 to 3))
        assertEquals(cash(Denomination.C20 to 3), change)
        assertNull("nie da się wydać 3 gr z samych dwugroszówek", Change.make(3, cash(Denomination.C2g to 5)))
        assertNull("za mało pieniędzy", Change.make(1000, cash(Denomination.C5 to 1)))
        assertEquals(emptyMap<Denomination, Int>(), Change.make(0, emptyMap()))
    }

    @Test
    fun drawerTakesInsertedCashAndGivesChange() {
        val start = shop.cash.total
        assertEquals(62760, start)
        val inserted = cash(Denomination.N100 to 1)
        val change = shop.cash.changeFor(10000 - 2345, inserted)!!
        shop.cash.settle(inserted, change)
        assertEquals("w kasecie przybyło dokładnie tyle, ile kosztowały zakupy", start + 2345, shop.cash.total)
        assertEquals(1, shop.cash.counts[Denomination.N100])

        val collected = shop.cash.collect()
        assertEquals("wyjęto banknot 100 zł, w kasecie zostało pogotowie", 10000, collected)
        assertEquals(start + 2345 - 10000, shop.cash.total)
        assertTrue("po odbiorze utargu zostaje najwyżej pogotowie", shop.cash.total <= start)
        assertNull(shop.cash.counts[Denomination.N100])
        shop.cash.refill()
        assertEquals(start, shop.cash.total)
        assertEquals("kaseta zapisana w pliku", start, CashDrawer(shop.file("cash.json")).total)
    }

    // ------------------------------------------------------------ Tryb dla dzieci

    private fun line(p: Product, q: Int = 1) = Line(id = System.nanoTime(), product = p, quantity = q)

    @Test
    fun kidsTaskProgress() {
        val milk = shop.products.find("2000000000015")!!
        val yog = shop.products.find("2000000000039")!!
        val bread = shop.products.find("1002")!!
        val bag = shop.products.all.first { it.isBag }
        val dairy = KidsTask(KidsTaskKind.CategoryCount, count = 3, category = milk.category)
        assertEquals(KidsProgress(false, 2, 3), dairy.progress(listOf(line(milk), line(yog), line(bag)), 0, 0))
        assertTrue(dairy.progress(listOf(line(milk, 2), line(yog)), 0, 0).done)

        val budget = KidsTask(KidsTaskKind.Budget, count = 3, max = 1000)
        assertTrue(budget.progress(listOf(line(milk, 3)), 999, 0).done)
        assertFalse("za drogo", budget.progress(listOf(line(milk, 3)), 1001, 0).done)
        assertFalse("torba się nie liczy", budget.progress(listOf(line(milk, 2), line(bag)), 500, 0).done)

        val two = KidsTask(KidsTaskKind.TwoCategories, categories = listOf(milk.category, bread.category))
        assertEquals(KidsProgress(true, 2, 2), two.progress(listOf(line(milk), line(bread)), 0, 0))
        assertTrue(KidsTask(KidsTaskKind.Exact, count = 4).progress(listOf(line(milk, 4)), 0, 0).done)
        assertFalse(KidsTask(KidsTaskKind.Exact, count = 4).progress(listOf(line(milk, 5)), 0, 0).done)
        assertTrue(KidsTask(KidsTaskKind.Range, min = 500, max = 1000).progress(listOf(line(milk)), 1000, 0).done)
        assertTrue(KidsTask(KidsTaskKind.Promo, count = 2).progress(listOf(line(milk)), 0, 2).done)
    }

    @Test
    fun generatedKidsTasksAreDoable() {
        val products = shop.products.all
        val random = Random(7)
        repeat(300) {
            val t = KidsTasks.generate(products, setOf("2000000000039"), random)
            when (t.kind) {
                KidsTaskKind.CategoryCount -> assertTrue(products.count { it.category == t.category && !it.isBag } >= 2)
                KidsTaskKind.Budget -> assertTrue(t.max >= 500 && t.count in 3..4)
                KidsTaskKind.Range -> assertEquals(500, t.max - t.min)
                KidsTaskKind.Categories -> assertTrue(t.count in 3..4)
                KidsTaskKind.Promo -> assertTrue(t.count in 1..2)
                KidsTaskKind.Exact -> assertTrue(t.count in 4..7)
                KidsTaskKind.TwoCategories -> assertEquals(2, t.categories.toSet().size)
            }
        }
    }

    @Test
    fun kidsWalletAndStickers() {
        val kids = shop.kids
        assertEquals(KidsStore.DEFAULT_WALLET, kids.wallet)
        assertFalse("za mało w portfelu", kids.pay(KidsStore.DEFAULT_WALLET + 1))
        assertTrue(kids.pay(1234))
        assertEquals(KidsStore.DEFAULT_WALLET - 1234, kids.wallet)
        val first = kids.currentTask(shop.products.all, emptySet())
        assertEquals("zadanie zostaje, dopóki nie jest wykonane", first, kids.currentTask(shop.products.all, emptySet()))
        assertNull(kids.finishShopping(false, shop.products.all, emptySet(), 1L))
        assertEquals(first, kids.task)
        val sticker = kids.finishShopping(true, shop.products.all, emptySet(), 2L, Random(1))!!
        assertTrue(sticker in KidsTasks.STICKERS)
        assertEquals(1, kids.tasksDone)
        assertEquals(2, kids.tasksTried)
        val reloaded = KidsStore(shop.file("kids.json"))
        assertEquals(KidsStore.DEFAULT_WALLET - 1234, reloaded.wallet)
        assertEquals(listOf(sticker), reloaded.stickers.map { it.emoji })
        assertEquals(kids.task, reloaded.task)
        // Kolejne naklejki najpierw te, których jeszcze nie ma w albumie
        repeat(KidsTasks.STICKERS.size - 1) { kids.finishShopping(true, shop.products.all, emptySet(), 3L) }
        assertEquals(KidsTasks.STICKERS.toSet(), kids.stickers.map { it.emoji }.toSet())
    }

    // ------------------------------------------------------------ Numerki

    @Test
    fun queueNumbersRestartEveryDay() {
        val day1 = Calendar.getInstance().apply { set(2026, Calendar.DECEMBER, 14, 10, 0) }.timeInMillis
        val q = shop.queue
        assertEquals("A001", q.take(day1).label("A"))
        q.take(day1 + 1000)
        q.take(day1 + 2000)
        assertEquals(2, q.ahead(3))
        val called = q.callNext(2, day1 + 5000)!!
        assertEquals(1, called.number)
        assertEquals(2, called.counter)
        assertEquals(1, q.lastCalled!!.number)
        assertEquals(listOf(2, 3), q.waiting.map { it.number })
        assertEquals(listOf(2, 3), QueueStore(shop.file("queue.json")).waiting.map { it.number })
        val day2 = day1 + 24 * 3600 * 1000L
        assertEquals("nowy dzień — od jedynki", 1, q.take(day2).number)
        assertEquals(1, q.tickets.size)
    }

    // ------------------------------------------------------------ Skanuj i kupuj

    @Test
    fun mobileBasketFromPhone() {
        val now = System.currentTimeMillis()
        val store = shop.mobileBaskets
        assertTrue("pusty koszyk", store.create(emptyList(), shop.products, now).isFailure)
        assertTrue("nieznany kod", store.create(listOf("123" to 1), shop.products, now).isFailure)
        assertTrue("produkt na wagę", store.create(listOf("4053" to 1), shop.products, now).isFailure)
        val basket = store.create(listOf("2000000000015" to 2, "2000000000039" to 1, "2000000000015" to 1), shop.products, now).getOrThrow()
        assertTrue(basket.code.startsWith("25") && basket.code.length == 13)
        assertEquals(Barcodes.ean13(basket.code.take(12)), basket.code)
        assertEquals(listOf("2000000000015" to 3, "2000000000039" to 1), basket.lines)
        assertNotNull(store.find(basket.code, now))
        assertNull("po dobie koszyk wygasa", store.find(basket.code, now + 25 * 3600 * 1000L))
        store.markUsed(basket.code, 7)
        assertNull("opłacony koszyk nie wróci", store.find(basket.code, now))
        assertEquals(7, MobileBasketStore(shop.file("mobile.json")).all.single().usedInSale)
    }

    // ------------------------------------------------------------ Ustawienia

    @Test
    fun settingsRoundTripAndOldFiles() {
        val changed = Settings(storeName = "Sklepik Zosi", storeColor = "purple", expressLimit = 10, kidsMode = true,
            notifyService = "ntfy", ntfyTopic = "kasa-abc", sheetsUrl = "https://script.google.com/x", reportHour = 20, queueEnabled = true)
        assertEquals(changed, settingsFromJson(changed.toJson()))
        val old = settingsFromJson(JSONObject("{\"demoMode\":true,\"kioskName\":\"Kasa 2\"}"))
        assertTrue(old.demoMode)
        assertEquals("Kasa 2", old.kioskName)
        assertEquals(Settings().storeName, old.storeName)
        assertEquals(0, old.expressLimit)
        assertTrue(old.cashEnabled)
    }

    // ------------------------------------------------------------ Powiadomienia i raport

    private data class Hit(val path: String, val body: String)

    /** Malutki serwer HTTP udający Telegrama, ntfy i Google Apps Script (z przekierowaniem jak prawdziwy). */
    private fun fakeInternet(custom: ((path: String, target: String) -> Pair<Int, String>?)? = null): Pair<String, MutableList<Hit>> {
        val hits = Collections.synchronizedList(mutableListOf<Hit>())
        val socket = ServerSocket(0, 50, InetAddress.getByName("127.0.0.1"))
        thread(isDaemon = true) {
            while (!socket.isClosed) {
                val conn = runCatching { socket.accept() }.getOrNull() ?: break
                conn.use { c ->
                    val input = DataInputStream(BufferedInputStream(c.getInputStream()))
                    val head = StringBuilder()
                    while (!head.endsWith("\r\n\r\n")) head.append(input.readByte().toInt().toChar())
                    val lines = head.toString().split("\r\n")
                    val (method, target) = lines[0].split(" ").let { it[0] to it[1] }
                    val length = lines.firstOrNull { it.startsWith("Content-Length:", ignoreCase = true) }
                        ?.substringAfter(":")?.trim()?.toInt() ?: 0
                    val body = ByteArray(length).also { input.readFully(it) }.toString(Charsets.UTF_8)
                    val path = target.substringBefore("?")
                    hits += Hit("$method $path", body)
                    var extra = ""
                    val (code, reply) = custom?.invoke(path, target) ?: when {
                        // Google Apps Script odpowiada przekierowaniem, a wynik jest pod nowym adresem
                        path == "/macros/exec" -> { extra = "Location: /echo\r\n"; 302 to "" }
                        path == "/echo" -> 200 to "{\"ok\":true}"
                path == "/login/exec" -> 200 to "<html><a href=\"https://accounts.google.com/ServiceLogin\">Zaloguj się</a></html>"
                path == "/editor/edit" -> 200 to "<html>Edytor projektu</html>"
                        path.endsWith("/getUpdates") && path.contains("botBAD") -> 401 to "{\"ok\":false}"
                        path.endsWith("/getUpdates") -> 200 to "{\"ok\":true,\"result\":[{\"update_id\":1,\"message\":{\"chat\":{\"id\":111,\"first_name\":\"Stary\"}}},{\"update_id\":2,\"message\":{\"chat\":{\"id\":987654321,\"first_name\":\"Jakub\"}}}]}"
                        else -> 200 to "{\"ok\":true}"
                    }
                    val bytes = reply.toByteArray()
                    val out = c.getOutputStream()
                    out.write("HTTP/1.1 $code X\r\nContent-Type: application/json\r\nContent-Length: ${bytes.size}\r\nConnection: close\r\n$extra\r\n".toByteArray())
                    out.write(bytes)
                    out.flush()
                }
            }
        }
        server = socket
        return "http://127.0.0.1:${socket.localPort}" to hits
    }

    private fun outbox(base: String) = Outbox(shop, CoroutineScope(Dispatchers.Unconfined), Telegram(base), Ntfy(base), Dispatchers.Unconfined)

    @Test
    fun telegramNotificationsAndChatLookup() {
        val (base, hits) = fakeInternet()
        val boss = shop.employees.all.first()
        shop.settings.update { it.copy(notifyService = "telegram", telegramToken = "123:ABC", telegramChatId = "") }
        val out = outbox(base)
        assertFalse("bez czatu nic nie wysyłamy", out.phoneReady)
        var found: Result<Pair<String, String>>? = null
        out.findTelegramChat("123:ABC") { found = it }
        assertEquals("987654321" to "Jakub", found!!.getOrThrow())
        out.findTelegramChat("BAD") { found = it }
        assertTrue(found!!.isFailure)

        shop.settings.update { it.copy(telegramChatId = "987654321") }
        assertTrue(out.phoneReady)
        out.staffCall("Kasa 1: prośba o pomoc")
        out.staffCall("Kasa 1: prośba o pomoc") // druga w ciągu minuty — pomijamy
        val sent = hits.filter { it.path == "POST /bot123:ABC/sendMessage" }
        assertEquals(1, sent.size)
        val msg = JSONObject(sent.single().body)
        assertEquals("987654321", msg.getString("chat_id"))
        assertTrue(msg.getString("text").contains("prośba o pomoc"))
        assertNotNull(boss)
    }

    @Test
    fun lowStockAlertOncePerDay() {
        val (base, hits) = fakeInternet()
        shop.settings.update { it.copy(notifyService = "ntfy", ntfyTopic = "kasa-test") }
        val out = outbox(base)
        val coffee = "2000000000107" // 4 szt., minimum 5
        out.checkLowStock(listOf(coffee, "2000000000015"))
        out.checkLowStock(listOf(coffee))
        val posts = hits.filter { it.path == "POST /" }
        assertEquals(1, posts.size)
        val o = JSONObject(posts.single().body)
        assertEquals("kasa-test", o.getString("topic"))
        assertTrue(o.getString("message").contains("Kawa"))
        assertFalse("mleka jest dość", o.getString("message").contains("Mleko"))
    }

    @Test
    fun dailyReportGoesToSheetsThroughRedirect() {
        val (base, hits) = fakeInternet()
        shop.settings.update { it.copy(sheetsUrl = "$base/macros/exec", reportHour = 21, kioskName = "Kasa 7") }
        val now = System.currentTimeMillis()
        val day = Dates.dayKey(now)
        shop.sales.add(SaleRecord(number = 1, timestamp = now, durationMs = 1000, approvals = emptyList(), items = emptyList(),
            regular = 2500, lineDiscount = 0, coupons = emptyList(), deposits = 0, vouchers = emptyList(), toPay = 2500,
            method = PaymentMethod.Cash.label, loyalty = false, demo = false, vat = emptyList(), receiptKey = "k", cashGiven = 5000, change = 2500))
        val out = outbox(base)
        var outcome: Pair<Boolean, String>? = null
        out.sendReport(day, toSheets = true, toPhone = false) { ok, text -> outcome = ok to text }
        assertTrue(outcome!!.second, outcome!!.first)
        val post = hits.first { it.path == "POST /macros/exec" }
        val o = JSONObject(post.body)
        assertEquals(day, o.getString("date"))
        assertEquals("Kasa 7", o.getString("kiosk"))
        assertEquals(1, o.getInt("transactions"))
        assertEquals(25.0, o.getDouble("revenue"), 0.0)
        assertEquals(25.0, o.getDouble("cash"), 0.0)
        assertTrue("przekierowanie wykonane", hits.any { it.path == "GET /echo" })
        assertTrue(out.lastResult.contains("arkuszu"))

        // Raport wysłany — o 21:30 tego dnia nie wysyła się drugi raz
        val evening = Calendar.getInstance().apply { timeInMillis = now; set(Calendar.HOUR_OF_DAY, 21); set(Calendar.MINUTE, 30) }.timeInMillis
        val before = hits.size
        out.onMinute(evening)
        assertEquals(before, hits.size)
    }

    @Test
    fun sheetsSuccessOnlyWhenOurScriptAnswers() {
        val (base, _) = fakeInternet()
        val out = outbox(base)
        val day = Dates.dayKey(System.currentTimeMillis())
        var outcome: Pair<Boolean, String>? = null
        shop.settings.update { it.copy(sheetsUrl = "$base/login/exec") }
        out.sendReport(day, toSheets = true, toPhone = false) { ok, text -> outcome = ok to text }
        assertFalse(outcome!!.first)
        assertTrue(outcome!!.second, outcome!!.second.contains("Każdy"))
        shop.settings.update { it.copy(sheetsUrl = "$base/editor/edit") }
        out.sendReport(day, toSheets = true, toPhone = false) { ok, text -> outcome = ok to text }
        assertFalse(outcome!!.first)
        assertTrue(outcome!!.second, outcome!!.second.contains("/exec"))
    }

    /** Telegram: przycisk „Zamów towar” pod wiadomością o brakach tworzy i wysyła zamówienia do dostawców. */
    @Test
    fun telegramOrderButton() {
        val chat = "987654321"
        val updates = ArrayDeque(listOf(
            """{"ok":true,"result":[{"update_id":101,"callback_query":{"id":"cb1","data":"order","message":{"chat":{"id":$chat}}}}]}""",
            // Ktoś obcy pisze do bota — kasa go nie słucha
            """{"ok":true,"result":[{"update_id":102,"message":{"chat":{"id":555},"text":"/zamow"}}]}""",
            """{"ok":true,"result":[{"update_id":103,"message":{"chat":{"id":$chat},"text":"/braki"}}]}""",
        ))
        val (base, hits) = fakeInternet { path, target ->
            when {
                // Stara wiadomość sprzed włączenia kasy: pomijana (pobierana tylko jako punkt startu)
                path.endsWith("/getUpdates") && target.contains("offset=-1") ->
                    200 to """{"ok":true,"result":[{"update_id":100,"message":{"chat":{"id":$chat},"text":"/zamow"}}]}"""
                path.endsWith("/getUpdates") -> 200 to (synchronized(updates) { updates.removeFirstOrNull() } ?: """{"ok":true,"result":[]}""")
                else -> null
            }
        }
        shop.settings.update { it.copy(notifyService = "telegram", telegramToken = "123:ABC", telegramChatId = chat) }
        val main = Executors.newSingleThreadExecutor().asCoroutineDispatcher()
        val scope = CoroutineScope(SupervisorJob() + main)
        try {
            val out = Outbox(shop, scope, Telegram(base), Ntfy(base), Dispatchers.IO)
            val actions = TelegramShopActions(shop, todayText = { "dziś" })
            runBlocking(main) { out.ensureBot(actions) }
            fun sent() = synchronized(hits) { hits.filter { it.path.endsWith("/sendMessage") }.map { JSONObject(it.body) } }
            val deadline = System.currentTimeMillis() + 15_000
            while (sent().size < 2 && System.currentTimeMillis() < deadline) Thread.sleep(100)
            Thread.sleep(300)
            val messages = sent()
            assertEquals("odpowiedź na przycisk i na /braki, nic dla obcego ani dla starej wiadomości", 2, messages.size)
            assertTrue(messages[0].getString("text"), messages[0].getString("text").startsWith("✅ Zamówiono towar"))
            assertTrue(messages[0].getString("text").contains("Kawa"))
            assertTrue(messages.all { it.getString("chat_id") == chat })
            val orders = runBlocking(main) { shop.orders.all.toList() }
            assertEquals(2, orders.size)
            assertTrue("zamówienia od razu wysłane do dostawców", orders.all { it.status == OrderStatus.Ordered })
            assertTrue(synchronized(hits) { hits.any { it.path.endsWith("/answerCallbackQuery") && it.body.contains("cb1") } })
            val braki = messages[1]
            assertTrue(braki.getString("text").contains("już zamówione"))
            assertFalse("wszystko zamówione — bez przycisku", braki.has("reply_markup"))
        } finally {
            scope.cancel()
            main.close()
        }
    }

    @Test
    fun lowStockMessageHasOrderButton() {
        val (base, hits) = fakeInternet()
        shop.settings.update { it.copy(notifyService = "telegram", telegramToken = "123:ABC", telegramChatId = "987654321") }
        outbox(base).checkLowStock(listOf("2000000000107"))
        val msg = JSONObject(hits.single { it.path.endsWith("/sendMessage") }.body)
        val buttons = msg.getJSONObject("reply_markup").getJSONArray("inline_keyboard").getJSONArray(0)
        assertEquals("order", buttons.getJSONObject(0).getString("callback_data"))
    }

    @Test
    fun reportMessageIsReadable() {
        val r = DailyReport("2026-12-14", "Sklepik", "Kasa 1", shop.sales.summary(0, Long.MAX_VALUE, emptyList(), emptyList()))
        assertTrue(r.message().contains("14.12.2026"))
        assertTrue(r.message().contains("bez sprzedaży"))
        assertEquals(0, r.toJson().getInt("transactions"))
        assertTrue(File(shop.file("x").parentFile, "products.json").exists())
    }
}
