package pl.mostudio.kasa.data

/**
 * Dane startowe. Przy pierwszym uruchomieniu trafiają do pamięci tabletu,
 * potem produkty, ceny i stany zmienia się w panelu na laptopie.
 * Kody z prefiksem 200 to kody wewnętrzne sklepu (zakres 20–29 jest zarezerwowany
 * do użytku wewnętrznego), z poprawną cyfrą kontrolną. 28… = kupony, 29… = bony kaucyjne.
 */
object DefaultCatalog {

    const val STORE_NAME = "Sklep Mostudio"
    const val STORE_ADDRESS = "ul. Przykładowa 1, 00-001 Miasto"
    const val DEFAULT_PIN = "1234"

    val products = baseProducts().map { p ->
        val e = CatalogExtras.byCode[p.code] ?: return@map p
        p.copy(allergens = e.allergens, location = e.location, purchasePrice = e.purchase)
    }

    private fun baseProducts() = listOf(
        Product("2000000000015", "Mleko 3,2% 1 l", 349, "🥛", Vat.C, loyaltyPrice = 299, stock = 24.0, minStock = 6.0, category = "Nabiał", supplier = "Hurtownia nabiału"),
        Product("2000000000022", "Masło 82% 200 g", 799, "🧈", Vat.C, stock = 15.0, minStock = 5.0, category = "Nabiał", supplier = "Hurtownia nabiału"),
        Product("2000000000039", "Jogurt naturalny 400 g", 299, "🥣", Vat.C, stock = 20.0, minStock = 5.0, category = "Nabiał", supplier = "Hurtownia nabiału"),
        Product("2000000000046", "Ser żółty w plastrach 150 g", 549, "🧀", Vat.C, stock = 12.0, minStock = 4.0, category = "Nabiał", supplier = "Hurtownia nabiału"),
        Product("2000000000053", "Jaja L 10 szt.", 1199, "🥚", Vat.C, loyaltyPrice = 999, stock = 10.0, minStock = 4.0, category = "Nabiał", supplier = "Hurtownia nabiału"),
        Product("2000000000060", "Makaron spaghetti 500 g", 429, "🍝", Vat.C, stock = 30.0, minStock = 5.0, category = "Produkty sypkie", supplier = "Hurtownia spożywcza"),
        Product("2000000000077", "Ryż biały 1 kg", 599, "🍚", Vat.C, stock = 20.0, minStock = 5.0, category = "Produkty sypkie", supplier = "Hurtownia spożywcza"),
        Product("2000000000084", "Mąka pszenna 1 kg", 329, "🌾", Vat.C, stock = 20.0, minStock = 5.0, category = "Produkty sypkie", supplier = "Hurtownia spożywcza"),
        Product("2000000000091", "Cukier biały 1 kg", 449, "🧂", Vat.C, stock = 25.0, minStock = 5.0, category = "Produkty sypkie", supplier = "Hurtownia spożywcza"),
        Product("2000000000107", "Kawa mielona 500 g", 2499, "☕", Vat.C, loyaltyPrice = 1999, stock = 4.0, minStock = 5.0, category = "Kawa i herbata", supplier = "Hurtownia spożywcza"),
        Product("2000000000114", "Herbata czarna 100 torebek", 1299, "🍵", Vat.C, stock = 10.0, minStock = 3.0, category = "Kawa i herbata", supplier = "Hurtownia spożywcza"),
        Product("2000000000121", "Czekolada mleczna 100 g", 499, "🍫", Vat.C, promo = Promo.SecondHalfPrice, stock = 30.0, minStock = 8.0, category = "Słodycze i przekąski", supplier = "Hurtownia spożywcza"),
        Product("2000000000138", "Woda mineralna 1,5 l", 199, "💧", Vat.C, promo = Promo.SecondHalfPrice, deposit = 50, stock = 48.0, minStock = 12.0, category = "Napoje", supplier = "Hurtownia napojów"),
        Product("2000000000145", "Sok pomarańczowy 1 l (karton)", 599, "🧃", Vat.C, stock = 15.0, minStock = 4.0, category = "Napoje", supplier = "Hurtownia napojów"),
        Product("2000000000152", "Napój gazowany cola 2 l", 649, "🥤", Vat.A, deposit = 50, stock = 18.0, minStock = 6.0, category = "Napoje", supplier = "Hurtownia napojów"),
        Product("2000000000169", "Piwo jasne 0,5 l (puszka)", 399, "🍺", Vat.A, ageRestricted = true, deposit = 50, stock = 36.0, minStock = 12.0, category = "Alkohol", supplier = "Hurtownia napojów"),
        Product("2000000000176", "Wino czerwone wytrawne 0,75 l", 2499, "🍷", Vat.A, ageRestricted = true, stock = 6.0, minStock = 2.0, category = "Alkohol", supplier = "Hurtownia napojów"),
        Product("2000000000183", "Chipsy solone 140 g", 599, "🥔", Vat.C, stock = 20.0, minStock = 5.0, category = "Słodycze i przekąski", supplier = "Hurtownia spożywcza"),
        Product("2000000000190", "Płatki owsiane 500 g", 349, "🥣", Vat.C, stock = 12.0, minStock = 4.0, category = "Produkty sypkie", supplier = "Hurtownia spożywcza"),
        Product("2000000000206", "Pasta do zębów 100 ml", 899, "🪥", Vat.A, stock = 10.0, minStock = 3.0, category = "Chemia", supplier = "Hurtownia chemii"),
        Product("2000000000213", "Szampon 400 ml", 1299, "🧴", Vat.A, stock = 8.0, minStock = 3.0, category = "Chemia", supplier = "Hurtownia chemii"),
        Product("2000000000220", "Papier toaletowy 8 rolek", 1499, "🧻", Vat.A, loyaltyPrice = 1199, stock = 10.0, minStock = 4.0, category = "Chemia", supplier = "Hurtownia chemii"),
        Product("2000000000237", "Płyn do naczyń 1 l", 699, "🧽", Vat.A, stock = 8.0, minStock = 3.0, category = "Chemia", supplier = "Hurtownia chemii"),
        Product("2000000000244", "Torba papierowa", 50, "🛍️", Vat.A, isBag = true, stock = 100.0, minStock = 20.0, category = "Torby", supplier = "Hurtownia spożywcza"),
        Product("2000000000251", "Torba wielorazowa", 299, "👜", Vat.A, isBag = true, stock = 30.0, minStock = 10.0, category = "Torby", supplier = "Hurtownia spożywcza"),
        // Bez kodu kreskowego — wybierane z ekranu
        Product("4011", "Banany", 599, "🍌", Vat.C, SaleUnit.Kilogram, hasBarcode = false, stock = 15.0, minStock = 3.0, category = "Owoce i warzywa", supplier = "Dostawca warzyw"),
        Product("4131", "Jabłka", 349, "🍎", Vat.C, SaleUnit.Kilogram, loyaltyPrice = 299, hasBarcode = false, stock = 25.0, minStock = 5.0, category = "Owoce i warzywa", supplier = "Dostawca warzyw"),
        Product("4087", "Pomidory", 899, "🍅", Vat.C, SaleUnit.Kilogram, hasBarcode = false, stock = 10.0, minStock = 3.0, category = "Owoce i warzywa", supplier = "Dostawca warzyw"),
        Product("4072", "Ziemniaki", 249, "🥔", Vat.C, SaleUnit.Kilogram, hasBarcode = false, stock = 40.0, minStock = 10.0, category = "Owoce i warzywa", supplier = "Dostawca warzyw"),
        Product("4562", "Marchew", 299, "🥕", Vat.C, SaleUnit.Kilogram, hasBarcode = false, stock = 15.0, minStock = 3.0, category = "Owoce i warzywa", supplier = "Dostawca warzyw"),
        Product("4663", "Cebula", 299, "🧅", Vat.C, SaleUnit.Kilogram, hasBarcode = false, stock = 15.0, minStock = 3.0, category = "Owoce i warzywa", supplier = "Dostawca warzyw"),
        Product("4062", "Ogórki", 699, "🥒", Vat.C, SaleUnit.Kilogram, hasBarcode = false, stock = 8.0, minStock = 3.0, category = "Owoce i warzywa", supplier = "Dostawca warzyw"),
        Product("4053", "Cytryny", 999, "🍋", Vat.C, SaleUnit.Kilogram, hasBarcode = false, stock = 2.0, minStock = 3.0, category = "Owoce i warzywa", supplier = "Dostawca warzyw"),
        Product("1001", "Bułka pszenna", 49, "🥖", Vat.C, hasBarcode = false, stock = 60.0, minStock = 15.0, category = "Pieczywo", supplier = "Piekarnia"),
        Product("1002", "Chleb wiejski", 499, "🍞", Vat.C, hasBarcode = false, stock = 15.0, minStock = 4.0, category = "Pieczywo", supplier = "Piekarnia"),
        Product("1003", "Rogal maślany", 129, "🥐", Vat.C, hasBarcode = false, stock = 20.0, minStock = 5.0, category = "Pieczywo", supplier = "Piekarnia"),
        Product("1004", "Bagietka", 299, "🥖", Vat.C, hasBarcode = false, stock = 12.0, minStock = 3.0, category = "Pieczywo", supplier = "Piekarnia"),
    )

    val coupons = listOf(
        Coupon(Barcodes.ean13("280000000001"), "−10% na całe zakupy", "💚", percent = 10, loyaltyOnly = true),
        Coupon(Barcodes.ean13("280000000002"), "−5 zł przy zakupach od 40 zł", "🎟️", amount = 500, minBasket = 4000),
        Coupon(Barcodes.ean13("280000000003"), "−20 zł przy zakupach od 150 zł", "🎁", amount = 2000, minBasket = 15000, loyaltyOnly = true),
        Coupon(Barcodes.ean13("280000000004"), "−5% na wszystko", "🏷️", percent = 5),
    )

    val employees = listOf(Employee("e1", "Kierownik", DEFAULT_PIN, Role.Manager))

    /** Nagrody za punkty z karty stałego klienta. */
    val rewards = listOf(
        Reward("r1", "Czekolada gratis", "🍫", 120, productCode = "2000000000121"),
        Reward("r2", "Torba wielorazowa gratis", "👜", 150, productCode = "2000000000251"),
        Reward("r3", "−5 zł na zakupy", "💵", 200, amount = 500),
        Reward("r4", "−15 zł na zakupy", "💰", 500, amount = 1500),
        Reward("r5", "Kawa mielona gratis", "☕", 700, productCode = "2000000000107"),
    )

    /** Przykładowe promocje przy pierwszym uruchomieniu (daty liczone od dziś). */
    fun promotions(now: Long): List<Promotion> {
        val today = Dates.dayKey(now)
        val in30 = Dates.dayKey(Dates.addDays(now, 30))
        return listOf(
            Promotion("p1", "3 za 2 na jogurty", PromoKind.MultiBuy, productCodes = listOf("2000000000039"), buy = 3, pay = 2),
            Promotion("p2", "Happy hours: pieczywo −30%", PromoKind.Percent, category = "Pieczywo", percent = 30, hourFrom = 19, hourTo = 21),
            Promotion("p3", "Zestaw śniadaniowy: mleko + płatki", PromoKind.Bundle,
                productCodes = listOf("2000000000015", "2000000000190"), bundleDiscount = 150),
            Promotion("p4", "Owoce i warzywa −15% z kartą", PromoKind.Percent, category = "Owoce i warzywa", percent = 15, loyaltyOnly = true),
            Promotion("p5", "Chemia −10%", PromoKind.Percent, category = "Chemia", percent = 10, validFrom = today, validTo = in30),
            Promotion("p6", "Zestaw kanapkowy: masło + chleb", PromoKind.Bundle,
                productCodes = listOf("2000000000022", "1002"), bundleDiscount = 100),
        )
    }
}
