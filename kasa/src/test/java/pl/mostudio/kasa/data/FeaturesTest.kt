package pl.mostudio.kasa.data

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.util.Calendar
import kotlin.random.Random

/** Nowe funkcje: ustawienia, ceny za kg, alergeny, progi, lojalność, kupony, magazyn, biuro, kasa pracownika, listy, gry. */
class FeaturesTest {
    @get:Rule val tmp = TemporaryFolder()
    private lateinit var shop: ShopData
    private lateinit var boss: Employee

    @Before
    fun setUp() {
        shop = ShopData(tmp.newFolder("kasa"))
        boss = shop.employees.byPin(DefaultCatalog.DEFAULT_PIN)!!
    }

    private fun product(code: String) = shop.products.find(code)!!

    private fun at(y: Int, m: Int, d: Int, h: Int = 12, min: Int = 0): Long =
        Calendar.getInstance().apply { clear(); set(y, m - 1, d, h, min) }.timeInMillis

    private fun item(p: Product, amount: Double = 1.0, paid: Grosze = (p.price * amount).toInt()) =
        SaleItem(p.code, p.name, p.emoji, amount, p.isWeighed, p.price, paid, emptyList(), paid, 0, p.vat)

    private fun sale(n: Int, t: Long, items: List<SaleItem>, method: String = "Karta płatnicza", cashier: String = "",
                     customer: String? = null, demo: Boolean = false, training: Boolean = false, voids: Int = 0,
                     duration: Long = 60_000, payments: List<Amount> = emptyList(), lottery: String = "") = SaleRecord(
        number = n, timestamp = t, durationMs = duration, approvals = emptyList(), items = items,
        regular = items.sumOf { it.regular }, lineDiscount = 0, coupons = emptyList(), deposits = 0, vouchers = emptyList(),
        toPay = items.sumOf { it.paid }, method = method, loyalty = customer != null, demo = demo, vat = emptyList(),
        receiptKey = "k$n", customer = customer, cashier = cashier, training = training, voids = voids, payments = payments,
        lottery = lottery,
    )

    // ------------------------------------------------------------ Ustawienia

    @Test
    fun optionsHaveDefaultsValidationAndSurviveJson() {
        val s = Settings()
        assertTrue(s.on(Opt.PriceCheck))
        assertEquals(15, s.num(Opt.UndoSeconds))
        assertEquals(10000, s.grosze(Opt.ContactlessLimit))
        assertEquals("tylko 0–60 s", "Cofnij ostatni produkt bez obsługi przez (s): od 0 do 60".substringAfter(": "),
            Opt.UndoSeconds.parse(61).second!!.substringAfter(": "))
        assertNull(Opt.UndoSeconds.parse("30").second)
        assertNotNull("ułamek odrzucony", Opt.UndoSeconds.parse("2,5").second)
        assertEquals("1,6", Opt.DoublePointsDays.parse("6,1").first)
        assertNotNull(Opt.DoublePointsDays.parse("8").second)
        assertNotNull("za długi tekst", Opt.Ticker.parse("x".repeat(301)).second)

        val changed = s.copy(opts = mapOf(Opt.UndoSeconds.key to 30, Opt.QrPayment.key to false, Opt.Ticker.key to "Dziś świeże pieczywo"))
        val back = settingsFromJson(changed.toJson())
        assertEquals(30, back.num(Opt.UndoSeconds))
        assertFalse(back.on(Opt.QrPayment))
        assertEquals("Dziś świeże pieczywo", back.text(Opt.Ticker))
        // zły wpis w pliku nie psuje ustawień — wraca wartość domyślna
        val broken = JSONObject(changed.toJson().toString()).apply { getJSONObject("opts").put("undoSeconds", 999).put("nieznane", 1) }
        assertEquals(15, settingsFromJson(broken).num(Opt.UndoSeconds))
        assertEquals("opis dla panelu", Opt.entries.size, Opt.describe(back).length())
    }

    // ------------------------------------------------------------ Produkty: cena za kg, alergeny, nowe pola

    @Test
    fun unitPricesFromNames() {
        assertEquals("3,49 zł/l", UnitPrice.format(product(MILK)))
        assertEquals("39,95 zł/kg", UnitPrice.format(product("2000000000022")))   // masło 200 g za 7,99
        assertEquals("1,20 zł/szt.", UnitPrice.format(product("2000000000053")))  // jaja 10 szt. za 11,99
        assertEquals("1,33 zł/l", UnitPrice.format(product(WATER)))                // woda 1,5 l za 1,99
        assertEquals("9,99 zł/kg", UnitPrice.format(product(LEMONS)))              // na wagę = cena za kg
        assertNull("torba", UnitPrice.format(product("2000000000244")))
        assertNull("bułka bez zawartości", UnitPrice.format(product("1001")))
        assertEquals("pole „zawartość” ma pierwszeństwo", "10,00 zł/kg", UnitPrice.format(product("1001").copy(content = "49 g", price = 49)))
    }

    @Test
    fun allergensLocationAndPurchasePriceSurviveJsonAndOldData() {
        val bread = product(BREAD)
        assertEquals(setOf(Allergen.Gluten), bread.allergens)
        assertEquals("Piekarnia", bread.location)
        val custom = bread.copy(allergens = setOf(Allergen.Sesame, Allergen.Milk), location = "Alejka 9", purchasePrice = 300, withdrawn = true, content = "500 g")
        val back = productFromJson(custom.toJson())
        assertEquals(custom, back)
        // produkt zapisany przez poprzednią wersję (bez nowych pól) dostaje dane z katalogu
        val old = JSONObject(bread.toJson().toString()).apply { remove("allergens"); remove("location"); remove("purchasePrice") }
        val migrated = productFromJson(old)
        assertEquals(setOf(Allergen.Gluten), migrated.allergens)
        assertEquals(329, migrated.purchasePrice)
        assertEquals(34.1, bread.marginPercent!!, 0.1)
    }

    // ------------------------------------------------------------ Ceny: próg i rabaty ręczne

    @Test
    fun thresholdPromotionAndManualDiscounts() {
        val promo = Promotion("t1", "−10 zł od 100 zł", PromoKind.Threshold, bundleDiscount = 1000, minBasket = 10000)
        assertNull(shop.promotions.upsert(promo.copy(id = "")))
        assertNotNull("rabat większy niż próg", shop.promotions.upsert(promo.copy(id = "", bundleDiscount = 20000)))
        val ctx = PriceContext(false, listOf(promo), System.currentTimeMillis())
        val coffee = product(COFFEE) // 24,99
        val five = computeTotals(listOf(Line(1, coffee, 5)), ctx, emptyList(), emptyList(), emptyList(), emptyList(), false)
        assertEquals(1000, five.bundles.single { it.label == promo.name }.value)
        assertEquals(12495 - 1000, five.toPay)
        val four = computeTotals(listOf(Line(1, coffee, 4)), ctx, emptyList(), emptyList(), emptyList(), emptyList(), false)
        assertTrue("99,96 zł to poniżej progu 100 zł", four.bundles.isEmpty())

        val plain = PriceContext(false, emptyList(), System.currentTimeMillis())
        val percent = Line(2, coffee, 2, manualPercent = 10, manualReason = "uszkodzone opakowanie")
        assertEquals(4998 - 499, plain.total(percent))
        assertEquals("Rabat 10% (uszkodzone opakowanie)", plain.discounts(percent).single().first)
        assertEquals("rabat kwotowy nie większy niż wartość", 0, plain.total(Line(3, coffee, 1, manualAmount = 99999)))
    }

    // ------------------------------------------------------------ Lojalność

    @Test
    fun tiersPointsBirthdayAndStamps() {
        val now = at(2026, 12, 14)
        val sales = listOf(
            sale(1, Dates.addDays(now, -10), listOf(item(product(COFFEE), 10.0)), customer = PHONE),  // 249,90
            sale(2, Dates.addDays(now, -100), listOf(item(product(COFFEE), 40.0)), customer = PHONE), // za stara
        )
        val spent = Loyalty.spentRecently(PHONE, sales, now)
        assertEquals(24990, spent)
        assertEquals(Tier.Silver, Loyalty.tierFor(spent))
        assertEquals(Tier.Gold to 25010, Loyalty.toNextTier(spent))
        assertEquals(1, Loyalty.weekday(at(2026, 12, 14)))  // poniedziałek
        assertEquals(7, Loyalty.weekday(at(2026, 12, 13)))  // niedziela
        assertEquals(30, Loyalty.points(1050, 2, Tier.Silver, doubleDay = false))
        assertEquals(60, Loyalty.points(1050, 2, Tier.Silver, doubleDay = true))

        val c = Customer(PHONE, 0, 0, 0, 0, 0, birthday = "12-16")
        assertTrue(Loyalty.birthdayActive(c, now))
        assertFalse("już wykorzystany w tym roku", Loyalty.birthdayActive(c.copy(birthdayUsedYear = 2026), now))
        assertFalse("za tydzień", Loyalty.birthdayActive(c.copy(birthday = "12-22"), now))
        assertFalse(Loyalty.validBirthday("02-30"))
        assertTrue(Loyalty.validBirthday("02-29"))

        val lines = listOf(Line(1, product(COFFEE), 3), Line(2, product("2000000000114"), 2), Line(3, product(MILK), 5))
        assertEquals(5, Loyalty.stampsEarned(lines, "Kawa i herbata"))
        assertEquals("najtańsza w kategorii", "2000000000114", Loyalty.stampReward(shop.products.all, "Kawa i herbata")!!.code)

        shop.customers.join(PHONE)
        shop.customers.addStamps(PHONE, 7)
        shop.customers.setBirthday(PHONE, "05-01")
        shop.customers.setAllergens(PHONE, setOf(Allergen.Milk))
        shop.customers.load()
        val saved = shop.customers.find(PHONE)!!
        assertEquals(7, saved.stamps)
        assertEquals("05-01", saved.birthday)
        assertEquals(setOf(Allergen.Milk), saved.allergens)
    }

    @Test
    fun issuedCouponsAndPromoCodes() {
        val now = at(2026, 12, 14)
        val c = shop.issuedCoupons.issue("−5% na następne zakupy", 5, 0, 0, "scratch", now, "Kasa")
        assertTrue(c.code.startsWith("28") && Barcodes.ean13(c.code.take(12)) == c.code)
        assertNull(c.problem(now, null))
        assertNotNull("po terminie", c.problem(at(2027, 2, 1), null))
        shop.issuedCoupons.markUsed(listOf(c.code), 5)
        assertNotNull("drugi raz nie", shop.issuedCoupons.find(c.code)!!.problem(now, null))

        val named = shop.issuedCoupons.issue("Dla Pani Ani −10 zł", 0, 1000, 5000, "named", now, "Kierownik", phone = PHONE)
        assertNotNull("inna karta", named.problem(now, "500600700"))
        assertNull(named.problem(now, PHONE))
        assertEquals(listOf(named.code), shop.issuedCoupons.forCustomer(PHONE, now).map { it.code })

        assertNotNull("same cyfry", shop.issuedCoupons.addPromoCode("12345", "", 10, 0, 0, null, 0, now, "K"))
        assertNotNull("bez rabatu", shop.issuedCoupons.addPromoCode("ZERO", "", 0, 0, 0, null, 0, now, "K"))
        assertNull(shop.issuedCoupons.addPromoCode("lato10", "Lato", 10, 0, 0, "2026-12-31", 0, now, "K"))
        assertNotNull("dubel", shop.issuedCoupons.addPromoCode("LATO10", "", 10, 0, 0, null, 0, now, "K"))
        val code = shop.issuedCoupons.find("Lato10")!!
        repeat(5) { shop.issuedCoupons.markUsed(listOf("LATO10"), it) }
        assertNull("bez limitu użyć", shop.issuedCoupons.find("LATO10")!!.problem(now, null))
        assertEquals(10, code.toCoupon().percent)
    }

    @Test
    fun scratchCardAndLottery() {
        assertEquals("ten sam paragon = ta sama nagroda", ScratchCard.draw(42), ScratchCard.draw(42))
        val prizes = (1L..400L).map { ScratchCard.draw(it) }
        assertTrue(prizes.any { it.wins } && prizes.any { !it.wins })

        val now = at(2026, 12, 14)
        val sales = listOf(
            sale(1, at(2026, 12, 10), listOf(item(product(COFFEE))), lottery = "000001"),
            sale(2, at(2026, 12, 12), listOf(item(product(COFFEE))), lottery = "000002"),
            sale(3, at(2026, 12, 12), listOf(item(product(MILK)))),
            sale(4, at(2026, 12, 20), listOf(item(product(COFFEE))), lottery = "000004"),
        )
        val d = shop.lottery.draw(sales, "2026-12-11", "2026-12-14", "Kierownik", now, Random(1)).getOrThrow()
        assertEquals(2, d.saleNumber)
        assertEquals(1, d.tickets)
        assertTrue(shop.lottery.draw(sales, "2026-01-01", "2026-01-31", "K", now).isFailure)
    }

    // ------------------------------------------------------------ Magazyn

    @Test
    fun batchesExpiryWriteOffsAndPrices() {
        val now = System.currentTimeMillis()
        val today = Dates.dayKey(now)
        // jogurt: stan 20, dwie dostawy z datami
        assertNull(shop.receiveDelivery(YOGURT, 10.0, "", boss, Dates.dayKey(Dates.addDays(now, 1))))
        assertNull(shop.receiveDelivery(YOGURT, 5.0, "", boss, Dates.dayKey(Dates.addDays(now, 20))))
        assertNotNull("zła data", shop.receiveDelivery(YOGURT, 1.0, "", boss, "31.12.2026"))
        assertEquals(35.0, product(YOGURT).stock, 0.0)
        val expiring = Warehouse.expiring(shop.batches.all, shop.products.all, today, 2)
        assertEquals(1, expiring.size)
        assertEquals(1, expiring.single().daysLeft)
        assertEquals(10.0, expiring.single().left, 0.0)

        // sprzedaż schodzi od starszych: przy stanie 4 zostaje tylko część najnowszej partii
        shop.products.setStocks(mapOf(YOGURT to 4.0))
        val left = Warehouse.remaining(shop.batches.all, shop.products.all)
        assertEquals(1, left.size)
        assertEquals(4.0, left.single().left, 0.0)
        assertTrue(Warehouse.expiring(shop.batches.all, shop.products.all, today, 2).isEmpty())

        val w = shop.writeOff(MILK, 2.0, "Uszkodzony", boss).getOrThrow()
        assertEquals("po cenie zakupu", 2 * 249, w.value)
        assertEquals(22.0, product(MILK).stock, 0.0)
        assertTrue("ułamek sztuki", shop.writeOff(MILK, 0.5, "Inny", boss).isFailure)
        val card = Warehouse.stockCard(MILK, shop.moves.all, emptyList(), emptyList())
        assertEquals("Odpis", card.first().kind)

        assertNull(shop.setPrice(MILK, 379, "Kierownik", "panel"))
        assertEquals(349, shop.priceLog.all.last().oldPrice)
        assertEquals(379, product(MILK).price)
        assertEquals("cena z kartą zostaje niższa", 299, product(MILK).loyaltyPrice)
        shop.scheduledPrices.add(MILK, 359, today, "Kierownik")
        shop.scheduledPrices.add(MILK, 399, Dates.dayKey(Dates.addDays(now, 3)), "Kierownik")
        assertEquals(listOf("Mleko 3,2% 1 l: 3,59 zł"), shop.applyScheduledPrices(now))
        assertTrue("tylko raz", shop.applyScheduledPrices(now).isEmpty())
        assertEquals(359, product(MILK).price)

        assertEquals(399, Warehouse.changedPrice(349, 10, nines = true))  // 3,84 -> 3,99
        assertEquals(384, Warehouse.changedPrice(349, 10, nines = false))
        assertEquals(299, Warehouse.changedPrice(349, -10, nines = true)) // 3,14 -> 2,99
        val changed = shop.bulkPrice("Chemia", -10, true, boss).getOrThrow()
        assertEquals(4, changed)
        assertTrue(shop.bulkPrice("Chemia", 0, true, boss).isFailure)

        val copy = shop.duplicateProduct(MILK, "2000000009999", boss).getOrThrow()
        assertEquals(0.0, copy.stock, 0.0)
        assertTrue(shop.duplicateProduct(MILK, MILK, boss).isFailure)
    }

    // ------------------------------------------------------------ Raporty

    @Test
    fun reports() {
        val now = at(2026, 12, 16, 18) // środa
        val coffee = product(COFFEE)
        val milk = product(MILK)
        val sales = listOf(
            sale(1, at(2026, 12, 14, 9), listOf(item(coffee, 2.0)), cashier = "Anna"),
            sale(2, at(2026, 12, 15, 9), listOf(item(milk, 4.0)), cashier = "Anna", voids = 2, duration = 120_000),
            sale(3, at(2026, 12, 16, 17), listOf(item(coffee), item(milk)), cashier = "Ola"),
            sale(4, at(2026, 12, 8, 10), listOf(item(milk)), cashier = "Ola"),          // poprzedni tydzień (wt)
            sale(5, at(2026, 12, 16, 10), listOf(item(coffee, 9.0)), demo = true),       // demo się nie liczy
            sale(6, at(2026, 12, 16, 11), listOf(item(coffee, 9.0)), training = true),   // szkolenie też nie
        )
        val week = Analytics.weekCompare(sales, now)
        assertEquals(3, week.thisWeek.count)
        assertEquals(1, week.lastWeek.count)
        assertEquals(200.0, week.countChange!!, 0.01)

        val heat = Analytics.heatmap(sales, now)
        assertEquals(1, heat[0][9])
        assertEquals(1, heat[2][17])

        val from = at(2026, 12, 1, 0)
        val to = at(2026, 12, 31, 0)
        val cats = Analytics.byCategory(sales, shop.products.all, from, to)
        assertEquals(listOf("Kawa i herbata", "Nabiał"), cats.map { it.category })
        assertEquals(100.0, cats.sumOf { it.share }, 0.01)

        val margin = Analytics.margin(sales, shop.products.all, from, to)
        assertEquals(3 * (2499 - 1799), margin.first { it.code == COFFEE }.margin)

        val abc = Analytics.abc(sales, from, to)
        assertEquals('A', abc.first().klass)
        assertEquals(100.0, abc.last().cumulative, 0.01)

        val cashiers = Analytics.cashiers(sales, from, to)
        assertEquals(2, cashiers.first { it.name == "Anna" }.voids)

        val trend = Analytics.basketTrend(sales, now, 7)
        assertEquals(7, trend.size)
        assertEquals("2026-12-16", trend.last().day)
        assertEquals(1, trend.last().count)

        val slow = Analytics.slowMovers(sales, shop.products.all, now, 14)
        assertTrue(slow.none { it.code == COFFEE || it.code == MILK })
        assertTrue(slow.any { it.code == YOGURT })

        val forecast = Analytics.forecast(sales, shop.products.all, now, 14)
        val coffeeRow = forecast.first { it.code == COFFEE }
        assertEquals(3.0 / 14, coffeeRow.perDay, 1e-9)
        assertEquals(4.0 / (3.0 / 14), coffeeRow.daysLeft, 1e-6)

        val popular = Analytics.popularNoBarcode(listOf(sale(7, now, List(3) { item(product(BREAD)) } + item(product(LEMONS)))), shop.products.all, now, 4)
        assertEquals(listOf(BREAD, LEMONS), popular.take(2).map { it.code })
        assertEquals(4, popular.size)

        val summary = shop.sales.run { sales.forEach { add(it) }; summary(from, to, emptyList(), emptyList()) }
        assertEquals(4, summary.count)
        assertEquals(2, summary.demoCount)
    }

    @Test
    fun splitPaymentsCountPerMethod() {
        val s = sale(1, System.currentTimeMillis(), listOf(item(product(COFFEE))), method = "Płatność dzielona",
            payments = listOf(Amount("Gotówka", 1000), Amount("Karta płatnicza", 1499)))
        val back = SalesStore.saleFromJson(SalesStore.saleToJson(s.copy(lottery = "000001", receiptChoice = "none", scratchPrize = "−5%",
            scratchCode = "2800000000110", giftCardsSold = listOf("2600000000011"), changeVoucherCode = "2900000000011", changeVoucherAmount = 30,
            couponCodes = listOf("LATO10"), tier = "Srebro")))
        assertEquals(s.payments, back.payments)
        assertEquals("000001", back.lottery)
        assertEquals("none", back.receiptChoice)
        assertEquals(listOf("LATO10"), back.couponCodes)
        assertEquals(30, back.changeVoucherAmount)
        shop.sales.add(s)
        val day = Dates.startOfDay(System.currentTimeMillis())
        val m = shop.sales.summary(day, Dates.addDays(day, 1), emptyList(), emptyList()).methods
        assertEquals(1000, m.first { it.method == "Gotówka" }.total)
        assertEquals(1499, m.first { it.method == "Karta płatnicza" }.total)
    }

    // ------------------------------------------------------------ Biuro

    @Test
    fun openingHours() {
        val text = "pn-pt 7-21, sb 8:30-14, nd -"
        assertNotNull(OpeningHours.parse(text))
        assertNull(OpeningHours.parse("poniedziałek siódma"))
        assertNull("koniec przed początkiem", OpeningHours.parse("pn 21-7"))
        assertTrue(OpeningHours.isOpen(text, at(2026, 12, 14, 7, 0)))
        assertFalse(OpeningHours.isOpen(text, at(2026, 12, 14, 21, 0)))
        assertFalse("niedziela", OpeningHours.isOpen(text, at(2026, 12, 13, 12)))
        assertTrue(OpeningHours.isOpen(text, at(2026, 12, 19, 13, 59)))
        assertTrue("puste = zawsze", OpeningHours.isOpen("", at(2026, 12, 13, 3)))
        assertEquals("jutro 7:00", OpeningHours.nextOpening(text, at(2026, 12, 14, 22)))
        assertEquals("pn 7:00", OpeningHours.nextOpening(text, at(2026, 12, 19, 15)))
        assertEquals("dziś 7:00", OpeningHours.nextOpening(text, at(2026, 12, 15, 5)))
        assertTrue(OpeningHours.isOpen("codziennie 6:30-22", at(2026, 12, 13, 6, 30)))
    }

    @Test
    fun notesTasksAndBackups() {
        val now = System.currentTimeMillis()
        assertNotNull(shop.notes.add("  ", "Anna", now))
        assertNull(shop.notes.add("Dostawa pieczywa o 6:00", "Anna", now))
        assertEquals(1, shop.notes.all.size)

        val first = shop.tasks.autoGenerate(shop.products.all, emptyList(), now)
        assertEquals("kawa i cytryny mają mało towaru", 2, first)
        assertEquals("drugi raz tego samego dnia nic", 0, shop.tasks.autoGenerate(shop.products.all, emptyList(), now))
        val t = shop.tasks.all.first()
        assertTrue(shop.tasks.setDone(t.id, true, "Ola", now))
        assertEquals("Ola", shop.tasks.all.first().doneBy)

        val dir = tmp.newFolder("kopie")
        (1..9).forEach { AutoBackup.run(dir, "2026-12-%02d".format(it)) { "{}" } }
        assertNull("ten sam dzień drugi raz", AutoBackup.run(dir, "2026-12-09") { "{}" })
        assertEquals(AutoBackup.KEEP, AutoBackup.list(dir).size)
        assertEquals("kopia-2026-12-09.json", AutoBackup.list(dir).first().name)

        shop.crashLog.record(IllegalStateException("test"), "main")
        assertTrue(shop.crashLog.entries().single().text.contains("IllegalStateException"))
        shop.crashLog.clear()
        assertTrue(shop.crashLog.entries().isEmpty())
    }

    // ------------------------------------------------------------ Kasa pracownika

    @Test
    fun parkedReceiptsCashMovesAndShift() {
        val now = System.currentTimeMillis()
        val line = ParkedLine(MILK, 2, 0, null, 0, 0, "")
        repeat(ParkedStore.MAX) { assertTrue(shop.parked.park("Anna", listOf(line), null, 698, "", now).isSuccess) }
        assertTrue("najwyżej 5", shop.parked.park("Anna", listOf(line), null, 698, "", now).isFailure)
        assertTrue(shop.parked.park("Anna", emptyList(), null, 0, "", now).isFailure)
        val taken = shop.parked.take(shop.parked.all.first().id)!!
        assertEquals(MILK, taken.lines.single().code)
        assertEquals(ParkedStore.MAX - 1, shop.parked.all.size)

        val start = shop.cash.total
        shop.cash.payIn(12350)
        assertEquals(start + 12350, shop.cash.total)
        val out = shop.cash.payOut(5000)!!
        assertEquals(5000, out.cashTotal())
        assertNull("więcej niż w kasecie", shop.cash.payOut(10_000_000))

        val shift = shop.shifts.open("Anna", start, now - 60_000)
        assertEquals("druga zmiana się nie otwiera", shift.id, shop.shifts.open("Anna", 0, now).id)
        shop.cashMoves.add(true, 12350, "Wpłata drobnych", "Anna", now)
        shop.cashMoves.add(false, 5000, "Zakupy biurowe", "Anna", now)
        val sales = listOf(
            sale(1, now - 1000, listOf(item(product(COFFEE))), method = PaymentMethod.Cash.label, cashier = "Anna"),
            sale(2, now - 500, listOf(item(product(MILK))), method = PaymentMethod.Card.label, cashier = "Anna"),
            sale(3, now - 400, listOf(item(product(MILK))), method = "Płatność dzielona", cashier = "Anna",
                payments = listOf(Amount(PaymentMethod.Cash.label, 100), Amount(PaymentMethod.Card.label, 249))),
            sale(4, now - 300, listOf(item(product(MILK))), method = PaymentMethod.Cash.label, cashier = "Ola"),
        )
        shop.voids.add(VoidEntry(now, "Anna", false, "Mleko", 349, "pomyłka", ""))
        val report = ShiftReport.build(shift, sales, shop.cashMoves.all, shop.voids.all, now)
        assertEquals(3, report.receipts)
        assertEquals(2499 + 100, report.cash)
        assertEquals(349 + 249, report.card)
        assertEquals(1, report.voids)
        assertEquals(start + 2599 + 12350 - 5000, report.expectedCash)
        val closed = shop.shifts.close(shift.id, report.expectedCash, CashierMath.pieces(report.expectedCash - 120), now)!!
        assertEquals(-120, closed.difference)
        assertNull(shop.shifts.current("Anna"))
        assertEquals(1, shop.voids.lastHour(now))
    }

    // ------------------------------------------------------------ Listy zakupów, koszyk po restarcie, gry

    @Test
    fun shoppingListsAndBasketSnapshot() {
        val now = System.currentTimeMillis()
        val list = shop.shoppingLists.create(listOf(MILK to 2, BREAD to 1), shop.products.all, now).getOrThrow()
        assertTrue(list.code.startsWith("24") && Barcodes.ean13(list.code.take(12)) == list.code)
        assertEquals(list, shop.shoppingLists.find(list.code))
        assertTrue(shop.shoppingLists.create(listOf("000" to 1), shop.products.all, now).isFailure)
        val progress = ShoppingListStore.progress(list, listOf(Line(1, product(MILK), 1)))
        assertEquals(mapOf(MILK to 1, BREAD to 0), progress)

        val f = tmp.newFile("koszyk.json")
        val data = BasketSnapshot.Data(listOf(ParkedLine(MILK, 3, 0, 299, 0, 0, ""), ParkedLine(LEMONS, 0, 1250, null, 10, 0, "x")),
            PHONE, listOf("LATO10"), "EN", now - 60_000, now)
        BasketSnapshot.save(f, data)
        assertEquals(data, BasketSnapshot.restore(f, now + 1000))
        assertFalse("koszyk wraca tylko raz", f.exists())
        BasketSnapshot.save(f, data)
        assertNull("po 3 godzinach już nie", BasketSnapshot.restore(f, now + 3 * 3_600_000L))
        BasketSnapshot.save(f, data.copy(lines = emptyList()))
        assertFalse("pusty koszyk usuwa plik", f.exists())
    }

    @Test
    fun kidsGames() {
        val r = Random(7)
        repeat(30) {
            val q = KidsGames.changeQuestion(shop.products.all, r)
            assertTrue(q.price % 100 == 0 && q.paid > q.price && q.answer == q.paid - q.price)
            val s = KidsGames.sumQuestion(shop.products.all, r)
            assertTrue(s.items.size in 2..3 && s.items.all { it.third % 100 == 0 })
            val c = KidsGames.cheaperQuestion(r)
            val cheaper = if (c.answer == 0) c.a else c.b
            val other = if (c.answer == 0) c.b else c.a
            assertTrue(cheaper.perUnit < other.perUnit)
            assertNotEquals(c.a.label, c.b.label)
        }
        assertEquals(300, KidsGames.roundPrice(299))
        assertEquals(100, KidsGames.roundPrice(49))
        assertEquals(400, KidsGames.roundPrice(449))
        assertEquals(500, KidsGames.roundPrice(450))
    }

    @Test
    fun telegramPriceStatusAndLockCommands() {
        var locked = false
        val a = TelegramShopActions(shop, todayText = { "dziś" }, statusText = { "Kasa 1: czeka" },
            lockKiosk = { on -> locked = on; if (on) "zablokowana" else "odblokowana" })
        assertTrue(a.price("mleko").contains("3,49 zł"))
        assertTrue(a.price(MILK).contains("z kartą 2,99 zł"))
        assertTrue(a.price("nic takiego").startsWith("Nie znam"))
        assertTrue(a.setPrice("$MILK 3,79").startsWith("✅"))
        assertEquals(379, product(MILK).price)
        assertTrue("zła cena", a.setPrice("$MILK abc").startsWith("Nieprawidłowa"))
        assertTrue(a.setPrice("tylko-kod").startsWith("Napisz"))
        assertEquals("Kasa 1: czeka", a.status())
        assertEquals("zablokowana", a.lock(true)); assertTrue(locked)
        assertTrue(a.cash().contains("627,60 zł"))
        assertTrue(a.week().contains("Utarg"))
    }

    companion object {
        const val MILK = "2000000000015"
        const val YOGURT = "2000000000039"
        const val COFFEE = "2000000000107"
        const val WATER = "2000000000138"
        const val LEMONS = "4053"
        const val BREAD = "1002"
        const val PHONE = "600100200"
    }
}
