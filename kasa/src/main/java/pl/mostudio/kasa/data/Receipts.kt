package pl.mostudio.kasa.data

import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import java.io.File
import java.util.Locale
import kotlin.math.roundToInt

/** Jeden wiersz paragonu — używany na ekranie kasy i w e-paragonie PDF. */
data class ReceiptRow(
    val left: String,
    val right: String = "",
    val bold: Boolean = false,
    val center: Boolean = false,
    val big: Boolean = false,
)

/** „Zestaw: …”, chyba że nazwa promocji już zaczyna się od „Zestaw”. */
fun bundleLabel(name: String): String = if (name.startsWith("Zestaw", ignoreCase = true)) name else "Zestaw: $name"

object ReceiptContent {
    private const val SEP = "----------------------------------------"

    private fun itemDetail(i: SaleItem): String =
        if (i.isWeighed) "  ${formatAmount(i.amount, true)} × ${formatPrice(i.unitPrice)}/kg"
        else "  ${formatAmount(i.amount, false).removeSuffix(" szt.")} × ${formatPrice(i.unitPrice)}"

    fun forSale(s: SaleRecord): List<ReceiptRow> = buildList {
        add(ReceiptRow(s.store.ifBlank { DefaultCatalog.STORE_NAME }, center = true, bold = true, big = true))
        add(ReceiptRow(if (s.store.isBlank()) DefaultCatalog.STORE_ADDRESS else s.storeAddress, center = true))
        add(ReceiptRow(""))
        add(ReceiptRow("WYDRUK NIEFISKALNY", center = true, bold = true))
        add(ReceiptRow("(sklep do zabawy — dokument demonstracyjny)", center = true))
        if (s.demo) add(ReceiptRow("*** TRYB DEMO — BEZ PŁATNOŚCI ***", center = true, bold = true))
        if (s.training) add(ReceiptRow("*** TRYB SZKOLENIOWY — TO NIE SPRZEDAŻ ***", center = true, bold = true))
        add(ReceiptRow(""))
        add(ReceiptRow(Dates.dateTime(s.timestamp), "nr ${s.number}"))
        if (s.kiosk.isNotBlank()) add(ReceiptRow(s.kiosk))
        s.buyerNip?.let { add(ReceiptRow("NIP nabywcy: ${formatNip(it)}", bold = true)) }
        add(ReceiptRow(SEP))
        s.items.forEach { i ->
            add(ReceiptRow(i.name))
            add(ReceiptRow(itemDetail(i), formatPrice(i.regular) + " " + i.vat.letter))
            i.discounts.forEach { add(ReceiptRow("  ${it.label}", formatPrice(-it.value))) }
            if (i.deposit > 0) add(ReceiptRow("  Kaucja za opakowanie", formatPrice(i.deposit)))
        }
        add(ReceiptRow(SEP))
        s.bundles.forEach { add(ReceiptRow(bundleLabel(it.label), formatPrice(-it.value))) }
        s.coupons.forEach { add(ReceiptRow("Kupon: ${it.label}", formatPrice(-it.value))) }
        s.rewards.forEach { add(ReceiptRow(it.label, formatPrice(-it.value))) }
        add(ReceiptRow("Sprzedaż opodatkowana", formatPrice(s.productsTotal)))
        s.vat.forEach { add(ReceiptRow(if (it.vat == Vat.Z) "Poza VAT (karty podarunkowe)" else "PTU ${it.vat.letter} ${it.vat.percent}%",
            if (it.vat == Vat.Z) formatPrice(it.gross) else formatPrice(it.tax))) }
        add(ReceiptRow("SUMA PTU", formatPrice(s.vat.sumOf { it.tax })))
        if (s.deposits > 0) add(ReceiptRow("Kaucja za opakowania", formatPrice(s.deposits)))
        s.vouchers.forEach { add(ReceiptRow(it.label, formatPrice(-it.value))) }
        s.giftCards.forEach { add(ReceiptRow(it.label, formatPrice(-it.value))) }
        if (s.donation > 0) add(ReceiptRow("Darowizna: ${s.charity}", formatPrice(s.donation)))
        add(ReceiptRow(""))
        add(ReceiptRow("SUMA PLN", formatPrice(s.toPay), bold = true, big = true))
        if (s.payments.isEmpty()) add(ReceiptRow("Płatność: ${s.method}", formatPrice(s.toPay)))
        else s.payments.forEach { add(ReceiptRow("Płatność: ${it.label}", formatPrice(it.value))) }
        if (s.cashGiven > 0) {
            add(ReceiptRow("Gotówka (na niby)", formatPrice(s.cashGiven)))
            add(ReceiptRow("Reszta", formatPrice(s.change)))
        }
        s.mobileBasket?.let { add(ReceiptRow("Skanuj i kupuj: koszyk $it")) }
        if (s.cashback > 0) add(ReceiptRow("Wypłata gotówki z karty (poza paragonem)", formatPrice(s.cashback)))
        if (s.cashier.isNotBlank()) add(ReceiptRow("Kasjer: ${s.cashier}"))
        if (s.newVoucherCode != null) add(ReceiptRow("Reszta na nowym bonie", formatPrice(s.newVoucherAmount)))
        s.changeVoucherCode?.let {
            add(ReceiptRow("Reszta na bonie (brak monet)", formatPrice(s.changeVoucherAmount)))
            add(ReceiptRow("  kod bonu: $it"))
        }
        if (s.giftCardsSold.isNotEmpty()) {
            add(ReceiptRow("Sprzedane karty podarunkowe:"))
            s.giftCardsSold.forEach { add(ReceiptRow("  kod: $it")) }
        }
        if (s.discount > 0) add(ReceiptRow("Twoja oszczędność", formatPrice(s.discount), bold = true))
        if (s.loyalty) {
            add(ReceiptRow("Karta stałego klienta", s.customer?.let(::maskPhone) ?: "TAK"))
            if (s.tier.isNotBlank()) add(ReceiptRow("Poziom karty", s.tier))
            if (s.pointsEarned > 0 || s.pointsUsed > 0) {
                add(ReceiptRow("Punkty: +${s.pointsEarned}" + if (s.pointsUsed > 0) " / −${s.pointsUsed}" else "",
                    s.pointsBalance?.let { "saldo $it" } ?: ""))
            }
        }
        add(ReceiptRow("Czas zakupów", formatDuration(s.durationMs)))
        if (s.lottery.isNotBlank()) add(ReceiptRow("Los w loterii paragonowej", "nr ${s.lottery}", bold = true))
        if (s.scratchPrize.isNotBlank()) {
            add(ReceiptRow("Zdrapka: ${s.scratchPrize}"))
            s.scratchCode?.let { add(ReceiptRow("  kupon: $it (ważny 30 dni)")) }
        }
        s.approvals.forEach { add(ReceiptRow(it)) }
        if (s.kids) {
            add(ReceiptRow(""))
            add(ReceiptRow("TRYB DLA DZIECI", center = true, bold = true))
            if (s.kidsTask.isNotBlank()) add(ReceiptRow("Zadanie: ${s.kidsTask}"))
            add(ReceiptRow(if (s.kidsTaskDone) "Zadanie wykonane! Naklejka: ${s.sticker}" else "Zadanie: spróbuj jeszcze raz"))
        }
        add(ReceiptRow(""))
        add(ReceiptRow("Dziękujemy, zapraszamy ponownie!", center = true))
    }

    fun forReturn(r: ReturnRecord, sale: SaleRecord?): List<ReceiptRow> = buildList {
        val store = sale?.store.orEmpty()
        add(ReceiptRow(store.ifBlank { DefaultCatalog.STORE_NAME }, center = true, bold = true, big = true))
        add(ReceiptRow(if (store.isBlank()) DefaultCatalog.STORE_ADDRESS else sale?.storeAddress.orEmpty(), center = true))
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

private fun fit(text: String, paint: Paint, maxWidth: Float): String {
    if (paint.measureText(text) <= maxWidth) return text
    var t = text
    while (t.isNotEmpty() && paint.measureText("$t…") > maxWidth) t = t.dropLast(1)
    return "$t…"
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
}

/** Faktura A4 do paragonu — wyraźnie oznaczona jako dokument demonstracyjny (sklep do zabawy). */
object InvoicePdf {
    private const val W = 595
    private const val H = 842
    private const val M = 42f

    private class Pages(private val doc: PdfDocument) {
        var page: PdfDocument.Page? = null
        var y = M
        private var number = 0
        val canvas: Canvas get() = page!!.canvas

        fun newPage() {
            page?.let { doc.finishPage(it) }
            number++
            page = doc.startPage(PdfDocument.PageInfo.Builder(W, H, number).create())
            y = M
        }

        fun ensure(space: Float) {
            if (page == null || y + space > H - M) newPage()
        }

        fun finish() {
            page?.let { doc.finishPage(it) }
            page = null
        }
    }

    fun write(invoice: InvoiceRecord, sale: SaleRecord, file: File) {
        file.parentFile?.mkdirs()
        val doc = PdfDocument()
        try {
            val p = Pages(doc)
            p.newPage()
            val regular = Typeface.create(Typeface.SANS_SERIF, Typeface.NORMAL)
            val bold = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.BLACK }

            fun text(s: String, x: Float, size: Float = 9f, b: Boolean = false, color: Int = Color.BLACK, right: Boolean = false, max: Float = 300f) {
                paint.typeface = if (b) bold else regular
                paint.textSize = size
                paint.color = color
                val t = fit(s, paint, max)
                p.canvas.drawText(t, if (right) x - paint.measureText(t) else x, p.y, paint)
            }

            text("FAKTURA nr ${invoice.number}", M, 18f, true, max = 500f)
            p.y += 18f
            text("DOKUMENT DEMONSTRACYJNY — NIE JEST FAKTURĄ VAT (sklep do zabawy)", M, 9f, true, Color.rgb(200, 30, 30), max = 520f)
            p.y += 22f
            text("Data wystawienia: ${Dates.date(invoice.time)}", M)
            text("Data sprzedaży: ${Dates.date(sale.timestamp)}", 330f)
            p.y += 13f
            text("Do paragonu nr ${sale.number} (${Dates.dateTime(sale.timestamp)})", M, max = 500f)
            p.y += 26f

            // Sprzedawca i nabywca
            text("SPRZEDAWCA", M, 8f, true, Color.GRAY)
            text("NABYWCA", 330f, 8f, true, Color.GRAY)
            p.y += 14f
            text(sale.store.ifBlank { DefaultCatalog.STORE_NAME }, M, 10f, true, max = 260f)
            text(invoice.company, 330f, 10f, true, max = 230f)
            p.y += 13f
            text(if (sale.store.isBlank()) DefaultCatalog.STORE_ADDRESS else sale.storeAddress, M, max = 260f)
            text(invoice.address, 330f, max = 230f)
            p.y += 13f
            text("NIP: (sklep wymyślony)", M)
            text("NIP: ${formatNip(invoice.nip)}", 330f)
            p.y += 28f

            // Tabela pozycji
            val cols = floatArrayOf(M, M + 22f, 330f, 380f, 440f, 480f, W - M)
            fun header() {
                paint.color = Color.rgb(235, 242, 240)
                p.canvas.drawRect(M, p.y - 11f, W - M, p.y + 5f, paint)
                text("Lp.", cols[0] + 2, 8f, true)
                text("Nazwa", cols[1], 8f, true)
                text("Ilość", cols[3] - 6, 8f, true, right = true)
                text("Cena brutto", cols[4] + 10, 8f, true, right = true)
                text("VAT", cols[5] - 4, 8f, true, right = true)
                text("Wartość brutto", cols[6], 8f, true, right = true)
                p.y += 18f
            }
            header()
            sale.items.forEachIndexed { i, item ->
                p.ensure(16f)
                if (p.y == M) header()
                val gross = item.paid
                val unit = if (item.amount > 0) (gross / item.amount).roundToInt() else gross
                text("${i + 1}", cols[0] + 2)
                text(item.name, cols[1], max = cols[3] - cols[1] - 56f)
                text(formatAmount(item.amount, item.isWeighed), cols[3] - 6, right = true)
                text(formatPrice(unit), cols[4] + 10, right = true)
                text("${item.vat.percent}%", cols[5] - 4, right = true)
                text(formatPrice(gross), cols[6], right = true)
                p.y += 14f
            }
            if (sale.deposits > 0) {
                p.ensure(16f)
                text("${sale.items.size + 1}", cols[0] + 2)
                text("Kaucja za opakowania (nie podlega VAT)", cols[1], max = 280f)
                text(formatPrice(sale.deposits), cols[6], right = true)
                p.y += 14f
            }
            p.y += 14f

            // Podsumowanie VAT
            p.ensure(30f + sale.vat.size * 14f)
            text("Stawka", 300f, 8f, true)
            text("Netto", 400f, 8f, true, right = true)
            text("VAT", 470f, 8f, true, right = true)
            text("Brutto", W - M, 8f, true, right = true)
            p.y += 14f
            sale.vat.forEach { v ->
                text("${v.vat.letter} ${v.vat.percent}%", 300f)
                text(formatPrice(v.gross - v.tax), 400f, right = true)
                text(formatPrice(v.tax), 470f, right = true)
                text(formatPrice(v.gross), W - M, right = true)
                p.y += 14f
            }
            p.y += 10f
            p.ensure(80f)
            text("RAZEM DO ZAPŁATY: ${formatPrice(sale.productsTotal + sale.deposits)}", W - M, 13f, true, right = true, max = 400f)
            p.y += 18f
            text("Zapłacono: ${sale.method} — ${formatPrice(sale.toPay)}", W - M, 9f, right = true, max = 400f)
            p.y += 13f
            (sale.vouchers + sale.giftCards).forEach {
                text("${it.label}: ${formatPrice(it.value)}", W - M, 9f, right = true, max = 400f)
                p.y += 13f
            }
            p.y += 30f
            p.ensure(40f)
            text("Wystawił(a): ${invoice.employee}", M)
            p.y += 24f
            text("Wygenerowano w aplikacji demonstracyjnej „Kasa samoobsługowa” — nie jest to dokument księgowy.", M, 8f,
                color = Color.GRAY, max = 520f)
            p.finish()
            file.outputStream().use { doc.writeTo(it) }
        } finally {
            doc.close()
        }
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
        if (weighed) "%.3f".format(Locale.ROOT, amount).replace('.', ',') else amount.toLong().toString()

    private fun stockQty(v: Double): String =
        "%.3f".format(Locale.ROOT, v).replace('.', ',').trimEnd('0').trimEnd(',')

    fun transactions(sales: List<SaleRecord>): ByteArray = csv(
        listOf("Nr", "Data", "Godzina", "Kasa", "Pozycje", "Wartość bez rabatów", "Rabaty", "Kaucja", "Bony",
            "Karty podarunkowe", "Darowizna", "Do zapłaty", "Płatność", "Karta klienta", "Punkty +", "Punkty −",
            "NIP nabywcy", "Demo", "Czas zakupów (s)"),
        sales.map { s ->
            listOf(s.number.toString(), Dates.dayKey(s.timestamp), Dates.time(s.timestamp), s.kiosk, s.items.size.toString(),
                formatNumber(s.regular), formatNumber(s.discount), formatNumber(s.deposits),
                formatNumber(s.vouchers.sumOf { it.value }), formatNumber(s.giftCards.sumOf { it.value }),
                formatNumber(s.donation), formatNumber(s.toPay), s.method, if (s.loyalty) "TAK" else "NIE",
                s.pointsEarned.toString(), s.pointsUsed.toString(), s.buyerNip?.let(::formatNip) ?: "",
                if (s.demo) "TAK" else "NIE", (s.durationMs / 1000).toString())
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

    /** Ten sam układ kolumn przyjmuje import produktów w panelu. */
    fun stock(products: List<Product>): ByteArray = csv(
        listOf("Kod", "Produkt", "Cena", "Cena z kartą", "VAT", "Jednostka", "Stan", "Minimum", "Kaucja",
            "Kategoria", "Dostawca", "Emoji", "Do zamówienia"),
        products.sortedBy { it.name }.map { p ->
            listOf(p.code, p.name, formatNumber(p.price), p.loyaltyPrice?.let(::formatNumber) ?: "",
                "${p.vat.letter} ${p.vat.percent}%", p.unit.label, stockQty(p.stock), stockQty(p.minStock),
                formatNumber(p.deposit), p.category, p.supplier, p.emoji, if (p.isLowStock) "TAK" else "NIE")
        },
    )

    fun order(o: PurchaseOrder): ByteArray = csv(
        listOf("Zamówienie", "Dostawca", "Kod", "Produkt", "Ilość", "Jednostka"),
        o.lines.map { l ->
            listOf(o.id.toString(), o.supplier, l.code, l.name, qty(l.quantity, l.weighed).let { if (l.weighed) it else it },
                if (l.weighed) "kg" else "szt.")
        },
    )

    fun customers(customers: List<Customer>): ByteArray = csv(
        listOf("Karta (telefon)", "Punkty", "Wizyty", "Wydano", "Dołączył(a)", "Ostatnia wizyta"),
        customers.sortedByDescending { it.spent }.map { c ->
            listOf(maskPhone(c.phone), c.points.toString(), c.visits.toString(), formatNumber(c.spent),
                Dates.dayKey(c.joinedAt), Dates.dayKey(c.lastVisit))
        },
    )
}
