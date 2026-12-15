package pl.mostudio.kasa.data

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.util.Calendar

class FunTest {
    @get:Rule val tmp = TemporaryFolder()

    private fun at(m: Int, d: Int, h: Int = 12, min: Int = 0): Long =
        Calendar.getInstance().apply { clear(); set(2026, m - 1, d, h, min) }.timeInMillis

    @Test
    fun euroConversion() {
        assertEquals("≈ 10,00 EUR", Currency.eur(4300, "4,30"))
        assertEquals("≈ 2,33 EUR", Currency.eur(1000, "4.30"))
        assertNull(Currency.eur(1000, ""))
        assertNull("absurdalny kurs", Currency.eur(1000, "430"))
    }

    @Test
    fun recipesFromBasket() {
        val full = Recipes.match(listOf("Mleko 3,2% 1 l", "Jaja L 10 szt.", "Mąka pszenna 1 kg"))
        assertEquals("Naleśniki", full.first().first.name)
        assertNull(full.first().second)
        val almost = Recipes.match(listOf("Mleko 3,2% 1 l", "Jaja L 10 szt."))
        assertEquals("mąk", almost.single().second)
        assertTrue(Recipes.match(listOf("Woda")).isEmpty())
    }

    @Test
    fun seasonalGreetings() {
        assertEquals("🎄 Wesołych Świąt!", Season.greeting(at(12, 15)))
        assertTrue(Season.greeting(at(1, 2))!!.contains("Nowego Roku"))
        assertTrue(Season.greeting(at(10, 31))!!.contains("Halloween"))
        assertNull(Season.greeting(at(4, 20)))
    }

    @Test
    fun closingCountdown() {
        // 2026-12-15 to wtorek
        val hours = "pn-pt 7-21, sb 8-20, nd -"
        assertEquals(10, Closing.minutesLeft(hours, at(12, 15, 20, 50), 15))
        assertNull("daleko do zamknięcia", Closing.minutesLeft(hours, at(12, 15, 18, 0), 15))
        assertNull("zamknięte", Closing.minutesLeft(hours, at(12, 15, 21, 30), 15))
        assertNull("wyłączone", Closing.minutesLeft(hours, at(12, 15, 20, 50), 0))
    }

    @Test
    fun telegramTopSellers() {
        val shop = ShopData(tmp.newFolder("kasa"))
        val a = TelegramShopActions(shop, todayText = { "" })
        assertEquals("Dziś jeszcze nic nie sprzedano.", a.top())
        val milk = shop.products.find("2000000000015")!!
        val item = SaleItem(milk.code, milk.name, milk.emoji, 3.0, false, milk.price, 1047, emptyList(), 1047, 0, milk.vat)
        shop.sales.add(SaleRecord(number = 1, timestamp = System.currentTimeMillis(), durationMs = 1, approvals = emptyList(), items = listOf(item),
            regular = 1047, lineDiscount = 0, coupons = emptyList(), deposits = 0, vouchers = emptyList(), toPay = 1047, method = "Karta",
            loyalty = false, demo = false, vat = emptyList(), receiptKey = "k"))
        assertTrue(a.top(), a.top().contains("🥇 ${milk.name} — 3"))
    }
}

class FunTest2 {
    @get:Rule val tmp = TemporaryFolder()

    @Test
    fun jokesAndMilestones() {
        assertEquals(KidsJokes.all[3], KidsJokes.forReceipt(3))
        assertEquals(KidsJokes.all[0], KidsJokes.forReceipt(KidsJokes.all.size))
        assertTrue(Milestone.hit(100, 100))
        assertTrue(!Milestone.hit(101, 100))
        assertTrue(!Milestone.hit(100, 0))
    }

    @Test
    fun telegramCustomers() {
        val shop = ShopData(tmp.newFolder("kasa"))
        val text = TelegramShopActions(shop, todayText = { "" }).customers()
        assertTrue(text, text.contains("Klienci dziś: 0"))
    }
}
