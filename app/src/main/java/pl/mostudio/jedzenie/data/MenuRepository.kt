package pl.mostudio.jedzenie.data

/** Przykładowe menu. Docelowo dane mogą przychodzić z API restauracji. */
object MenuRepository {

    const val RESTAURANT_NAME = "Smaczna Kuchnia"
    const val FREE_DELIVERY_FROM: Grosze = 8000
    const val DELIVERY_FEE: Grosze = 799

    /** Kody rabatowe: kod -> procent rabatu. */
    val promoCodes: Map<String, Int> = mapOf(
        "TABLET10" to 10,
        "WITAJ15" to 15,
    )

    val categories = listOf(
        Category("pizza", "Pizza", "🍕"),
        Category("burgers", "Burgery", "🍔"),
        Category("pierogi", "Pierogi", "🥟"),
        Category("salads", "Sałatki", "🥗"),
        Category("soups", "Zupy", "🍲"),
        Category("desserts", "Desery", "🍰"),
        Category("drinks", "Napoje", "🥤"),
    )

    private val pizzaSize = OptionGroup(
        id = "pizza_size", name = "Rozmiar", multiChoice = false,
        options = listOf(
            DishOption("s30", "30 cm"),
            DishOption("s40", "40 cm", 900),
            DishOption("s50", "50 cm", 1800),
        ),
    )
    private val pizzaExtras = OptionGroup(
        id = "pizza_extras", name = "Dodatki", multiChoice = true,
        options = listOf(
            DishOption("x_cheese", "Podwójny ser", 500),
            DishOption("x_jalapeno", "Jalapeño", 400),
            DishOption("x_mushrooms", "Pieczarki", 400),
            DishOption("x_olives", "Oliwki", 400),
        ),
    )
    private val burgerSide = OptionGroup(
        id = "burger_side", name = "Dodatek", multiChoice = false,
        options = listOf(
            DishOption("side_none", "Bez dodatku"),
            DishOption("side_fries", "Frytki", 900),
            DishOption("side_sweet", "Frytki z batatów", 1200),
            DishOption("side_salad", "Mała sałatka", 900),
        ),
    )
    private val burgerExtras = OptionGroup(
        id = "burger_extras", name = "Dodatki do burgera", multiChoice = true,
        options = listOf(
            DishOption("b_bacon", "Bekon", 500),
            DishOption("b_cheddar", "Cheddar", 400),
            DishOption("b_egg", "Jajko sadzone", 400),
        ),
    )
    private val pierogiStyle = OptionGroup(
        id = "pierogi_style", name = "Sposób podania", multiChoice = false,
        options = listOf(
            DishOption("boiled", "Gotowane"),
            DishOption("fried", "Smażone", 200),
        ),
    )
    private val drinkSize = OptionGroup(
        id = "drink_size", name = "Pojemność", multiChoice = false,
        options = listOf(
            DishOption("d330", "0,33 l"),
            DishOption("d500", "0,5 l", 300),
        ),
    )

    val dishes = listOf(
        // Pizza
        Dish("margherita", "pizza", "Margherita", "Sos pomidorowy, mozzarella, świeża bazylia.",
            2990, "🍕", listOf("wege"), listOf(pizzaSize, pizzaExtras), popular = true),
        Dish("pepperoni", "pizza", "Pepperoni", "Sos pomidorowy, mozzarella, pikantne salami pepperoni.",
            3490, "🍕", listOf("ostre"), listOf(pizzaSize, pizzaExtras), popular = true),
        Dish("capricciosa", "pizza", "Capricciosa", "Szynka, pieczarki, mozzarella, sos pomidorowy.",
            3390, "🍕", optionGroups = listOf(pizzaSize, pizzaExtras)),
        Dish("quattro", "pizza", "Quattro Formaggi", "Mozzarella, gorgonzola, parmezan, ricotta.",
            3690, "🍕", listOf("wege"), listOf(pizzaSize, pizzaExtras)),
        // Burgery
        Dish("classic", "burgers", "Burger Klasyczny", "Wołowina 180 g, sałata, pomidor, ogórek, sos domowy.",
            3290, "🍔", optionGroups = listOf(burgerSide, burgerExtras), popular = true),
        Dish("bbq", "burgers", "Burger BBQ", "Wołowina 180 g, bekon, cheddar, cebula prażona, sos BBQ.",
            3690, "🍔", optionGroups = listOf(burgerSide, burgerExtras)),
        Dish("chicken", "burgers", "Chrupiący Kurczak", "Panierowany kurczak, coleslaw, sos miodowo-musztardowy.",
            3190, "🍗", optionGroups = listOf(burgerSide, burgerExtras)),
        Dish("vegeburger", "burgers", "Burger Wege", "Kotlet z ciecierzycy, hummus, rukola, pomidor.",
            2990, "🌱", listOf("wege"), listOf(burgerSide, burgerExtras)),
        // Pierogi
        Dish("ruskie", "pierogi", "Pierogi ruskie", "10 szt., ziemniaki, twaróg, cebulka. Podawane ze skwarkami.",
            2590, "🥟", optionGroups = listOf(pierogiStyle), popular = true),
        Dish("mieso", "pierogi", "Pierogi z mięsem", "10 szt., farsz wieprzowo-wołowy, cebulka.",
            2790, "🥟", optionGroups = listOf(pierogiStyle)),
        Dish("kapusta", "pierogi", "Pierogi z kapustą i grzybami", "10 szt., kiszona kapusta, grzyby leśne.",
            2690, "🥟", listOf("wege"), listOf(pierogiStyle)),
        // Sałatki
        Dish("cezar", "salads", "Sałatka Cezar", "Sałata rzymska, kurczak, grzanki, parmezan, sos cezar.",
            2890, "🥗"),
        Dish("grecka", "salads", "Sałatka grecka", "Pomidor, ogórek, oliwki, feta, czerwona cebula.",
            2490, "🥗", listOf("wege")),
        // Zupy
        Dish("zurek", "soups", "Żurek", "Na zakwasie, z białą kiełbasą i jajkiem. Podawany w chlebie.",
            1990, "🍲", popular = true),
        Dish("pomidorowa", "soups", "Pomidorowa", "Z makaronem i świeżą bazylią.",
            1490, "🍅", listOf("wege")),
        Dish("rosol", "soups", "Rosół", "Domowy, z makaronem i marchewką.",
            1590, "🍜"),
        // Desery
        Dish("sernik", "desserts", "Sernik", "Klasyczny sernik krakowski.", 1490, "🍰"),
        Dish("szarlotka", "desserts", "Szarlotka na ciepło", "Z gałką lodów waniliowych.", 1690, "🥧", popular = true),
        Dish("lody", "desserts", "Lody (3 gałki)", "Wanilia, czekolada, truskawka.", 1290, "🍨"),
        // Napoje
        Dish("cola", "drinks", "Cola", "Schłodzona.", 790, "🥤", optionGroups = listOf(drinkSize)),
        Dish("lemoniada", "drinks", "Lemoniada", "Domowa, cytryna i mięta.", 1190, "🍋", optionGroups = listOf(drinkSize)),
        Dish("woda", "drinks", "Woda mineralna", "Gazowana lub niegazowana.", 590, "💧", optionGroups = listOf(drinkSize)),
        Dish("kawa", "drinks", "Kawa latte", "Podwójne espresso z mlekiem.", 1290, "☕"),
    )
}
