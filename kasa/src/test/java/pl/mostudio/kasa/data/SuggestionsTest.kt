package pl.mostudio.kasa.data

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.util.Calendar

/** Podpowiedzi przy zakupach, cisza nocna, grafik pracy, dostawcy i nowe polecenia Telegrama. */
class SuggestionsTest {
    @get:Rule val tmp = TemporaryFolder()
    private lateinit var shop: ShopData
    private lateinit var folder: java.io.File

    @Before
    fun setUp() {
        folder = tmp.newFolder("kasa")
        shop = ShopData(folder)
    }

    private fun product(code: String) = shop.products.find(code)!!
    private val now = System.currentTimeMillis()

    private fun at(h: Int): Long = Calendar.getInstance().apply { set(Calendar.HOUR_OF_DAY, h); set(Calendar.MINUTE, 10) }.timeInMillis

    @Test
    fun multiBuyTellsHowManyMore() {
        val promo = Promotion("p1", "3 za 2", PromoKind.MultiBuy, productCodes = listOf(MILK), buy = 3, pay = 2)
        val one = Line(1, product(MILK), 1)
        assertEquals(2, Suggestions.multiBuyMissing(one, listOf(promo), now, false)!!.first)
        assertEquals(1, Suggestions.multiBuyMissing(one.copy(quantity = 5), listOf(promo), now, false)!!.first)
        assertNull("pełny komplet", Suggestions.multiBuyMissing(one.copy(quantity = 3), listOf(promo), now, false))
        assertNull("inna pozycja", Suggestions.multiBuyMissing(Line(2, product(YOGURT)), listOf(promo), now, false))
    }

    @Test
    fun crossSellSuggestsMissingBundleItem() {
        val promo = Promotion("z", "Śniadanie", PromoKind.Bundle, productCodes = listOf(MILK, YOGURT), bundleDiscount = 100)
        val lines = listOf(Line(1, product(MILK)))
        val (p, found) = Suggestions.crossSell(product(MILK), lines, listOf(promo), shop.products.all, now, false)!!
        assertEquals(YOGURT, p.code)
        assertEquals("z", found.id)
        assertNull("komplet w koszyku", Suggestions.crossSell(product(MILK), lines + Line(2, product(YOGURT)), listOf(promo), shop.products.all, now, false))
    }

    @Test
    fun thresholdOnlyWhenClose() {
        val promo = Promotion("t", "Próg", PromoKind.Threshold, bundleDiscount = 1000, minBasket = 10000)
        assertEquals(1500, Suggestions.thresholdMissing(8500, listOf(promo), now, false)!!.first)
        assertNull("za daleko", Suggestions.thresholdMissing(2000, listOf(promo), now, false))
        assertNull("już spełniony", Suggestions.thresholdMissing(12000, listOf(promo), now, false))
    }

    @Test
    fun cheaperAlternativeComparesUnitPrice() {
        val a = Product("A1", "Sok jabłkowy 1 l", 600, emoji = "", vat = Vat.B, category = "Napoje")
        val b = Product("B1", "Sok jabłkowy 2 l", 800, emoji = "", vat = Vat.B, category = "Napoje")
        val c = Product("C1", "Sok 0,5 l", 500, emoji = "", vat = Vat.B, category = "Napoje")
        assertEquals("B1", Suggestions.cheaperAlternative(a, listOf(a, b, c))!!.code)
        assertNull(Suggestions.cheaperAlternative(b, listOf(a, b, c)))
    }

    @Test
    fun quietHoursAcrossMidnight() {
        assertTrue(Suggestions.isQuiet("22-6", at(23)))
        assertTrue(Suggestions.isQuiet("22-6", at(3)))
        assertFalse(Suggestions.isQuiet("22-6", at(12)))
        assertTrue(Suggestions.isQuiet("13-15", at(14)))
        assertFalse("błędny zapis", Suggestions.isQuiet("cisza", at(23)))
        assertFalse(Suggestions.isQuiet("", at(23)))
    }

    @Test
    fun scheduleValidatesAndRejectsOverlap() {
        val day = Dates.dayKey(now)
        assertNull(shop.schedule.add("Anna", day, "7:00", "15:00", "dostawa"))
        assertEquals("Koniec zmiany musi być po początku", shop.schedule.add("Anna", day, "15:00", "7:00", ""))
        assertEquals("Godziny w formacie 7:00", shop.schedule.add("Anna", day, "7", "15", ""))
        assertTrue(shop.schedule.add("Anna", day, "14:00", "20:00", "")!!.contains("ma już zmianę"))
        assertNull(shop.schedule.add("Anna", day, "15:00", "20:00", ""))
        assertEquals(2, shop.schedule.on(day).size)
        assertEquals(2, ShopData(folder).schedule.on(day).size)
    }

    @Test
    fun suppliersSaveAndValidate() {
        assertEquals("Nieprawidłowy e-mail", shop.suppliers.save(Supplier("Mleczarnia", "", "zly", "")))
        assertNull(shop.suppliers.save(Supplier("Mleczarnia", "500 600 700", "biuro@mleczarnia.example", "")))
        assertNull(shop.suppliers.save(Supplier("mleczarnia", "500 600 701", "", "")))
        assertEquals(1, shop.suppliers.all.size)
        assertEquals("500 600 701", shop.suppliers.find("MLECZARNIA")!!.phone)
    }

    @Test
    fun telegramScheduleTasksNotesAndExpiry() {
        val a = TelegramShopActions(shop, todayText = { "dziś" })
        assertTrue(a.schedule().contains("nikt nie jest wpisany"))
        shop.schedule.add("Anna", Dates.dayKey(now), "7:00", "15:00", "")
        assertTrue(a.schedule().contains("Anna 7:00–15:00"))
        assertTrue(a.tasks().contains("zrobione"))
        shop.tasks.add("Uzupełnij wodę", "Kierownik", now)
        assertTrue(a.tasks().contains("Uzupełnij wodę"))
        assertTrue(a.note("jutro dostawa").startsWith("📝"))
        assertEquals("jutro dostawa", shop.notes.all.last().text)
        assertNotNull(a.expiring())
        shop.suppliers.save(Supplier("Mleczarnia", "500 600 700", "", ""))
        assertTrue(a.suppliers().contains("Mleczarnia — 500 600 700"))
    }

    @Test
    fun customerHistoryFavoritesAndSavings() {
        val milk = product(MILK)
        fun rec(n: Int, t: Long, customer: String?) = SaleRecord(
            number = n, timestamp = t, durationMs = 1000, approvals = emptyList(),
            items = listOf(SaleItem(milk.code, milk.name, milk.emoji, 1.0, false, milk.price, 299, emptyList(), 349, 50, milk.vat)),
            regular = 349, lineDiscount = 50, coupons = emptyList(), deposits = 0, vouchers = emptyList(), toPay = 299, method = "Karta",
            loyalty = customer != null, demo = false, vat = emptyList(), receiptKey = "k$n", customer = customer,
        )
        val sales = listOf(rec(1, now - 3000, PHONE), rec(2, now - 2000, PHONE), rec(3, now - 1000, "700800900"))
        assertEquals(listOf(2, 1), Suggestions.history(PHONE, sales).map { it.number })
        assertEquals(listOf(MILK), Suggestions.favorites(PHONE, sales))
        assertEquals(100, Suggestions.savedThisYear(PHONE, sales, now))
    }

    companion object {
        const val MILK = "2000000000015"
        const val YOGURT = "2000000000039"
        const val PHONE = "600100200"
    }
}
