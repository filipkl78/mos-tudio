package pl.mostudio.kasa.data

import org.json.JSONObject
import java.io.File
import java.util.Base64
import kotlin.math.abs
import kotlin.math.ceil
import kotlin.math.roundToInt

/** Wszystkie dane sklepu zapisane na tablecie. Używane tylko z głównego wątku. */
class ShopData(private val dir: File) {
    val products = ProductStore(File(dir, "products.json"))
    val vouchers = VoucherStore(File(dir, "vouchers.json"))
    val employees = EmployeeStore(File(dir, "employees.json"))
    val settings = SettingsStore(File(dir, "settings.json"))
    val audit = AuditLog(File(dir, "audit.jsonl"))
    val sales = SalesStore(dir)
    val promotions = PromotionStore(File(dir, "promotions.json"))
    val customers = CustomerStore(File(dir, "customers.json"))
    val giftCards = GiftCardStore(File(dir, "giftcards.json"))
    val labels = LabelStore(File(dir, "labels.json"))
    val orders = OrderStore(File(dir, "orders.json"))
    val inventories = InventoryStore(File(dir, "inventories.json"))
    val invoices = InvoiceStore(File(dir, "invoices.json"))
    val ratings = RatingStore(File(dir, "ratings.json"))
    val cash = CashDrawer(File(dir, "cash.json"))
    val kids = KidsStore(File(dir, "kids.json"))
    val queue = QueueStore(File(dir, "queue.json"))
    val mobileBaskets = MobileBasketStore(File(dir, "mobile.json"))
    val produce = ProduceStore(File(dir, "produce.json"))

    // ---- Nowe funkcje: kupony z kasy, loteria, magazyn, biuro, kasa pracownika, listy zakupów
    val issuedCoupons = CouponStore(File(dir, "coupons.json"))
    val lottery = LotteryStore(File(dir, "lottery.json"))
    val batches = BatchStore(File(dir, "batches.json"))
    val moves = StockMoveLog(File(dir, "moves.jsonl"))
    val priceLog = PriceLog(File(dir, "prices.jsonl"))
    val writeOffs = WriteOffStore(File(dir, "writeoffs.json"))
    val scheduledPrices = ScheduledPriceStore(File(dir, "scheduled-prices.json"))
    val notes = NoteStore(File(dir, "notes.json"))
    val tasks = TaskStore(File(dir, "tasks.json"))
    val parked = ParkedStore(File(dir, "parked.json"))
    val cashMoves = CashMoveStore(File(dir, "cash-moves.json"))
    val shifts = ShiftStore(File(dir, "shifts.json"))
    val voids = VoidLog(File(dir, "voids.jsonl"))
    val shoppingLists = ShoppingListStore(File(dir, "lists.json"))
    val crashLog = CrashLog(File(dir, "crash.log"))
    val schedule = ScheduleStore(File(dir, "schedule.json"))
    val suppliers = SupplierStore(File(dir, "suppliers.json"))

    /** Bieżący koszyk (przywracany po ponownym uruchomieniu kasy). */
    val basketFile: File get() = File(dir, "current-basket.json")

    /** Automatyczne kopie zapasowe (7 ostatnich dni). */
    val backupsDir: File get() = File(dir, "backups")

    /** Plik w katalogu danych kasy (np. stan wysyłek raportów). */
    fun file(name: String) = File(dir, name)

    private val receiptsDir = File(dir, "receipts").apply { mkdirs() }
    private val imagesDir = File(dir, "images").apply { mkdirs() }

    fun receiptFile(number: Int) = File(receiptsDir, "paragon-$number.pdf")
    fun returnFile(id: Int) = File(receiptsDir, "zwrot-$id.pdf")
    fun invoiceFile(id: Int) = File(receiptsDir, "faktura-$id.pdf")
    fun imageFile(code: String) = File(imagesDir, code.filter { it.isLetterOrDigit() } + ".jpg")

    /** Logo sklepu wgrane w panelu (zamiast emoji). */
    val logoFile: File get() = File(imagesDir, "sklepLogo.jpg")

    // ------------------------------------------------------------ Produkty

    fun setImage(code: String, jpeg: ByteArray?, who: Employee): String? {
        val p = products.find(code) ?: return "Nie ma produktu o kodzie $code"
        val f = imageFile(p.code)
        if (jpeg == null) {
            f.delete()
            products.setImageVersion(p.code, 0)
            audit.add(who.name, "Usunięto zdjęcie: ${p.name}", "panel")
        } else {
            f.writeBytes(jpeg)
            products.setImageVersion(p.code, System.currentTimeMillis())
            audit.add(who.name, "Dodano zdjęcie: ${p.name}", "panel")
        }
        return null
    }

    fun renameImage(oldCode: String, newCode: String) {
        val f = imageFile(oldCode)
        if (oldCode != newCode && f.exists()) f.renameTo(imageFile(newCode))
    }

    fun receiveDelivery(code: String, amount: Double, note: String, who: Employee, expiry: String? = null): String? {
        val p = products.find(code) ?: return "Nie ma produktu o kodzie $code"
        if (amount <= 0) return "Podaj ilość większą od zera"
        val exp = expiry?.trim()?.takeIf { it.isNotEmpty() }
        if (exp != null && Dates.parseDay(exp) == null) return "Nieprawidłowa data ważności"
        val now = System.currentTimeMillis()
        products.adjustStocks(mapOf(p.code to amount))
        if (exp != null) batches.add(p.code, amount, exp, now)
        moves.add(StockMove(now, p.code, amount, "Dostawa", listOfNotNull(note.takeIf { it.isNotBlank() }, exp?.let { "ważne do $it" }).joinToString(", "), who.name))
        audit.add(who.name, "Przyjęto dostawę: ${p.name} +${formatAmount(amount, p.isWeighed)}" +
            (if (note.isNotBlank()) " ($note)" else "") + (exp?.let { ", ważne do $it" } ?: ""), "panel")
        return null
    }

    // ------------------------------------------------------------ Straty, ceny, kopie produktów

    /** Odpis straty: towar schodzi ze stanu, a strata (po cenie zakupu albo sprzedaży) trafia do raportu. */
    fun writeOff(code: String, amount: Double, reason: String, who: Employee): Result<WriteOff> {
        val p = products.find(code) ?: return Result.failure(IllegalArgumentException("Nie ma produktu o kodzie $code"))
        if (amount <= 0 || (!p.isWeighed && amount != Math.floor(amount))) {
            return Result.failure(IllegalArgumentException(if (p.isWeighed) "Podaj wagę w kg" else "Podaj liczbę sztuk"))
        }
        val r = reason.trim().ifBlank { "Inny" }
        val now = System.currentTimeMillis()
        val value = ((p.purchasePrice ?: p.price) * amount).roundToInt()
        products.adjustStocks(mapOf(p.code to -amount))
        val w = writeOffs.add(WriteOff(0, now, p.code, p.name, round3(amount), p.isWeighed, r, value, who.name))
        moves.add(StockMove(now, p.code, -amount, "Odpis", r, who.name))
        audit.add(who.name, "Odpis straty: ${p.name} −${formatAmount(amount, p.isWeighed)} ($r, ${formatPrice(value)})", "panel")
        return Result.success(w)
    }

    /** Zmiana ceny z zapisem w historii cen. Zwraca błąd albo null. */
    fun setPrice(code: String, price: Grosze, who: String, source: String): String? {
        val p = products.find(code) ?: return "Nie ma produktu o kodzie $code"
        if (price !in 1..10_000_000) return "Nieprawidłowa cena"
        if (p.price == price) return null
        val loyalty = p.loyaltyPrice?.takeIf { it < price }
        products.upsert(p.copy(price = price, loyaltyPrice = loyalty), p.code)?.let { return it }
        priceLog.add(PriceChange(System.currentTimeMillis(), p.code, p.price, price, who, source))
        audit.add(who, "Zmiana ceny: ${p.name} ${formatPrice(p.price)} → ${formatPrice(price)}", source)
        return null
    }

    /** Zaplanowane zmiany cen, których dzień już nadszedł. Zwraca opisy wprowadzonych zmian. */
    fun applyScheduledPrices(now: Long): List<String> {
        val done = mutableListOf<String>()
        scheduledPrices.due(Dates.dayKey(now)).forEach { s ->
            val p = products.find(s.code)
            if (p != null && setPrice(p.code, s.price, s.createdBy.ifBlank { "Kasa" }, "plan") == null) {
                done += "${p.name}: ${formatPrice(s.price)}"
            }
            scheduledPrices.markApplied(s.id, now)
        }
        return done
    }

    /** Masowa zmiana cen w kategorii o [percent] %. Zwraca liczbę zmienionych produktów albo błąd. */
    fun bulkPrice(category: String, percent: Int, nines: Boolean, who: Employee): Result<Int> {
        if (percent == 0 || percent !in -90..200) return Result.failure(IllegalArgumentException("Zmiana: od −90% do +200% (bez zera)"))
        val list = products.all.filter { category.isBlank() || it.category == category }
        if (list.isEmpty()) return Result.failure(IllegalArgumentException("W tej kategorii nie ma produktów"))
        var changed = 0
        list.forEach { p ->
            val np = Warehouse.changedPrice(p.price, percent, nines)
            if (np != p.price && setPrice(p.code, np, who.name, "panel") == null) changed++
        }
        audit.add(who.name, "Masowa zmiana cen ${if (percent > 0) "+" else ""}$percent%: ${category.ifBlank { "wszystkie" }} ($changed produktów)", "panel")
        return Result.success(changed)
    }

    /** Kopia produktu pod nowym kodem (bez stanu i zdjęcia). */
    fun duplicateProduct(code: String, newCode: String, who: Employee): Result<Product> {
        val p = products.find(code) ?: return Result.failure(IllegalArgumentException("Nie ma produktu o kodzie $code"))
        val c = newCode.trim()
        if (c.isEmpty()) return Result.failure(IllegalArgumentException("Podaj kod nowego produktu"))
        val copy = p.copy(code = c, name = p.name + " (kopia)", stock = 0.0, imageVersion = 0)
        products.upsert(copy, null)?.let { return Result.failure(IllegalArgumentException(it)) }
        audit.add(who.name, "Skopiowano produkt: ${p.name} → kod $c", "panel")
        return Result.success(copy)
    }

    // ------------------------------------------------------------ Zwroty i faktury

    /**
     * Zwrot towaru do paragonu. [items]: indeks pozycji -> zwracana ilość.
     * Zwraca zapisany zwrot albo komunikat błędu.
     */
    fun registerReturn(saleNumber: Int, items: Map<Int, Double>, reason: String, method: String, who: Employee): Result<ReturnRecord> {
        val sale = sales.find(saleNumber) ?: return Result.failure(IllegalArgumentException("Nie ma paragonu nr $saleNumber"))
        val already = sales.returnedAmounts(saleNumber)
        val returnItems = items.filterValues { it > 0 }.map { (index, amount) ->
            val item = sale.items.getOrNull(index) ?: return Result.failure(IllegalArgumentException("Błędna pozycja"))
            val left = item.amount - (already[index] ?: 0.0)
            if (amount > left + 1e-9) {
                return Result.failure(IllegalArgumentException("${item.name}: można zwrócić najwyżej ${formatAmount(left, item.isWeighed)}"))
            }
            val share = amount / item.amount
            ReturnItem(index, item.code, item.name, item.emoji, amount, item.isWeighed,
                refund = (item.paid * share).roundToInt() + (item.deposit * share).roundToInt())
        }
        if (returnItems.isEmpty()) return Result.failure(IllegalArgumentException("Wybierz produkty do zwrotu"))
        val record = ReturnRecord(
            id = sales.nextReturnId, saleNumber = saleNumber, timestamp = System.currentTimeMillis(),
            employee = who.name, reason = reason.ifBlank { "Zwrot klienta" }, method = method.ifBlank { "Gotówka" },
            items = returnItems, total = returnItems.sumOf { it.refund },
        )
        sales.addReturn(record)
        if (!sale.demo) products.adjustStocks(returnItems.groupBy { it.code }.mapValues { (_, l) -> l.sumOf { it.amount } })
        audit.add(who.name, "Zwrot nr ${record.id} do paragonu nr $saleNumber: ${formatPrice(record.total)} (${record.reason})", "panel")
        return Result.success(record)
    }

    fun createInvoice(saleNumber: Int, nip: String, company: String, address: String, who: Employee): Result<InvoiceRecord> {
        val sale = sales.find(saleNumber) ?: return Result.failure(IllegalArgumentException("Nie ma paragonu nr $saleNumber"))
        invoices.forSale(saleNumber)?.let { return Result.failure(IllegalArgumentException("Do tego paragonu jest już faktura ${it.number}")) }
        if (sale.demo) return Result.failure(IllegalArgumentException("Do zakupów w trybie demo nie wystawia się faktur"))
        if (!isValidNip(nip)) return Result.failure(IllegalArgumentException("Nieprawidłowy NIP (sprawdź cyfry)"))
        if (company.isBlank()) return Result.failure(IllegalArgumentException("Podaj nazwę firmy"))
        val record = invoices.add(saleNumber, nip.filter { it.isDigit() }, company.trim(), address.trim(), who.name)
        audit.add(who.name, "Wystawiono fakturę ${record.number} do paragonu nr $saleNumber (NIP ${formatNip(nip)})", "panel")
        return Result.success(record)
    }

    // ------------------------------------------------------------ Promocje i lojalność

    fun createGiftCard(amount: Grosze, who: Employee): Result<GiftCard> {
        if (amount !in 100..100_000) return Result.failure(IllegalArgumentException("Kwota karty od 1 do 1000 zł"))
        val card = giftCards.create(amount, who.name)
        audit.add(who.name, "Wydano kartę podarunkową nr ${card.number} na ${formatPrice(amount)}", "panel")
        return Result.success(card)
    }

    fun createShortDateLabels(code: String, percent: Int, count: Int, who: Employee): Result<List<ShortDateLabel>> {
        val p = products.find(code) ?: return Result.failure(IllegalArgumentException("Nie ma produktu o kodzie $code"))
        if (p.isWeighed) return Result.failure(IllegalArgumentException("Etykiety krótkiej daty są dla produktów na sztuki"))
        if (percent !in 5..90) return Result.failure(IllegalArgumentException("Rabat od 5 do 90%"))
        if (count !in 1..50) return Result.failure(IllegalArgumentException("Od 1 do 50 etykiet naraz"))
        val labels = labels.create(p.code, percent, count)
        audit.add(who.name, "Krótka data: ${p.name} −$percent% × $count etykiet", "panel")
        return Result.success(labels)
    }

    // ------------------------------------------------------------ Zamówienia do dostawców

    private fun suggestedQuantity(p: Product): Double {
        val target = maxOf(p.minStock * 3, p.minStock + 1)
        val q = (target - p.stock).coerceAtLeast(1.0)
        return if (p.isWeighed) round3(q) else ceil(q)
    }

    /** Tworzy szkice zamówień z produktów, których brakuje (po jednym na dostawcę). */
    fun createOrdersFromLowStock(who: Employee): List<PurchaseOrder> {
        val onOpenOrders = orders.all.filter { it.status != OrderStatus.Received }.flatMap { o -> o.lines.map { it.code } }.toSet()
        val missing = products.all.filter { it.isLowStock && it.code !in onOpenOrders }
        val now = System.currentTimeMillis()
        val created = missing.groupBy { it.supplier.ifBlank { "Bez dostawcy" } }.toSortedMap().map { (supplier, ps) ->
            val order = PurchaseOrder(orders.nextId, supplier, now, who.name, OrderStatus.Draft,
                ps.sortedBy { it.name }.map { OrderLine(it.code, it.name, suggestedQuantity(it), it.isWeighed) })
            orders.put(order)
            order
        }
        if (created.isNotEmpty()) audit.add(who.name, "Utworzono zamówienia z braków: ${created.size}", "panel")
        return created
    }

    fun updateOrder(id: Int, lines: List<OrderLine>, note: String, who: Employee): String? {
        val o = orders.find(id) ?: return "Nie ma zamówienia nr $id"
        if (o.status == OrderStatus.Received) return "Przyjętego zamówienia nie można zmieniać"
        val clean = lines.filter { it.quantity > 0 }
        if (clean.isEmpty()) return "Zamówienie musi mieć co najmniej jedną pozycję"
        orders.put(o.copy(lines = clean, note = note.trim()))
        audit.add(who.name, "Zmieniono zamówienie nr $id (${o.supplier})", "panel")
        return null
    }

    fun markOrdered(id: Int, who: Employee): String? {
        val o = orders.find(id) ?: return "Nie ma zamówienia nr $id"
        if (o.status != OrderStatus.Draft) return "To zamówienie zostało już wysłane"
        orders.put(o.copy(status = OrderStatus.Ordered, orderedAt = System.currentTimeMillis()))
        audit.add(who.name, "Wysłano zamówienie nr $id do: ${o.supplier}", "panel")
        return null
    }

    fun receiveOrder(id: Int, who: Employee): String? {
        val o = orders.find(id) ?: return "Nie ma zamówienia nr $id"
        if (o.status == OrderStatus.Received) return "To zamówienie zostało już przyjęte"
        products.adjustStocks(o.lines.groupBy { it.code }.mapValues { (_, l) -> l.sumOf { it.quantity } })
        val now = System.currentTimeMillis()
        o.lines.forEach { moves.add(StockMove(now, it.code, it.quantity, "Dostawa", "zamówienie nr $id (${o.supplier})", who.name)) }
        orders.put(o.copy(status = OrderStatus.Received, receivedAt = now))
        audit.add(who.name, "Przyjęto dostawę z zamówienia nr $id (${o.supplier}): ${o.lines.size} pozycji", "panel")
        return null
    }

    fun deleteOrder(id: Int, who: Employee): String? {
        val o = orders.find(id) ?: return "Nie ma zamówienia nr $id"
        if (o.status == OrderStatus.Received) return "Przyjętego zamówienia nie można usunąć"
        orders.delete(id)
        audit.add(who.name, "Usunięto zamówienie nr $id (${o.supplier})", "panel")
        return null
    }

    // ------------------------------------------------------------ Inwentaryzacja

    fun applyInventory(counts: Map<String, Double>, who: Employee): InventoryRecord? {
        if (counts.isEmpty()) return null
        val lines = counts.mapNotNull { (code, counted) ->
            products.find(code)?.let { InventoryLine(it.code, it.name, it.stock, round3(counted), it.isWeighed) }
        }.sortedBy { it.name }
        products.setStocks(lines.associate { it.code to it.counted })
        val record = inventories.add(who.name, lines)
        val now = System.currentTimeMillis()
        lines.filter { abs(it.counted - it.before) > 1e-9 }.forEach {
            moves.add(StockMove(now, it.code, round3(it.counted - it.before), "Inwentaryzacja", "nr ${record.id}", who.name))
        }
        val diffs = lines.count { abs(it.counted - it.before) > 1e-9 }
        audit.add(who.name, "Inwentaryzacja nr ${record.id}: ${lines.size} produktów, różnice: $diffs", "kasa")
        return record
    }

    // ------------------------------------------------------------ Historia i kopia zapasowa

    /** Usuwa historię sprzedaży, zwrotów, bonów, faktur, ocen i zapisane PDF-y (np. po testach). */
    fun clearHistory() {
        sales.clear()
        vouchers.clear()
        invoices.clear()
        ratings.clear()
        receiptsDir.listFiles()?.forEach { it.delete() }
    }

    private val dataFiles = listOf(
        "products.json", "vouchers.json", "vouchers.next", "employees.json", "settings.json", "audit.jsonl",
        "sales.jsonl", "returns.jsonl", "promotions.json", "customers.json", "giftcards.json", "labels.json",
        "labels.next", "orders.json", "inventories.json", "invoices.json", "ratings.json",
        "cash.json", "kids.json", "queue.json", "mobile.json", "outbox.json", "produce.json",
        "coupons.json", "lottery.json", "batches.json", "moves.jsonl", "prices.jsonl", "writeoffs.json",
        "scheduled-prices.json", "notes.json", "tasks.json", "parked.json", "cash-moves.json", "shifts.json",
        "voids.jsonl", "lists.json", "schedule.json", "suppliers.json",
    )

    /** Cała pamięć kasy w jednym pliku JSON (ze zdjęciami produktów). */
    fun backupJson(): String {
        val files = JSONObject()
        dataFiles.forEach { name ->
            val f = File(dir, name)
            if (f.exists()) files.put(name, f.readText())
        }
        val images = JSONObject()
        imagesDir.listFiles()?.forEach { images.put(it.name, Base64.getEncoder().encodeToString(it.readBytes())) }
        return JSONObject()
            .put("app", BACKUP_APP)
            .put("version", 1)
            .put("createdAt", System.currentTimeMillis())
            .put("files", files)
            .put("images", images)
            .toString()
    }

    /** Przywraca kopię zapasową. Zwraca błąd albo null. */
    fun restore(json: String): String? {
        val o = runCatching { JSONObject(json) }.getOrNull() ?: return "To nie jest plik kopii zapasowej"
        if (o.optString("app") != BACKUP_APP) return "To nie jest kopia zapasowa tej kasy"
        val files = o.optJSONObject("files") ?: return "Kopia zapasowa jest pusta"
        dataFiles.forEach { File(dir, it).delete() }
        files.keys().asSequence().filter { it in dataFiles }.forEach { name -> File(dir, name).writeText(files.getString(name)) }
        imagesDir.listFiles()?.forEach { it.delete() }
        o.optJSONObject("images")?.let { imgs ->
            imgs.keys().asSequence().filter { it.matches(Regex("[A-Za-z0-9]+\\.jpg")) }.forEach { name ->
                runCatching { File(imagesDir, name).writeBytes(Base64.getDecoder().decode(imgs.getString(name))) }
            }
        }
        receiptsDir.listFiles()?.forEach { it.delete() }
        reloadAll()
        return null
    }

    fun reloadAll() {
        products.load(); vouchers.load(); employees.load(); settings.load(); audit.load(); sales.load()
        promotions.load(); customers.load(); giftCards.load(); labels.load(); orders.load()
        inventories.load(); invoices.load(); ratings.load()
        cash.load(); kids.load(); queue.load(); mobileBaskets.load(); produce.load()
        issuedCoupons.load(); lottery.load(); batches.load(); moves.load(); priceLog.load(); writeOffs.load()
        scheduledPrices.load(); notes.load(); tasks.load(); parked.load(); cashMoves.load(); shifts.load()
        voids.load(); shoppingLists.load(); schedule.load(); suppliers.load()
    }

    companion object {
        const val BACKUP_APP = "kasa-samoobslugowa"
    }
}
