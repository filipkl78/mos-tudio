package pl.mostudio.kasa.data

/**
 * Przykładowy asortyment. Kody z prefiksem 200 to kody wewnętrzne sklepu
 * (zakres 20–29 jest zarezerwowany do użytku wewnętrznego), z poprawną cyfrą kontrolną.
 */
object Catalog {

    const val STORE_NAME = "Sklep Mostudio"
    const val STORE_ADDRESS = "ul. Przykładowa 1, 00-001 Miasto"

    /** PIN obsługi (tryb demo). */
    const val STAFF_PIN = "1234"

    val barcoded = listOf(
        Product("2000000000015", "Mleko 3,2% 1 l", 349, "🥛", Vat.C, loyaltyPrice = 299),
        Product("2000000000022", "Masło 82% 200 g", 799, "🧈", Vat.C),
        Product("2000000000039", "Jogurt naturalny 400 g", 299, "🥣", Vat.C, promo = Promo.SecondHalfPrice),
        Product("2000000000046", "Ser żółty w plastrach 150 g", 549, "🧀", Vat.C),
        Product("2000000000053", "Jaja L 10 szt.", 1199, "🥚", Vat.C, loyaltyPrice = 999),
        Product("2000000000060", "Makaron spaghetti 500 g", 429, "🍝", Vat.C),
        Product("2000000000077", "Ryż biały 1 kg", 599, "🍚", Vat.C),
        Product("2000000000084", "Mąka pszenna 1 kg", 329, "🌾", Vat.C),
        Product("2000000000091", "Cukier biały 1 kg", 449, "🧂", Vat.C),
        Product("2000000000107", "Kawa mielona 500 g", 2499, "☕", Vat.C, loyaltyPrice = 1999),
        Product("2000000000114", "Herbata czarna 100 torebek", 1299, "🍵", Vat.C),
        Product("2000000000121", "Czekolada mleczna 100 g", 499, "🍫", Vat.C, promo = Promo.SecondHalfPrice),
        Product("2000000000138", "Woda mineralna 1,5 l", 199, "💧", Vat.C, promo = Promo.SecondHalfPrice),
        Product("2000000000145", "Sok pomarańczowy 1 l", 599, "🧃", Vat.C),
        Product("2000000000152", "Napój gazowany cola 2 l", 649, "🥤", Vat.A),
        Product("2000000000169", "Piwo jasne 0,5 l", 399, "🍺", Vat.A, ageRestricted = true),
        Product("2000000000176", "Wino czerwone wytrawne 0,75 l", 2499, "🍷", Vat.A, ageRestricted = true),
        Product("2000000000183", "Chipsy solone 140 g", 599, "🥔", Vat.C),
        Product("2000000000190", "Płatki owsiane 500 g", 349, "🥣", Vat.C),
        Product("2000000000206", "Pasta do zębów 100 ml", 899, "🪥", Vat.A),
        Product("2000000000213", "Szampon 400 ml", 1299, "🧴", Vat.A),
        Product("2000000000220", "Papier toaletowy 8 rolek", 1499, "🧻", Vat.A, loyaltyPrice = 1199),
        Product("2000000000237", "Płyn do naczyń 1 l", 699, "🧽", Vat.A),
        Product("2000000000244", "Torba papierowa", 50, "🛍️", Vat.A, isBag = true),
        Product("2000000000251", "Torba wielorazowa", 299, "👜", Vat.A, isBag = true),
    )

    /** Produkty bez kodu kreskowego — wybierane z ekranu (owoce, warzywa, pieczywo). */
    val noBarcode = listOf(
        Product("4011", "Banany", 599, "🍌", Vat.C, SaleUnit.Kilogram, hasBarcode = false),
        Product("4131", "Jabłka", 349, "🍎", Vat.C, SaleUnit.Kilogram, loyaltyPrice = 299, hasBarcode = false),
        Product("4087", "Pomidory", 899, "🍅", Vat.C, SaleUnit.Kilogram, hasBarcode = false),
        Product("4072", "Ziemniaki", 249, "🥔", Vat.C, SaleUnit.Kilogram, hasBarcode = false),
        Product("4562", "Marchew", 299, "🥕", Vat.C, SaleUnit.Kilogram, hasBarcode = false),
        Product("4663", "Cebula", 299, "🧅", Vat.C, SaleUnit.Kilogram, hasBarcode = false),
        Product("4062", "Ogórki", 699, "🥒", Vat.C, SaleUnit.Kilogram, hasBarcode = false),
        Product("4053", "Cytryny", 999, "🍋", Vat.C, SaleUnit.Kilogram, hasBarcode = false),
        Product("1001", "Bułka pszenna", 49, "🥖", Vat.C, hasBarcode = false),
        Product("1002", "Chleb wiejski", 499, "🍞", Vat.C, hasBarcode = false),
        Product("1003", "Rogal maślany", 129, "🥐", Vat.C, hasBarcode = false),
        Product("1004", "Bagietka", 299, "🥖", Vat.C, hasBarcode = false),
    )

    val all: List<Product> = barcoded + noBarcode
    val bags: List<Product> = barcoded.filter { it.isBag }

    fun findByCode(code: String): Product? = all.firstOrNull { it.code == code.trim() }
}
