package pl.mostudio.kasa.data

import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Calendar

data class SaleItem(
    val name: String,
    val emoji: String,
    /** Sztuki albo kilogramy. */
    val amount: Double,
    val isWeighed: Boolean,
    val total: Grosze,
)

data class SaleRecord(
    val number: Int,
    val timestamp: Long,
    val total: Grosze,
    val discount: Grosze,
    val method: String,
    val loyalty: Boolean,
    val items: List<SaleItem>,
)

data class ProductStat(val name: String, val emoji: String, val amount: Double, val isWeighed: Boolean, val revenue: Grosze)

/** Historia sprzedaży zapisywana w pliku JSON na tablecie — utarg nie znika po restarcie. */
class SalesStore(private val file: File) {

    private val records = mutableListOf<SaleRecord>()
    val all: List<SaleRecord> get() = records

    init {
        runCatching {
            if (file.exists()) {
                val arr = JSONArray(file.readText())
                for (i in 0 until arr.length()) records += fromJson(arr.getJSONObject(i))
            }
        }
    }

    val nextNumber: Int get() = (records.maxOfOrNull { it.number } ?: 0) + 1

    fun add(record: SaleRecord) {
        records += record
        save()
    }

    fun clear() {
        records.clear()
        save()
    }

    private fun save() {
        runCatching {
            val arr = JSONArray()
            records.forEach { arr.put(toJson(it)) }
            val tmp = File(file.parentFile, file.name + ".tmp")
            tmp.writeText(arr.toString())
            tmp.renameTo(file)
        }
    }

    fun today(now: Long = System.currentTimeMillis()): List<SaleRecord> {
        val start = Calendar.getInstance().apply {
            timeInMillis = now
            set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
        }.timeInMillis
        return records.filter { it.timestamp >= start }
    }

    fun topProducts(from: List<SaleRecord>, limit: Int = 8): List<ProductStat> =
        from.flatMap { it.items }
            .groupBy { it.name }
            .map { (name, items) ->
                ProductStat(name, items.first().emoji, items.sumOf { it.amount }, items.first().isWeighed, items.sumOf { it.total })
            }
            .sortedByDescending { it.revenue }
            .take(limit)

    companion object {
        fun fromTransaction(tx: CompletedTransaction): SaleRecord = SaleRecord(
            number = tx.number,
            timestamp = tx.timestamp,
            total = tx.totals.toPay,
            discount = tx.totals.discount,
            method = tx.method.label,
            loyalty = tx.loyalty,
            items = tx.lines.map { l ->
                SaleItem(
                    name = l.product.name,
                    emoji = l.product.emoji,
                    amount = if (l.isWeighed) l.grams / 1000.0 else l.quantity.toDouble(),
                    isWeighed = l.isWeighed,
                    total = l.total(tx.loyalty),
                )
            },
        )

        private fun toJson(r: SaleRecord) = JSONObject().apply {
            put("number", r.number); put("timestamp", r.timestamp); put("total", r.total)
            put("discount", r.discount); put("method", r.method); put("loyalty", r.loyalty)
            put("items", JSONArray().apply {
                r.items.forEach { i ->
                    put(JSONObject().apply {
                        put("name", i.name); put("emoji", i.emoji); put("amount", i.amount)
                        put("weighed", i.isWeighed); put("total", i.total)
                    })
                }
            })
        }

        private fun fromJson(o: JSONObject): SaleRecord {
            val items = o.getJSONArray("items")
            return SaleRecord(
                number = o.getInt("number"),
                timestamp = o.getLong("timestamp"),
                total = o.getInt("total"),
                discount = o.optInt("discount"),
                method = o.optString("method"),
                loyalty = o.optBoolean("loyalty"),
                items = (0 until items.length()).map { i ->
                    val it = items.getJSONObject(i)
                    SaleItem(it.getString("name"), it.optString("emoji"), it.getDouble("amount"),
                        it.optBoolean("weighed"), it.getInt("total"))
                },
            )
        }
    }
}
