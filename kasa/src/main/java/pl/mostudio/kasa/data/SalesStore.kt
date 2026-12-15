package pl.mostudio.kasa.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

data class SaleItem(
    val code: String,
    val name: String,
    val emoji: String,
    val amount: Double,
    val isWeighed: Boolean,
    /** Cena katalogowa za sztukę / kilogram. */
    val unitPrice: Grosze,
    /** Wartość bez rabatów. */
    val regular: Grosze,
    val discounts: List<Amount>,
    /** Zapłacono za pozycję (po rabatach i proporcjonalnym udziale rabatów na koszyk). */
    val paid: Grosze,
    /** Kaucja za opakowania tej pozycji. */
    val deposit: Grosze,
    val vat: Vat,
)

data class SaleRecord(
    val number: Int,
    val timestamp: Long,
    val durationMs: Long,
    /** Kto co zatwierdził w trakcie zakupów, np. „Weryfikacja wieku: Anna”. */
    val approvals: List<String>,
    val items: List<SaleItem>,
    val regular: Grosze,
    val lineDiscount: Grosze,
    val coupons: List<Amount>,
    val deposits: Grosze,
    val vouchers: List<Amount>,
    val toPay: Grosze,
    val method: String,
    val loyalty: Boolean,
    val demo: Boolean,
    val vat: List<VatRow>,
    /** Losowy klucz w adresie e-paragonu, żeby nie dało się zgadywać cudzych paragonów. */
    val receiptKey: String,
    val newVoucherCode: String? = null,
    val newVoucherAmount: Grosze = 0,
    val bundles: List<Amount> = emptyList(),
    val rewards: List<Amount> = emptyList(),
    val giftCards: List<Amount> = emptyList(),
    val donation: Grosze = 0,
    val charity: String = "",
    val buyerNip: String? = null,
    /** Numer telefonu klienta z kartą (do punktów). */
    val customer: String? = null,
    val pointsEarned: Int = 0,
    val pointsUsed: Int = 0,
    val pointsBalance: Int? = null,
    val kiosk: String = "",
    /** Gotówka na niby: ile klient wrzucił i ile dostał reszty. */
    val cashGiven: Grosze = 0,
    val change: Grosze = 0,
    /** Tryb dla dzieci: treść zadania, czy się udało i jaka naklejka. */
    val kids: Boolean = false,
    val kidsTask: String = "",
    val kidsTaskDone: Boolean = false,
    val sticker: String = "",
    /** Kod koszyka zeskanowanego telefonem („Skanuj i kupuj”). */
    val mobileBasket: String? = null,
    /** Nazwa i adres sklepu w chwili sprzedaży (na paragon). */
    val store: String = "",
    val storeAddress: String = "",
    /** Kasa pracownika: kto obsługiwał i ile gotówki wypłacono z karty (cashback). */
    val cashier: String = "",
    val cashback: Grosze = 0,
    /** Płatność dzielona: metoda -> kwota (pusta = cała kwota metodą [method]). */
    val payments: List<Amount> = emptyList(),
    /** Numer losu w loterii paragonowej (puste = bez losu). */
    val lottery: String = "",
    /** Zdrapka: co wygrano i kod kuponu (null = bez zdrapki). */
    val scratchPrize: String = "",
    val scratchCode: String? = null,
    /** „print”, „email” (e-paragon) albo „none” (bez paragonu). */
    val receiptChoice: String = "print",
    /** Tryb szkoleniowy — nie liczy się do utargu. */
    val training: Boolean = false,
    /** Ile pozycji skasowano (storno) w trakcie paragonu. */
    val voids: Int = 0,
    /** Karty podarunkowe sprzedane na tym paragonie (kody). */
    val giftCardsSold: List<String> = emptyList(),
    /** Bon wydany zamiast reszty, gdy w kasecie zabrakło monet. */
    val changeVoucherCode: String? = null,
    val changeVoucherAmount: Grosze = 0,
    /** Kody kuponów z tego paragonu (do oznaczenia jako wykorzystane). */
    val couponCodes: List<String> = emptyList(),
    /** Poziom karty klienta w chwili zakupu. */
    val tier: String = "",
) {
    val discount: Grosze get() = lineDiscount + coupons.sumOf { it.value } + bundles.sumOf { it.value } + rewards.sumOf { it.value }
    val productsTotal: Grosze get() = regular - discount
}

data class ReturnItem(
    val itemIndex: Int,
    val code: String,
    val name: String,
    val emoji: String,
    val amount: Double,
    val isWeighed: Boolean,
    val refund: Grosze,
)

data class ReturnRecord(
    val id: Int,
    val saleNumber: Int,
    val timestamp: Long,
    val employee: String,
    val reason: String,
    val method: String,
    val items: List<ReturnItem>,
    val total: Grosze,
)

data class ProductStat(val name: String, val emoji: String, val amount: Double, val isWeighed: Boolean, val revenue: Grosze)
data class MethodStat(val method: String, val count: Int, val total: Grosze)
data class DayStat(val day: String, val count: Int, val revenue: Grosze)

data class Summary(
    val count: Int,
    val demoCount: Int,
    val revenue: Grosze,
    val discounts: Grosze,
    val deposits: Grosze,
    val vouchersUsed: Grosze,
    val giftCardsUsed: Grosze,
    val returnsTotal: Grosze,
    val returnsCount: Int,
    val avgDurationMs: Long,
    val methods: List<MethodStat>,
    val vat: List<VatRow>,
    val top: List<ProductStat>,
    val days: List<DayStat>,
    val vouchersIssued: Int,
    val vouchersIssuedValue: Grosze,
    val containers: Int,
    val donations: Grosze,
    val donationsCount: Int,
    /** Liczba transakcji i utarg w każdej godzinie doby (0–23). */
    val hourCounts: List<Int>,
    val hourRevenue: List<Grosze>,
    val ratingCount: Int,
    val ratingAvg: Double,
    /** Ile ocen 1, 2, 3, 4, 5 gwiazdek. */
    val ratingDist: List<Int>,
    val pointsEarned: Int,
    val pointsUsed: Int,
    val loyaltyCount: Int,
) {
    val net: Grosze get() = revenue - returnsTotal
    val avg: Grosze get() = if (count == 0) 0 else revenue / count
}

object Dates {
    private val day = SimpleDateFormat("yyyy-MM-dd", Locale.ROOT)
    private val dateTime = SimpleDateFormat("dd.MM.yyyy HH:mm", Locale.ROOT)
    private val date = SimpleDateFormat("dd.MM.yyyy", Locale.ROOT)
    private val time = SimpleDateFormat("HH:mm:ss", Locale.ROOT)

    fun dayKey(t: Long): String = synchronized(day) { day.format(Date(t)) }
    fun dateTime(t: Long): String = synchronized(dateTime) { dateTime.format(Date(t)) }
    fun date(t: Long): String = synchronized(date) { date.format(Date(t)) }
    fun time(t: Long): String = synchronized(time) { time.format(Date(t)) }
    fun parseDay(s: String): Long? = runCatching { synchronized(day) { day.parse(s)?.time } }.getOrNull()

    fun startOfDay(t: Long): Long = Calendar.getInstance().apply {
        timeInMillis = t
        set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
    }.timeInMillis

    fun addDays(t: Long, days: Int): Long = Calendar.getInstance().apply { timeInMillis = t; add(Calendar.DAY_OF_MONTH, days) }.timeInMillis

    fun hour(t: Long): Int = Calendar.getInstance().apply { timeInMillis = t }.get(Calendar.HOUR_OF_DAY)
}

/** Historia sprzedaży i zwrotów — dopisywana do plików na tablecie. */
class SalesStore(dir: File) {
    private val salesFile = File(dir, "sales.jsonl")
    private val returnsFile = File(dir, "returns.jsonl")
    private val legacyFile = File(dir, "sales.json")

    private val sales = mutableListOf<SaleRecord>()
    private val returns = mutableListOf<ReturnRecord>()

    var version by mutableIntStateOf(0)
        private set

    val allSales: List<SaleRecord> get() = sales
    val allReturns: List<ReturnRecord> get() = returns

    init {
        migrateLegacy()
        load()
    }

    fun load() {
        sales.clear()
        returns.clear()
        readLines(salesFile).forEach { runCatching { sales += saleFromJson(it) } }
        readLines(returnsFile).forEach { runCatching { returns += returnFromJson(it) } }
        version++
    }

    val nextNumber: Int get() = (sales.maxOfOrNull { it.number } ?: 0) + 1
    val nextReturnId: Int get() = (returns.maxOfOrNull { it.id } ?: 0) + 1

    fun find(number: Int): SaleRecord? = sales.firstOrNull { it.number == number }

    fun add(record: SaleRecord) {
        sales += record
        runCatching { salesFile.appendText(saleToJson(record).toString() + "\n") }
        version++
    }

    fun addReturn(record: ReturnRecord) {
        returns += record
        runCatching { returnsFile.appendText(returnToJson(record).toString() + "\n") }
        version++
    }

    /** Ile już zwrócono z każdej pozycji paragonu: indeks pozycji -> ilość. */
    fun returnedAmounts(saleNumber: Int): Map<Int, Double> =
        returns.filter { it.saleNumber == saleNumber }
            .flatMap { it.items }
            .groupBy { it.itemIndex }
            .mapValues { (_, items) -> items.sumOf { it.amount } }

    fun clear() {
        sales.clear(); returns.clear()
        salesFile.delete(); returnsFile.delete()
        version++
    }

    fun summary(from: Long, to: Long, vouchers: List<Voucher>, ratings: List<Rating>): Summary {
        val inRange = sales.filter { it.timestamp in from until to }
        val real = inRange.filter { !it.demo && !it.training }
        val rets = returns.filter { it.timestamp in from until to }
        val issued = vouchers.filter { it.createdAt in from until to && it.containers > 0 }
        val rated = ratings.filter { it.time in from until to }
        val hourCounts = IntArray(24)
        val hourRevenue = IntArray(24)
        real.forEach { s ->
            val h = Dates.hour(s.timestamp)
            hourCounts[h]++
            hourRevenue[h] += s.toPay
        }
        return Summary(
            count = real.size,
            demoCount = inRange.count { it.demo || it.training },
            revenue = real.sumOf { it.toPay },
            discounts = real.sumOf { it.discount },
            deposits = real.sumOf { it.deposits },
            vouchersUsed = real.sumOf { s -> s.vouchers.sumOf { it.value } },
            giftCardsUsed = real.sumOf { s -> s.giftCards.sumOf { it.value } },
            returnsTotal = rets.sumOf { it.total },
            returnsCount = rets.size,
            avgDurationMs = if (real.isEmpty()) 0 else real.sumOf { it.durationMs } / real.size,
            methods = real.flatMap { r -> r.payments.ifEmpty { listOf(Amount(r.method, r.toPay)) } }
                .groupBy { it.label }.map { (m, l) -> MethodStat(m, l.size, l.sumOf { it.value }) }
                .sortedByDescending { it.total },
            vat = real.flatMap { it.vat }.groupBy { it.vat }.toSortedMap()
                .map { (v, rows) -> VatRow(v, rows.sumOf { it.gross }, rows.sumOf { it.tax }) },
            top = real.flatMap { it.items }.groupBy { it.code + "|" + it.name }
                .map { (_, items) ->
                    ProductStat(items.first().name, items.first().emoji, items.sumOf { it.amount },
                        items.first().isWeighed, items.sumOf { it.paid })
                }
                .sortedByDescending { it.revenue }.take(10),
            days = real.groupBy { Dates.dayKey(it.timestamp) }.toSortedMap()
                .map { (d, l) -> DayStat(d, l.size, l.sumOf { it.toPay }) },
            vouchersIssued = issued.size,
            vouchersIssuedValue = issued.sumOf { it.amount },
            containers = issued.sumOf { it.containers },
            donations = real.sumOf { it.donation },
            donationsCount = real.count { it.donation > 0 },
            hourCounts = hourCounts.toList(),
            hourRevenue = hourRevenue.toList(),
            ratingCount = rated.size,
            ratingAvg = if (rated.isEmpty()) 0.0 else rated.sumOf { it.stars }.toDouble() / rated.size,
            ratingDist = (1..5).map { s -> rated.count { it.stars == s } },
            pointsEarned = real.sumOf { it.pointsEarned },
            pointsUsed = real.sumOf { it.pointsUsed },
            loyaltyCount = real.count { it.loyalty },
        )
    }

    // ------------------------------------------------------------ JSON

    private fun readLines(f: File): List<JSONObject> =
        runCatching { if (f.exists()) f.readLines().filter { it.isNotBlank() }.map { JSONObject(it) } else emptyList() }
            .getOrDefault(emptyList())

    /** Pierwsza wersja aplikacji trzymała sprzedaż w sales.json — przenosimy ją. */
    private fun migrateLegacy() {
        if (!legacyFile.exists() || salesFile.exists()) return
        runCatching {
            val arr = JSONArray(legacyFile.readText())
            val text = arr.objects().joinToString("") { saleToJson(saleFromJson(it)).toString() + "\n" }
            salesFile.writeText(text)
            legacyFile.renameTo(File(legacyFile.parentFile, "sales.json.bak"))
        }
    }

    companion object {
        private fun amountsToJson(list: List<Amount>) =
            JSONArray().apply { list.forEach { put(JSONObject().put("label", it.label).put("value", it.value)) } }

        private fun amountsFromJson(arr: JSONArray?): List<Amount> =
            arr?.objects()?.map { Amount(it.getString("label"), it.getInt("value")) } ?: emptyList()

        fun saleToJson(s: SaleRecord): JSONObject = JSONObject().apply {
            put("number", s.number); put("timestamp", s.timestamp); put("durationMs", s.durationMs)
            put("approvals", JSONArray(s.approvals))
            put("items", JSONArray().apply {
                s.items.forEach { i ->
                    put(JSONObject().apply {
                        put("code", i.code); put("name", i.name); put("emoji", i.emoji); put("amount", i.amount)
                        put("weighed", i.isWeighed); put("unitPrice", i.unitPrice); put("regular", i.regular)
                        put("discounts", amountsToJson(i.discounts)); put("paid", i.paid)
                        put("deposit", i.deposit); put("vat", i.vat.name)
                    })
                }
            })
            put("regular", s.regular); put("lineDiscount", s.lineDiscount)
            put("coupons", amountsToJson(s.coupons)); put("deposits", s.deposits)
            put("vouchers", amountsToJson(s.vouchers)); put("toPay", s.toPay)
            put("method", s.method); put("loyalty", s.loyalty); put("demo", s.demo)
            put("vat", JSONArray().apply {
                s.vat.forEach { put(JSONObject().put("vat", it.vat.name).put("gross", it.gross).put("tax", it.tax)) }
            })
            put("receiptKey", s.receiptKey)
            put("newVoucherCode", s.newVoucherCode ?: JSONObject.NULL)
            put("newVoucherAmount", s.newVoucherAmount)
            put("bundles", amountsToJson(s.bundles)); put("rewards", amountsToJson(s.rewards))
            put("giftCards", amountsToJson(s.giftCards)); put("donation", s.donation); put("charity", s.charity)
            put("buyerNip", s.buyerNip ?: JSONObject.NULL); put("customer", s.customer ?: JSONObject.NULL)
            put("pointsEarned", s.pointsEarned); put("pointsUsed", s.pointsUsed)
            put("pointsBalance", s.pointsBalance ?: JSONObject.NULL); put("kiosk", s.kiosk)
            if (s.cashGiven > 0) { put("cashGiven", s.cashGiven); put("change", s.change) }
            if (s.kids) { put("kids", true); put("kidsTask", s.kidsTask); put("kidsTaskDone", s.kidsTaskDone); put("sticker", s.sticker) }
            s.mobileBasket?.let { put("mobileBasket", it) }
            put("store", s.store); put("storeAddress", s.storeAddress)
            if (s.cashier.isNotBlank()) put("cashier", s.cashier)
            if (s.cashback > 0) put("cashback", s.cashback)
            if (s.payments.isNotEmpty()) put("payments", amountsToJson(s.payments))
            if (s.lottery.isNotBlank()) put("lottery", s.lottery)
            if (s.scratchPrize.isNotBlank()) { put("scratchPrize", s.scratchPrize); put("scratchCode", s.scratchCode ?: JSONObject.NULL) }
            if (s.receiptChoice != "print") put("receiptChoice", s.receiptChoice)
            if (s.training) put("training", true)
            if (s.voids > 0) put("voids", s.voids)
            if (s.giftCardsSold.isNotEmpty()) put("giftCardsSold", JSONArray(s.giftCardsSold))
            s.changeVoucherCode?.let { put("changeVoucherCode", it); put("changeVoucherAmount", s.changeVoucherAmount) }
            if (s.couponCodes.isNotEmpty()) put("couponCodes", JSONArray(s.couponCodes))
            if (s.tier.isNotBlank()) put("tier", s.tier)
        }

        fun saleFromJson(o: JSONObject): SaleRecord {
            val toPay = if (o.has("toPay")) o.getInt("toPay") else o.optInt("total")
            val lineDiscount = if (o.has("lineDiscount")) o.getInt("lineDiscount") else o.optInt("discount")
            val items = o.optJSONArray("items")?.objects()?.map { i ->
                val paid = if (i.has("paid")) i.getInt("paid") else i.optInt("total")
                SaleItem(
                    code = i.optString("code"), name = i.getString("name"), emoji = i.optString("emoji"),
                    amount = i.optDouble("amount", 1.0), isWeighed = i.optBoolean("weighed"),
                    unitPrice = i.optInt("unitPrice"), regular = if (i.has("regular")) i.getInt("regular") else paid,
                    discounts = amountsFromJson(i.optJSONArray("discounts")), paid = paid,
                    deposit = i.optInt("deposit"),
                    vat = runCatching { Vat.valueOf(i.optString("vat")) }.getOrDefault(Vat.C),
                )
            } ?: emptyList()
            return SaleRecord(
                number = o.getInt("number"),
                timestamp = o.getLong("timestamp"),
                durationMs = o.optLong("durationMs"),
                approvals = o.optJSONArray("approvals")?.strings() ?: emptyList(),
                items = items,
                regular = if (o.has("regular")) o.getInt("regular") else toPay + lineDiscount,
                lineDiscount = lineDiscount,
                coupons = amountsFromJson(o.optJSONArray("coupons")),
                deposits = o.optInt("deposits"),
                vouchers = amountsFromJson(o.optJSONArray("vouchers")),
                toPay = toPay,
                method = o.optString("method"),
                loyalty = o.optBoolean("loyalty"),
                demo = o.optBoolean("demo"),
                vat = o.optJSONArray("vat")?.objects()?.map {
                    VatRow(Vat.valueOf(it.getString("vat")), it.getInt("gross"), it.getInt("tax"))
                } ?: emptyList(),
                receiptKey = o.optString("receiptKey").ifBlank { "x" + o.getInt("number") },
                newVoucherCode = o.stringOrNull("newVoucherCode"),
                newVoucherAmount = o.optInt("newVoucherAmount"),
                bundles = amountsFromJson(o.optJSONArray("bundles")),
                rewards = amountsFromJson(o.optJSONArray("rewards")),
                giftCards = amountsFromJson(o.optJSONArray("giftCards")),
                donation = o.optInt("donation"),
                charity = o.optString("charity"),
                buyerNip = o.stringOrNull("buyerNip"),
                customer = o.stringOrNull("customer"),
                pointsEarned = o.optInt("pointsEarned"),
                pointsUsed = o.optInt("pointsUsed"),
                pointsBalance = o.intOrNull("pointsBalance"),
                kiosk = o.optString("kiosk"),
                cashGiven = o.optInt("cashGiven"),
                change = o.optInt("change"),
                kids = o.optBoolean("kids"),
                kidsTask = o.optString("kidsTask"),
                kidsTaskDone = o.optBoolean("kidsTaskDone"),
                sticker = o.optString("sticker"),
                mobileBasket = o.stringOrNull("mobileBasket"),
                store = o.optString("store"),
                storeAddress = o.optString("storeAddress"),
                cashier = o.optString("cashier"),
                cashback = o.optInt("cashback"),
                payments = amountsFromJson(o.optJSONArray("payments")),
                lottery = o.optString("lottery"),
                scratchPrize = o.optString("scratchPrize"),
                scratchCode = o.stringOrNull("scratchCode"),
                receiptChoice = o.optString("receiptChoice", "print").ifBlank { "print" },
                training = o.optBoolean("training"),
                voids = o.optInt("voids"),
                giftCardsSold = o.optJSONArray("giftCardsSold")?.strings() ?: emptyList(),
                changeVoucherCode = o.stringOrNull("changeVoucherCode"),
                changeVoucherAmount = o.optInt("changeVoucherAmount"),
                couponCodes = o.optJSONArray("couponCodes")?.strings() ?: emptyList(),
                tier = o.optString("tier"),
            )
        }

        fun returnToJson(r: ReturnRecord): JSONObject = JSONObject().apply {
            put("id", r.id); put("saleNumber", r.saleNumber); put("timestamp", r.timestamp)
            put("employee", r.employee); put("reason", r.reason); put("method", r.method); put("total", r.total)
            put("items", JSONArray().apply {
                r.items.forEach { i ->
                    put(JSONObject().put("index", i.itemIndex).put("code", i.code).put("name", i.name)
                        .put("emoji", i.emoji).put("amount", i.amount).put("weighed", i.isWeighed).put("refund", i.refund))
                }
            })
        }

        fun returnFromJson(o: JSONObject): ReturnRecord = ReturnRecord(
            id = o.getInt("id"), saleNumber = o.getInt("saleNumber"), timestamp = o.getLong("timestamp"),
            employee = o.optString("employee"), reason = o.optString("reason"), method = o.optString("method"),
            total = o.getInt("total"),
            items = o.getJSONArray("items").objects().map { i ->
                ReturnItem(i.getInt("index"), i.optString("code"), i.getString("name"), i.optString("emoji"),
                    i.getDouble("amount"), i.optBoolean("weighed"), i.getInt("refund"))
            },
        )
    }
}
