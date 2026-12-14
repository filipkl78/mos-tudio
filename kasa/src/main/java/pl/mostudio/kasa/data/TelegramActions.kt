package pl.mostudio.kasa.data

/** Polecenia z Telegrama na danych sklepu: zamówienie braków u dostawców, lista braków, sprzedaż dzisiaj. */
class TelegramShopActions(private val shop: ShopData, private val todayText: () -> String) : ShopActions {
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
            "• ${p.emoji} ${p.name}: ${formatAmount(p.stock, p.unit == SaleUnit.Kilogram)}" + if (p.code in ordered) " (już zamówione)" else ""
        }
        return text to low.any { it.code !in ordered }
    }

    override fun today(): String = todayText()
}
