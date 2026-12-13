package pl.mostudio.kasa.data

import android.graphics.Paint
import android.graphics.Rect
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import java.io.File

/** Jeden wiersz paragonu — używany na ekranie kasy i w e-paragonie PDF. */
data class ReceiptRow(
    val left: String,
    val right: String = "",
    val bold: Boolean = false,
    val center: Boolean = false,
    val big: Boolean = false,
)

object ReceiptContent {
    private const val SEP = "----------------------------------------"

    private fun itemDetail(i: SaleItem): String =
        if (i.isWeighed) "  ${formatAmount(i.amount, true)} × ${formatPrice(i.unitPrice)}/kg"
        else "  ${formatAmount(i.amount, false).removeSuffix(" szt.")} × ${formatPrice(i.unitPrice)}"

    fun forSale(s: SaleRecord): List<ReceiptRow> = buildList {
        add(ReceiptRow(DefaultCatalog.STORE_NAME, center = true, bold = true, big = true))
        add(ReceiptRow(DefaultCatalog.STORE_ADDRESS, center = true))
        add(ReceiptRow(""))
        add(ReceiptRow("WYDRUK NIEFISKALNY", center = true, bold = true))
        if (s.demo) add(ReceiptRow("*** TRYB DEMO — BEZ PŁATNOŚCI ***", center = true, bold = true))
        add(ReceiptRow(""))
        add(ReceiptRow(Dates.dateTime(s.timestamp), "nr ${s.number}"))
        add(ReceiptRow(SEP))
        s.items.forEach { i ->
            add(ReceiptRow(i.name))
            add(ReceiptRow(itemDetail(i), formatPrice(i.regular) + " " + i.vat.letter))
            i.discounts.forEach { add(ReceiptRow("  ${it.label}", formatPrice(-it.value))) }
            if (i.deposit > 0) add(ReceiptRow("  Kaucja za opakowanie", formatPrice(i.deposit)))
        }
        add(ReceiptRow(SEP))
        s.coupons.forEach { add(ReceiptRow("Kupon: ${it.label}", formatPrice(-it.value))) }
        add(ReceiptRow("Sprzedaż opodatkowana", formatPrice(s.productsTotal)))
        s.vat.forEach { add(ReceiptRow("PTU ${it.vat.letter} ${it.vat.percent}%", formatPrice(it.tax))) }
        add(ReceiptRow("SUMA PTU", formatPrice(s.vat.sumOf { it.tax })))
        if (s.deposits > 0) add(ReceiptRow("Kaucja za opakowania", formatPrice(s.deposits)))
        s.vouchers.forEach { add(ReceiptRow(it.label, formatPrice(-it.value))) }
        add(ReceiptRow(""))
        add(ReceiptRow("SUMA PLN", formatPrice(s.toPay), bold = true, big = true))
        add(ReceiptRow("Płatność: ${s.method}", formatPrice(s.toPay)))
        if (s.newVoucherCode != null) add(ReceiptRow("Reszta na nowym bonie", formatPrice(s.newVoucherAmount)))
        if (s.discount > 0) add(ReceiptRow("Twoja oszczędność", formatPrice(s.discount), bold = true))
        if (s.loyalty) add(ReceiptRow("Karta stałego klienta", "TAK"))
        add(ReceiptRow("Czas zakupów", formatDuration(s.durationMs)))
        s.approvals.forEach { add(ReceiptRow(it)) }
        add(ReceiptRow(""))
        add(ReceiptRow("Dziękujemy, zapraszamy ponownie!", center = true))
    }

    fun forReturn(r: ReturnRecord, sale: SaleRecord?): List<ReceiptRow> = buildList {
        add(ReceiptRow(DefaultCatalog.STORE_NAME, center = true, bold = true, big = true))
        add(ReceiptRow(DefaultCatalog.STORE_ADDRESS, center = true))
        add(ReceiptRow(""))
        add(ReceiptRow("ZWROT TOWARU / KOREKTA", center = true, bold = true))
        add(ReceiptRow("WYDRUK NIEFISKALNY", center = true))
        add(ReceiptRow(""))
        add(ReceiptRow(Dates.dateTime(r.timestamp), "zwrot nr ${r.id}"))
        add(ReceiptRow("Do paragonu nr ${r.saleNumber}", sale?.let { Dates.dateTime(it.timestamp) } ?: ""))
        add(ReceiptRow(SEP))
        r.items.forEach { i ->
            add(ReceiptRow(i.name))
            add(ReceiptRow("  " + formatAmount(i.amount, i.isWeighed), formatPrice(-i.refund)))
        }
        add(ReceiptRow(SEP))
        add(ReceiptRow("DO ZWROTU", formatPrice(r.total), bold = true, big = true))
        add(ReceiptRow("Sposób zwrotu: ${r.method}"))
        add(ReceiptRow("Powód: ${r.reason}"))
        add(ReceiptRow("Przyjął: ${r.employee}"))
    }
}

/** Zapis paragonu do PDF (szerokość jak taśma 80 mm). */
object ReceiptPdf {
    private const val WIDTH = 260
    private const val MARGIN = 14f
    private const val LINE = 12.5f

    fun write(rows: List<ReceiptRow>, file: File, barcode: String? = null) {
        file.parentFile?.mkdirs()
        val barcodeHeight = if (barcode != null) 64 else 0
        val height = (MARGIN * 2 + rows.sumOf { if (it.big) 16.0 else LINE.toDouble() } + barcodeHeight + 8).toInt()
        val doc = PdfDocument()
        try {
            val page = doc.startPage(PdfDocument.PageInfo.Builder(WIDTH, height, 1).create())
            val c = page.canvas
            val regular = Typeface.create(Typeface.MONOSPACE, Typeface.NORMAL)
            val bold = Typeface.create(Typeface.MONOSPACE, Typeface.BOLD)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            var y = MARGIN + 9f
            rows.forEach { r ->
                paint.typeface = if (r.bold) bold else regular
                paint.textSize = if (r.big) 10.5f else 8f
                val right = r.right
                val rightWidth = if (right.isEmpty()) 0f else paint.measureText(right)
                if (r.center) {
                    val text = fit(r.left, paint, WIDTH - 2 * MARGIN)
                    c.drawText(text, (WIDTH - paint.measureText(text)) / 2f, y, paint)
                } else {
                    val maxLeft = WIDTH - 2 * MARGIN - (if (right.isEmpty()) 0f else rightWidth + 8f)
                    c.drawText(fit(r.left, paint, maxLeft), MARGIN, y, paint)
                    if (right.isNotEmpty()) c.drawText(right, WIDTH - MARGIN - rightWidth, y, paint)
                }
                y += if (r.big) 16f else LINE
            }
            if (barcode != null) {
                Barcodes.code128Bitmap(barcode, 400, 90)?.let { bmp ->
                    val w = WIDTH - 2 * MARGIN.toInt() - 20
                    val left = (WIDTH - w) / 2
                    c.drawBitmap(bmp, null, Rect(left, y.toInt() + 4, left + w, y.toInt() + 4 + 50), null)
                }
            }
            doc.finishPage(page)
            file.outputStream().use { doc.writeTo(it) }
        } finally {
            doc.close()
        }
    }

    private fun fit(text: String, paint: Paint, maxWidth: Float): String {
        if (paint.measureText(text) <= maxWidth) return text
        var t = text
        while (t.isNotEmpty() && paint.measureText("$t…") > maxWidth) t = t.dropLast(1)
        return "$t…"
    }
}

/** Eksport do Excela: CSV ze średnikami i polskim przecinkiem, kodowanie UTF-8 z BOM. */
object Exports {
    private fun csv(header: List<String>, rows: List<List<String>>): ByteArray {
        fun esc(s: String) = if (s.any { it == ';' || it == '"' || it == '\n' }) "\"" + s.replace("\"", "\"\"") + "\"" else s
        val text = (listOf(header) + rows).joinToString("\r\n") { r -> r.joinToString(";") { esc(it) } } + "\r\n"
        return byteArrayOf(0xEF.toByte(), 0xBB.toByte(), 0xBF.toByte()) + text.toByteArray(Charsets.UTF_8)
    }

    private fun qty(amount: Double, weighed: Boolean): String =
        if (weighed) "%.3f".format(java.util.Locale.ROOT, amount).replace('.', ',') else amount.toLong().toString()

    fun transactions(sales: List<SaleRecord>): ByteArray = csv(
        listOf("Nr", "Data", "Godzina", "Pozycje", "Wartość bez rabatów", "Rabaty", "Kaucja", "Bony", "Do zapłaty",
            "Płatność", "Karta klienta", "Demo", "Czas zakupów (s)"),
        sales.map { s ->
            listOf(s.number.toString(), Dates.dayKey(s.timestamp), Dates.time(s.timestamp), s.items.size.toString(),
                formatNumber(s.regular), formatNumber(s.discount), formatNumber(s.deposits),
                formatNumber(s.vouchers.sumOf { it.value }), formatNumber(s.toPay), s.method,
                if (s.loyalty) "TAK" else "NIE", if (s.demo) "TAK" else "NIE", (s.durationMs / 1000).toString())
        },
    )

    fun items(sales: List<SaleRecord>): ByteArray = csv(
        listOf("Nr paragonu", "Data", "Kod", "Produkt", "Ilość", "Jednostka", "Cena jedn.", "Wartość", "Rabat",
            "Zapłacono", "Kaucja", "VAT", "Demo"),
        sales.flatMap { s ->
            s.items.map { i ->
                listOf(s.number.toString(), Dates.dayKey(s.timestamp), i.code, i.name, qty(i.amount, i.isWeighed),
                    if (i.isWeighed) "kg" else "szt.", formatNumber(i.unitPrice), formatNumber(i.regular),
                    formatNumber(i.regular - i.paid), formatNumber(i.paid), formatNumber(i.deposit),
                    "${i.vat.letter} ${i.vat.percent}%", if (s.demo) "TAK" else "NIE")
            }
        },
    )

    fun returns(returns: List<ReturnRecord>): ByteArray = csv(
        listOf("Nr zwrotu", "Data", "Godzina", "Do paragonu", "Pracownik", "Powód", "Sposób zwrotu", "Produkt", "Ilość", "Kwota zwrotu"),
        returns.flatMap { r ->
            r.items.map { i ->
                listOf(r.id.toString(), Dates.dayKey(r.timestamp), Dates.time(r.timestamp), r.saleNumber.toString(),
                    r.employee, r.reason, r.method, i.name, qty(i.amount, i.isWeighed), formatNumber(i.refund))
            }
        },
    )

    fun stock(products: List<Product>): ByteArray = csv(
        listOf("Kod", "Produkt", "Cena", "Cena z kartą", "VAT", "Jednostka", "Stan", "Minimum", "Kaucja", "Do zamówienia"),
        products.sortedBy { it.name }.map { p ->
            listOf(p.code, p.name, formatNumber(p.price), p.loyaltyPrice?.let(::formatNumber) ?: "",
                "${p.vat.letter} ${p.vat.percent}%", p.unit.label, qty(p.stock, true).removeSuffix(",000"),
                qty(p.minStock, true).removeSuffix(",000"), formatNumber(p.deposit), if (p.isLowStock) "TAK" else "NIE")
        },
    )
}
