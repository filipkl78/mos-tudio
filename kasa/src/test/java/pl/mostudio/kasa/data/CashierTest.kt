package pl.mostudio.kasa.data

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Kasa pracownika: klawiatura (ilość, kwota), gotówka w kasecie, cashback, raport dobowy, zapis sprzedaży. */
class CashierTest {
    @Test
    fun quantityFromKeypad() {
        assertEquals(3.0, CashierMath.parseQuantity("3")!!, 0.0)
        assertEquals(1.236, CashierMath.parseQuantity("1,236")!!, 0.0)
        assertNull(CashierMath.parseQuantity(""))
        assertNull(CashierMath.parseQuantity("0"))
        assertNull(CashierMath.parseQuantity("1,2,3"))
        assertNull(CashierMath.parseQuantity("1000"))
    }

    @Test
    fun cashFromKeypad() {
        assertEquals(10000, CashierMath.parseCash("100"))
        assertEquals(5050, CashierMath.parseCash("50,5"))
        assertEquals(1234, CashierMath.parseCash("12,34"))
        assertNull("najwyżej grosze", CashierMath.parseCash("12,345"))
        assertNull(CashierMath.parseCash(""))
        assertNull(CashierMath.parseCash("0"))
    }

    @Test
    fun cashGivenAsNotesAndChangeFromDrawer() {
        // Klient daje 100 zł za zakupy 68,27 zł: banknot 100 do kasety, reszta 31,73 zł z kasety
        val given = CashierMath.pieces(10000)
        assertEquals(mapOf(Denomination.N100 to 1), given)
        assertEquals(17_723, CashierMath.pieces(17_723).cashTotal())
        val change = Change.make(10000 - 6827, CashDrawer.FLOAT.withCash(given))!!
        assertEquals(3173, change.cashTotal())
    }

    @Test
    fun cashbackAmounts() {
        assertTrue(CashierMath.validCashback(0))
        assertTrue(CashierMath.validCashback(5000))
        assertFalse(CashierMath.validCashback(1234))
        assertFalse(CashierMath.validCashback(100_000))
    }

    @Test
    fun cashierNameAndNumber() {
        val staff = listOf(Employee("e1", "Kierownik", "1234", Role.Manager), Employee("e2", "Anna Kowalska", "4321", Role.Cashier))
        assertEquals("Anna K.", CashierMath.shortName("Anna Kowalska"))
        assertEquals("Kierownik", CashierMath.shortName("Kierownik"))
        assertEquals("0002", CashierMath.cashierNumber(staff, staff[1]))
    }

    private fun sale(number: Int, t: Long, toPay: Grosze, method: String, cashier: String = "", cashback: Grosze = 0) = SaleRecord(
        number = number, timestamp = t, durationMs = 1000, approvals = emptyList(), items = emptyList(), regular = toPay, lineDiscount = 0,
        coupons = emptyList(), deposits = 0, vouchers = emptyList(), toPay = toPay, method = method, loyalty = false, demo = false,
        vat = listOf(VatRow(Vat.C, toPay, (toPay * 5 / 105.0).toInt())), receiptKey = "k", cashier = cashier, cashback = cashback,
    )

    @Test
    fun dailyReportRows() {
        val now = Dates.parseDay("2026-12-14")!! + 15 * 3600_000L
        val sales = listOf(
            sale(1, now - 3600_000, 6827, PaymentMethod.Card.label, cashier = "Anna K.", cashback = 5000),
            sale(2, now - 1800_000, 1200, PaymentMethod.Cash.label, cashier = "Anna K."),
            sale(3, now - 26 * 3600_000L, 999, PaymentMethod.Cash.label), // wczoraj — poza raportem
        )
        val rows = CashierMath.dailyReport("2026-12-14", Settings(), sales, emptyList(), 62760, now)
        fun value(label: String) = rows.first { it.left.startsWith(label) }.right
        assertEquals("2", value("Paragony"))
        assertEquals(formatPrice(8027), value("Sprzedaż brutto"))
        assertEquals(formatPrice(5000), value("Wypłaty gotówki"))
        assertEquals("2 parag.", value("Kasjer: Anna K."))
        assertTrue(rows.any { it.left == "WYDRUK NIEFISKALNY — sklep do zabawy" })
    }

    @Test
    fun saleKeepsCashierAndCashback() {
        val s = sale(7, 1L, 1000, PaymentMethod.Card.label, cashier = "Anna K.", cashback = 2000)
        val back = SalesStore.saleFromJson(SalesStore.saleToJson(s))
        assertEquals("Anna K.", back.cashier)
        assertEquals(2000, back.cashback)
        val rows = ReceiptContent.forSale(back)
        assertTrue(rows.any { it.left == "Kasjer: Anna K." })
        assertTrue(rows.any { it.left.startsWith("Wypłata gotówki z karty") && it.right == formatPrice(2000) })
    }

    @Test
    fun kioskModeSetting() {
        assertEquals("self", Settings().kioskMode)
        assertEquals("cashier", settingsFromJson(Settings(kioskMode = "cashier").toJson()).kioskMode)
        assertEquals("nieznany tryb wraca do samoobsługowej", "self",
            settingsFromJson(org.json.JSONObject("{\"kioskMode\":\"robot\"}")).kioskMode)
    }
}
