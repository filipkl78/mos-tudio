package pl.mostudio.kasa.data

import org.junit.Assert.assertEquals
import org.junit.Test
import java.util.Calendar

/** Ceny, promocje, zestawy, kupony, nagrody, bony, karty podarunkowe, zaokrąglenie i VAT — bez Androida. */
class PricingTest {
    private fun check(name: String, actual: Any?, expected: Any?) = assertEquals(name, expected, actual)

    private fun at(hour: Int, minute: Int = 0): Long = Calendar.getInstance().apply {
        set(2026, Calendar.DECEMBER, 14, hour, minute, 0); set(Calendar.MILLISECOND, 0)
    }.timeInMillis

    @Test
    fun pricingScenarios() {
    val milk = Product("M", "Mleko", 349, "🥛", Vat.C, loyaltyPrice = 299, category = "Nabiał")
    val yog = Product("J", "Jogurt", 299, "🥣", Vat.C, category = "Nabiał")
    val oats = Product("P", "Płatki", 349, "🥣", Vat.C, category = "Produkty sypkie")
    val bread = Product("B", "Chleb", 499, "🍞", Vat.C, category = "Pieczywo")
    val cola = Product("C", "Cola", 649, "🥤", Vat.A, deposit = 50, category = "Napoje")
    val apples = Product("A", "Jabłka", 349, "🍎", Vat.C, SaleUnit.Kilogram, loyaltyPrice = 299, category = "Owoce i warzywa")
    val water = Product("W", "Woda", 199, "💧", Vat.C, promo = Promo.SecondHalfPrice, deposit = 50)

    val promos = listOf(
        Promotion("p1", "3 za 2 na jogurty", PromoKind.MultiBuy, productCodes = listOf("J"), buy = 3, pay = 2),
        Promotion("p2", "Happy hours: pieczywo −30%", PromoKind.Percent, category = "Pieczywo", percent = 30, hourFrom = 19, hourTo = 21),
        Promotion("p3", "Zestaw: mleko + płatki", PromoKind.Bundle, productCodes = listOf("M", "P"), bundleDiscount = 150),
        Promotion("p4", "Owoce −15% z kartą", PromoKind.Percent, category = "Owoce i warzywa", percent = 15, loyaltyOnly = true),
        Promotion("p5", "Wyłączona", PromoKind.Percent, category = "Nabiał", percent = 50, active = false),
    )

    // 1) 3 za 2: 4 jogurty -> jeden gratis (3 + 1)
    val c1 = PriceContext(false, promos, at(12))
    check("3 za 2 przy 4 sztukach", c1.discounts(Line(1, yog, 4)), listOf("3 za 2 na jogurty" to 299))
    check("3 za 2 przy 2 sztukach — brak", c1.discounts(Line(1, yog, 2)), emptyList<Pair<String, Int>>())

    // 2) Happy hours: 19:30 działa, 18:00 nie
    check("happy hours 19:30", PriceContext(false, promos, at(19, 30)).discounts(Line(1, bread, 2)), listOf("Happy hours: pieczywo −30%" to 299))
    check("happy hours 18:00 — brak", PriceContext(false, promos, at(18)).discounts(Line(1, bread, 2)), emptyList<Pair<String, Int>>())
    check("happy hours 21:00 — już nie", PriceContext(false, promos, at(21)).discounts(Line(1, bread, 1)), emptyList<Pair<String, Int>>())

    // 3) Cena z kartą + promocja tylko z kartą na wagę (1,5 kg jabłek)
    val apl = Line(1, apples, grams = 1500)
    val withCard = PriceContext(true, promos, at(12)).discounts(apl)
    // zwykła 524 (3,49×1,5=5,235->524), z kartą 449 (2,99×1,5=4,485->449 po zaokrągleniu) => −75; potem −15% z 449 = 67
    check("jabłka z kartą: rabaty", withCard, listOf("Cena z kartą" to 75, "Owoce −15% z kartą" to 67))
    check("jabłka bez karty: brak", PriceContext(false, promos, at(12)).discounts(apl), emptyList<Pair<String, Int>>())

    // 4) Wyłączona promocja nie działa
    check("wyłączona promocja", PriceContext(false, promos, at(12)).discounts(Line(1, milk, 1)), emptyList<Pair<String, Int>>())

    // 5) Zestaw: 2 mleka + 1 płatki = 1 komplet
    val lines5 = listOf(Line(1, milk, 2), Line(2, oats, 1))
    val t5 = computeTotals(lines5, PriceContext(false, promos, at(12)), emptyList(), emptyList(), emptyList(), emptyList(), false)
    check("zestaw: 1 komplet", t5.bundles, listOf(Amount("Zestaw: mleko + płatki", 150)))
    check("zestaw: do zapłaty", t5.toPay, 349 * 2 + 349 - 150)

    // 6) Kupon −10% liczony po zestawie, kaucja, bon, karta podarunkowa, zaokrąglenie
    val coupon = Coupon("K", "−10%", percent = 10)
    val voucher = Voucher(3, "V", 300, 6, 0)
    val gift = GiftCard(1, "G", 5000, 500, 0, "test")
    val lines6 = listOf(Line(1, milk, 1), Line(2, oats, 1), Line(3, cola, 2))
    val t6 = computeTotals(lines6, PriceContext(false, promos, at(12)), listOf(coupon), emptyList(), listOf(voucher), listOf(gift), true)
    val afterBundle = 349 + 349 + 649 * 2 - 150          // 1846
    check("kupon −10% od kwoty po zestawie", t6.couponDiscount, afterBundle / 10)   // 184
    check("kaucja 2 × 0,50", t6.deposits, 100)
    val beforePay = afterBundle - afterBundle / 10 + 100  // 1762
    check("bon 3,00 wykorzystany w całości", t6.voucherTotal, 300)
    check("karta podarunkowa 5,00", t6.giftCardTotal, 500)
    check("przed zaokrągleniem", t6.beforeDonation, beforePay - 800)          // 962
    check("zaokrąglenie do pełnych zł", t6.donation, 38)
    check("do zapłaty", t6.toPay, 1000)
    check("suma VAT brutto = wartość produktów", t6.vat.sumOf { it.gross }, t6.productsTotal)

    // 7) Bon większy niż zakupy -> reszta na nowym bonie; zaokrąglenie przy 0 zł nie dolicza nic
    val big = Voucher(4, "V2", 2000, 40, 0)
    val t7 = computeTotals(listOf(Line(1, water, 1)), PriceContext(false, promos, at(12)), emptyList(), emptyList(), listOf(big), emptyList(), true)
    check("bon: wykorzystano 2,49", t7.voucherTotal, 249)
    check("bon: reszta 17,51", t7.voucherRemainder, 1751)
    check("bon: zaokrąglenie przy 0 zł", t7.donation, 0)
    check("bon: do zapłaty 0", t7.toPay, 0)

    // 8) Nagrody: produkt gratis i rabat kwotowy
    val freeLine = Line(1, oats, 1, rewardId = "r5")
    check("nagroda-produkt gratis", PriceContext(false, promos, at(12)).total(freeLine), 0)
    val reward = Reward("r3", "−5 zł", "💵", 200, amount = 500)
    val t8 = computeTotals(listOf(Line(1, bread, 1), freeLine), PriceContext(false, promos, at(12)), emptyList(), listOf(reward), emptyList(), emptyList(), false)
    check("nagroda −5 zł (max do wartości)", t8.rewards, listOf(Amount("Nagroda: −5 zł", 499)))
    check("nagrody: do zapłaty", t8.toPay, 0)

    // 9) Krótka data −30% zastępuje promocje (3 za 2 nie liczy tej sztuki)
    val label = ShortDateLabel("27", "J", 30, 0)
    check("krótka data −30%", PriceContext(false, promos, at(12)).discounts(Line(1, yog, 1, shortDate = label)), listOf("Krótka data −30%" to 89))

    // 10) Drugi 50% taniej (legacy) i zaokrąglenia
    check("drugi −50% przy 3 szt.", PriceContext(false, promos, at(12)).discounts(Line(1, water, 3)), listOf("Drugi 50% taniej" to 99))
    check("zaokrąglenie 9,62 -> +0,38", roundUpDonation(962), 38)
    check("zaokrąglenie 10,00 -> +1,00", roundUpDonation(1000), 100)
    check("zaokrąglenie 0 -> 0", roundUpDonation(0), 0)

    // 11) Udziały do zwrotów sumują się do wartości po rabatach
    val shares = paidShares(lines6, PriceContext(false, promos, at(12)), t6.globalDiscount)
    check("udziały zapłaty = produkty po rabatach (co do grosza)", shares.sum(), t6.productsTotal)
    check("podział proporcjonalny sumuje się", splitProportionally(7, listOf(1, 1, 1)).sum(), 7)
    check("podział proporcjonalny przy zerach", splitProportionally(5, listOf(0, 0)), listOf(0, 0))

    // 12) NIP
    check("NIP poprawny", isValidNip("5260250995"), true)
    check("NIP zła suma kontrolna", isValidNip("5260250990"), false)
    check("format NIP", formatNip("5260250995"), "526-025-09-95")

    }
}
