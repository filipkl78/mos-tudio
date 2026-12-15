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

class Batch4Test {
    @get:Rule val tmp = TemporaryFolder()

    private fun rec(n: Int, codes: List<String>) = SaleRecord(
        number = n, timestamp = System.currentTimeMillis(), durationMs = 1, approvals = emptyList(),
        items = codes.map { SaleItem(it, it, "", 1.0, false, 100, 100, emptyList(), 100, 0, Vat.A) },
        regular = 100, lineDiscount = 0, coupons = emptyList(), deposits = 0, vouchers = emptyList(), toPay = 100, method = "Karta",
        loyalty = false, demo = false, vat = emptyList(), receiptKey = "k$n",
    )

    @Test
    fun limitNewAndLastPiecesSurviveJson() {
        val now = System.currentTimeMillis()
        val p = Product("X1", "Superoferta", 999, emoji = "", vat = Vat.A, stock = 2.0, limit = 2, addedAt = now - 86_400_000)
        val back = productFromJson(p.toJson())
        assertEquals(2, back.limit)
        assertTrue(back.isNew(now))
        assertTrue(!back.copy(addedAt = now - 20L * 86_400_000).isNew(now))
        assertTrue(!back.copy(addedAt = 0).isNew(now))
        assertTrue(back.lastPieces)
        assertTrue(!back.copy(stock = 0.0).lastPieces)
        assertEquals(0, productFromJson(org.json.JSONObject().put("code", "A").put("name", "B").put("price", 1)).limit)
    }

    @Test
    fun boughtTogetherNeedsEnoughReceipts() {
        val sales = (1..3).map { rec(it, listOf("CHLEB", "MASLO")) } + rec(4, listOf("CHLEB", "WODA"))
        assertEquals("MASLO", Suggestions.boughtTogether("CHLEB", sales, emptySet()))
        assertNull("już w koszyku", Suggestions.boughtTogether("CHLEB", sales, setOf("MASLO")))
        assertNull("za mało razy", Suggestions.boughtTogether("WODA", sales, emptySet()))
    }

    @Test
    fun telegramPromotionsAndMonth() {
        val shop = ShopData(tmp.newFolder("kasa"))
        val a = TelegramShopActions(shop, todayText = { "" })
        assertTrue(a.promotions(), a.promotions().startsWith("🏷") || a.promotions().startsWith("Teraz"))
        shop.sales.add(rec(1, listOf("2000000000015")))
        assertTrue(a.month(), a.month().contains("Paragony: 1"))
    }
}
