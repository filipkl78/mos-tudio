package pl.mostudio.kasa.data

/** Polecenia z Telegrama na danych sklepu: zamówienie braków u dostawców, lista braków, sprzedaż dzisiaj. */
class TelegramShopActions(
    private val shop: ShopData,
    private val todayText: () -> String,
    private val statusText: () -> String = { "Kasa działa." },
    private val lockKiosk: (Boolean) -> String = { "Nie można" },
    private val now: () -> Long = { System.currentTimeMillis() },
) : ShopActions {
    private val who = Employee("telegram", "Telegram (kierownik)", "", Role.Manager)

    private fun openOrderCodes(): Set<String> =
        shop.orders.all.filter { it.status != OrderStatus.Received }.flatMap { o -> o.lines.map { it.code } }.toSet()

    override fun orderLowStock(): String {
        val created = shop.createOrdersFromLowStock(who)
        if (created.isEmpty()) return "Nie ma nic do zamówienia — braki są już zamówione albo towaru wystarcza."
        created.forEach { shop.markOrdered(it.id, who) }
        shop.audit.add(who.name, "Zamówiono towar z Telegrama (zamówień: ${created.size})", "telegram")
        return "✅ Zamówiono towar:\n" + created.joinToString("\n") { o ->
            "• ${o.supplier}: " + o.lines.joinToString(", ") { l -> "${l.name} × ${formatAmount(l.quantity, l.weighed)}" }
        } + "\n\nGdy dostawa przyjedzie: panel → Zamówienia → Przyjmij (stany same wzrosną)."
    }

    override fun lowStock(): Pair<String, Boolean> {
        val low = shop.products.all.filter { it.isLowStock && !it.isBag }
        if (low.isEmpty()) return "Wszystkiego wystarcza 👍" to false
        val ordered = openOrderCodes()
        val text = "📦 Kończy się:\n" + low.joinToString("\n") { p ->
            "• ${p.name}: ${formatAmount(p.stock, p.unit == SaleUnit.Kilogram)}" + if (p.code in ordered) " (już zamówione)" else ""
        }
        return text to low.any { it.code !in ordered }
    }

    override fun today(): String = todayText()

    override fun price(query: String): String {
        val q = query.trim()
        val exact = shop.products.find(q)
        val found = if (exact != null) listOf(exact) else shop.products.all.filter { it.name.contains(q, ignoreCase = true) }.take(5)
        if (found.isEmpty()) return "Nie znam produktu „$q”."
        return found.joinToString("\n") { p ->
            buildString {
                append("${p.name} — ${formatPrice(p.price)}")
                if (p.isWeighed) append("/kg")
                p.loyaltyPrice?.let { append(" (z kartą ${formatPrice(it)})") }
                append(", stan ${formatAmount(p.stock, p.isWeighed)}")
                UnitPrice.format(p)?.takeIf { !p.isWeighed }?.let { append(", $it") }
                if (p.withdrawn) append(" — wycofany")
                append("\nkod ${p.code}")
            }
        }
    }

    override fun setPrice(args: String): String {
        val parts = args.trim().split(Regex("\\s+"))
        if (parts.size != 2) return "Napisz: /zmien kod cena, np. /zmien 2000000000015 3,79"
        val p = shop.products.find(parts[0]) ?: return "Nie ma produktu o kodzie ${parts[0]}"
        val price = CashierMath.parseCash(parts[1]) ?: return "Nieprawidłowa cena „${parts[1]}” — np. 3,79"
        shop.setPrice(p.code, price, who.name, "telegram")?.let { return it }
        return "✅ Nowa cena: ${p.name} ${formatPrice(p.price)} → ${formatPrice(price)}"
    }

    override fun status(): String = statusText()

    override fun lock(on: Boolean): String = lockKiosk(on)

    override fun cash(): String {
        val c = shop.cash
        val notes = Denomination.entries.filter { it.isNote && (c.counts[it] ?: 0) > 0 }.joinToString(", ") { "${it.label} × ${c.counts[it]}" }
        return "💵 W kasecie (na niby): ${formatPrice(c.total)}" + (if (notes.isNotBlank()) "\nBanknoty: $notes" else "") +
            "\nMonety: ${formatPrice(Denomination.entries.filter { !it.isNote }.sumOf { (c.counts[it] ?: 0) * it.value })}"
    }

    override fun week(): String {
        val w = Analytics.weekCompare(shop.sales.allSales, now())
        fun pct(v: Double?) = v?.let { (if (it >= 0) "+" else "") + "%.0f%%".format(java.util.Locale.ROOT, it) } ?: "—"
        return "📈 Ten tydzień (${w.days} dni) i ten sam czas tydzień temu:\n" +
            "Utarg: ${formatPrice(w.thisWeek.revenue)} (${pct(w.revenueChange)}, było ${formatPrice(w.lastWeek.revenue)})\n" +
            "Paragony: ${w.thisWeek.count} (${pct(w.countChange)})\n" +
            "Średni koszyk: ${formatPrice(w.thisWeek.avgBasket)} (${pct(w.avgChange)})"
    }

    override fun schedule(): String {
        val today = Dates.dayKey(now())
        val tomorrow = Dates.dayKey(Dates.addDays(now(), 1))
        fun day(d: String) = shop.schedule.on(d).joinToString("\n") { "• ${it.employee} ${it.from}–${it.to}" + if (it.note.isNotBlank()) " (${it.note})" else "" }
            .ifBlank { "• nikt nie jest wpisany" }
        return "🗓 Grafik\nDziś ($today):\n${day(today)}\nJutro ($tomorrow):\n${day(tomorrow)}"
    }

    override fun suppliers(): String {
        val names = (shop.products.all.map { it.supplier } + shop.suppliers.all.map { it.name }).filter { it.isNotBlank() }.distinctBy { it.lowercase() }.sorted()
        if (names.isEmpty()) return "Brak dostawców."
        return "🚚 Dostawcy:\n" + names.joinToString("\n") { n ->
            val s = shop.suppliers.find(n)
            "• $n" + listOfNotNull(s?.phone?.takeIf { it.isNotBlank() }, s?.email?.takeIf { it.isNotBlank() }).joinToString(", ").let { if (it.isBlank()) "" else " — $it" }
        }
    }

    override fun tasks(): String {
        val open = shop.tasks.all.filter { !it.done }
        if (open.isEmpty()) return "Wszystkie zadania zrobione ✅"
        return "📋 Do zrobienia (${open.size}):\n" + open.take(20).joinToString("\n") { "• ${it.text}" }
    }

    override fun note(text: String): String {
        val error = shop.notes.add(text, who.name, now())
        return error ?: "📝 Zapisano w zeszycie zmiany."
    }

    override fun expiring(): String {
        val list = Warehouse.expiring(shop.batches.all, shop.products.all, Dates.dayKey(now()), 3)
        if (list.isEmpty()) return "Żadna data ważności nie kończy się w ciągu 3 dni 👍"
        return "⏰ Kończy się termin:\n" + list.joinToString("\n") { e ->
            val name = shop.products.find(e.batch.code)?.name ?: e.batch.code
            "• $name — ${e.batch.expiry}" + when {
                e.daysLeft < 0 -> " (po terminie)"
                e.daysLeft == 0 -> " (dziś)"
                else -> " (za ${e.daysLeft} dni)"
            }
        }
    }

    override fun top(): String {
        val list = TopSellers.since(shop.sales.allSales, Dates.startOfDay(now()))
        if (list.isEmpty()) return "Dziś jeszcze nic nie sprzedano."
        val medals = listOf("🥇", "🥈", "🥉")
        return "🏆 Dziś najlepiej schodzi:\n" + list.mapIndexed { i, (name, qty) ->
            (medals.getOrNull(i) ?: "${i + 1}.") + " $name — ${formatAmount(qty, qty != Math.floor(qty))}"
        }.joinToString("\n")
    }

    override fun customers(): String {
        val from = Dates.startOfDay(now())
        val all = shop.customers.all
        val today = shop.sales.allSales.filter { it.timestamp >= from && !it.demo && !it.training }
        val withCard = today.count { it.customer != null }
        return "👥 Klienci dziś: ${today.size} paragonów, z kartą $withCard\n" +
            "Nowe karty dziś: ${all.count { it.joinedAt >= from }}\nWszystkich kart: ${all.size}"
    }

    override fun promotions(): String {
        val t = now()
        val list = shop.promotions.all.filter { it.isRunning(t) }
        if (list.isEmpty()) return "Teraz nie ma żadnej promocji."
        return "🏷 Promocje teraz (${list.size}):\n" + list.joinToString("\n") { p ->
            "• ${p.name} — ${p.describe}" + (p.validTo?.let { " (do $it)" } ?: "") + if (p.loyaltyOnly) " · z kartą" else ""
        }
    }

    override fun month(): String {
        val from = Analytics.monthStart(now())
        val sales = shop.sales.allSales.filter { it.timestamp >= from && !it.demo && !it.training }
        val revenue = sales.sumOf { it.toPay }
        val days = ((now() - from) / 86_400_000L + 1).coerceAtLeast(1)
        return "📅 Ten miesiąc:\nUtarg: ${formatPrice(revenue)}\nParagony: ${sales.size}\n" +
            "Średnio dziennie: ${formatPrice((revenue / days).toInt())}" +
            if (sales.isNotEmpty()) "\nŚredni koszyk: ${formatPrice(revenue / sales.size)}" else ""
    }
}
