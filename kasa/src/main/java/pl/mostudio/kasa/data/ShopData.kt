package pl.mostudio.kasa.data

import java.io.File
import kotlin.math.roundToInt

/** Wszystkie dane sklepu zapisane na tablecie. Używane tylko z głównego wątku. */
class ShopData(dir: File) {
    val products = ProductStore(File(dir, "products.json"))
    val vouchers = VoucherStore(File(dir, "vouchers.json"))
    val employees = EmployeeStore(File(dir, "employees.json"))
    val settings = SettingsStore(File(dir, "settings.json"))
    val audit = AuditLog(File(dir, "audit.jsonl"))
    val sales = SalesStore(dir)

    private val receiptsDir = File(dir, "receipts").apply { mkdirs() }
    fun receiptFile(number: Int) = File(receiptsDir, "paragon-$number.pdf")
    fun returnFile(id: Int) = File(receiptsDir, "zwrot-$id.pdf")

    /** Usuwa historię sprzedaży, zwrotów, bonów i zapisane PDF-y (np. po testach). */
    fun clearHistory() {
        sales.clear()
        vouchers.clear()
        receiptsDir.listFiles()?.forEach { it.delete() }
    }

    fun receiveDelivery(code: String, amount: Double, note: String, who: Employee): String? {
        val p = products.find(code) ?: return "Nie ma produktu o kodzie $code"
        if (amount <= 0) return "Podaj ilość większą od zera"
        products.adjustStocks(mapOf(p.code to amount))
        audit.add(who.name, "Przyjęto dostawę: ${p.name} +${formatAmount(amount, p.isWeighed)}" +
            (if (note.isNotBlank()) " ($note)" else ""), "panel")
        return null
    }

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
}
