package pl.mostudio.kasa.data

import org.json.JSONArray
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File

/** Zaplecze sklepu na prawdziwych plikach: zamówienia, inwentaryzacja, karty, etykiety, klienci, promocje, kopia. */
class BackOfficeTest {
    @get:Rule val tmp = TemporaryFolder()
    private lateinit var shop: ShopData
    private lateinit var boss: Employee

    @Before
    fun setUp() {
        shop = ShopData(tmp.newFolder("kasa"))
        boss = shop.employees.byPin(DefaultCatalog.DEFAULT_PIN)!!
    }

    @Test
    fun ordersFromLowStock() {
        val created = shop.createOrdersFromLowStock(boss)
        assertEquals("kawa i cytryny mają różnych dostawców", 2, created.size)
        assertTrue("drugi raz nie dubluje zamówień", shop.createOrdersFromLowStock(boss).isEmpty())
        val order = created.first { o -> o.lines.any { it.code == COFFEE } }
        assertEquals("do stanu docelowego 15 brakuje 11", 11.0, order.lines.first { it.code == COFFEE }.quantity, 0.0)
        assertNull(shop.markOrdered(order.id, boss))
        assertNull(shop.receiveOrder(order.id, boss))
        assertEquals(15.0, shop.products.find(COFFEE)!!.stock, 0.0)
        assertNotNull("drugie przyjęcie odrzucone", shop.receiveOrder(order.id, boss))
    }

    @Test
    fun inventorySetsCountedStock() {
        val record = shop.applyInventory(mapOf(MILK to 20.0, LEMONS to 1.25), boss)
        assertEquals(2, record!!.lines.size)
        assertEquals(20.0, shop.products.find(MILK)!!.stock, 0.0)
        assertEquals(1.25, shop.products.find(LEMONS)!!.stock, 0.0)
    }

    @Test
    fun giftCardsAndShortDateLabels() {
        val card = shop.createGiftCard(5000, boss).getOrThrow()
        assertTrue(card.code.startsWith("26") && card.code.length == 13)
        shop.giftCards.charge(card.code, 1500)
        assertEquals(3500, shop.giftCards.find(card.code)!!.balance)
        assertTrue("za mała kwota", shop.createGiftCard(50, boss).isFailure)

        assertTrue("produkt na wagę nie dostaje etykiety", shop.createShortDateLabels(LEMONS, 30, 2, boss).isFailure)
        val labels = shop.createShortDateLabels(YOGURT, 30, 3, boss).getOrThrow()
        assertEquals(3, labels.map { it.code }.toSet().size)
        assertTrue(labels.all { it.code.startsWith("27") })
    }

    @Test
    fun loyaltyPoints() {
        assertEquals("bonus na start", 50, shop.customers.join(PHONE).points)
        val after = shop.customers.recordPurchase(PHONE, 4200, 42, 20)!!
        assertEquals(72, after.points)
        assertEquals(1, after.visits)
    }

    @Test
    fun promotionValidation() {
        assertNotNull("zestaw z jednym produktem",
            shop.promotions.upsert(Promotion("", "Zestaw", PromoKind.Bundle, productCodes = listOf(MILK), bundleDiscount = 100)))
        assertNotNull("3 za 3 to nie promocja",
            shop.promotions.upsert(Promotion("", "X", PromoKind.MultiBuy, productCodes = listOf(MILK), buy = 3, pay = 3)))
        assertNull(shop.promotions.upsert(Promotion("", "Kawa −20%", PromoKind.Percent, productCodes = listOf(COFFEE), percent = 20)))
        assertTrue(shop.promotions.all.any { it.name == "Kawa −20%" && it.id.isNotBlank() })
        assertTrue("faktura do nieistniejącego paragonu", shop.createInvoice(999, "5260250995", "Firma", "", boss).isFailure)
    }

    @Test
    fun backupAndRestore() {
        shop.customers.join(PHONE)
        val backup = shop.backupJson()
        val count = shop.products.all.size
        shop.products.delete(MILK)
        shop.customers.adjustPoints(PHONE, 1000)
        assertNull(shop.restore(backup))
        assertEquals(count, shop.products.all.size)
        assertNotNull(shop.products.find(MILK))
        assertEquals(50, shop.customers.find(PHONE)!!.points)
        assertNotNull("plik innej aplikacji", shop.restore("{\"app\":\"inna\"}"))
    }

    /** Tablet z poprzednią wersją ma produkty bez kategorii i dostawców — uzupełniamy je przy starcie. */
    @Test
    fun productsFromPreviousVersionGetCategoriesAndSuppliers() {
        val file = File(tmp.newFolder("stara"), "products.json")
        val old = JSONArray()
        DefaultCatalog.products.forEach { p ->
            old.put(p.toJson().apply {
                remove("category"); remove("supplier")
                if (p.code == YOGURT) { put("price", 100); put("promo", Promo.SecondHalfPrice.name) }
            })
        }
        file.writeText(old.toString())

        val store = ProductStore(file)
        assertEquals(DefaultCatalog.products.size, store.all.size)
        assertEquals(0, store.all.count { it.category.isBlank() || it.supplier.isBlank() })
        assertNull("stara promocja jogurtu ustępuje promocji 3 za 2", store.find(YOGURT)!!.promo)
        assertEquals("cena ustawiona w sklepie zostaje", 100, store.find(YOGURT)!!.price)
        assertEquals("Pieczywo", store.find(BREAD)!!.category)
        assertTrue("uzupełnienie zapisane w pliku", file.readText().contains("\"category\":\"Pieczywo\""))
    }

    private companion object {
        const val MILK = "2000000000015"
        const val YOGURT = "2000000000039"
        const val COFFEE = "2000000000107"
        const val LEMONS = "4053"
        const val BREAD = "1002"
        const val PHONE = "600100200"
    }
}
