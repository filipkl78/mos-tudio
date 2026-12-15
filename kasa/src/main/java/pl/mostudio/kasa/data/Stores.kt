package pl.mostudio.kasa.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Calendar
import kotlin.math.roundToLong

// Wszystkie magazyny danych są używane wyłącznie z głównego wątku.

internal fun File.writeAtomically(text: String) {
    parentFile?.mkdirs()
    val tmp = File(parentFile, "$name.tmp")
    tmp.writeText(text)
    if (!tmp.renameTo(this)) {
        delete()
        tmp.renameTo(this)
    }
}

internal fun File.readJsonArray(): JSONArray? =
    runCatching { if (exists()) JSONArray(readText()) else null }.getOrNull()

internal fun JSONArray.objects(): List<JSONObject> = (0 until length()).map { getJSONObject(it) }
internal fun JSONArray.strings(): List<String> = (0 until length()).map { getString(it) }
internal fun JSONObject.stringOrNull(key: String): String? = if (isNull(key)) null else optString(key).ifBlank { null }
internal fun JSONObject.intOrNull(key: String): Int? = if (isNull(key)) null else optInt(key)
internal fun JSONObject.longOrNull(key: String): Long? = if (isNull(key)) null else optLong(key)

internal fun round3(v: Double): Double = (v * 1000).roundToLong() / 1000.0

/** Lista zapisywana w pliku jako tablica JSON. [load] wczytuje ją od nowa (np. po przywróceniu kopii zapasowej). */
abstract class ListStore<T>(protected val file: File) {
    protected val items = mutableStateListOf<T>()
    var version by mutableIntStateOf(0)
        private set
    val all: List<T> get() = items

    protected abstract fun encode(item: T): JSONObject
    protected abstract fun decode(o: JSONObject): T

    /** Dane startowe, gdy pliku jeszcze nie ma. */
    protected open fun seed(): List<T> = emptyList()
    protected open fun afterLoad() {}

    fun load() {
        items.clear()
        val arr = file.readJsonArray()
        if (arr == null) {
            items.addAll(seed())
            if (items.isNotEmpty()) save()
        } else {
            items.addAll(arr.objects().mapNotNull { runCatching { decode(it) }.getOrNull() })
        }
        afterLoad()
        version++
    }

    protected fun save() {
        file.writeAtomically(JSONArray().apply { items.forEach { put(encode(it)) } }.toString())
        version++
    }
}

// ---------------------------------------------------------------- Produkty i magazyn

fun Product.toJson(): JSONObject = JSONObject().apply {
    put("code", code); put("name", name); put("price", price); put("emoji", emoji)
    put("vat", vat.name); put("unit", unit.name)
    put("loyaltyPrice", loyaltyPrice ?: JSONObject.NULL)
    put("promo", promo?.name ?: JSONObject.NULL)
    put("age", ageRestricted); put("hasBarcode", hasBarcode); put("isBag", isBag)
    put("deposit", deposit); put("stock", stock); put("minStock", minStock)
    put("category", category); put("supplier", supplier); put("imageVersion", imageVersion)
    put("allergens", JSONArray(allergens.map { it.name })); put("location", location)
    put("purchasePrice", purchasePrice ?: JSONObject.NULL); put("withdrawn", withdrawn); put("content", content)
    put("limit", limit); put("addedAt", addedAt)
}

fun productFromJson(o: JSONObject): Product = Product(
    code = o.getString("code").trim(),
    name = o.getString("name").trim(),
    price = o.getInt("price"),
    emoji = o.optString("emoji").ifBlank { "📦" },
    vat = runCatching { Vat.valueOf(o.optString("vat")) }.getOrDefault(Vat.A),
    unit = runCatching { SaleUnit.valueOf(o.optString("unit")) }.getOrDefault(SaleUnit.Piece),
    loyaltyPrice = o.intOrNull("loyaltyPrice"),
    promo = o.stringOrNull("promo")?.let { runCatching { Promo.valueOf(it) }.getOrNull() },
    ageRestricted = o.optBoolean("age"),
    hasBarcode = o.optBoolean("hasBarcode", true),
    isBag = o.optBoolean("isBag"),
    deposit = o.optInt("deposit"),
    stock = o.optDouble("stock", 0.0),
    minStock = o.optDouble("minStock", 0.0),
    category = o.optString("category").trim(),
    supplier = o.optString("supplier").trim(),
    imageVersion = o.optLong("imageVersion"),
    // Produkty z poprzednich wersji nie miały tych pól — produkty startowe dostają je z katalogu.
    allergens = o.optJSONArray("allergens")?.strings()?.let { Allergen.parse(it) }
        ?: CatalogExtras.byCode[o.optString("code").trim()]?.allergens ?: emptySet(),
    location = if (o.has("location")) o.optString("location").trim() else CatalogExtras.byCode[o.optString("code").trim()]?.location ?: "",
    purchasePrice = if (o.has("purchasePrice")) o.intOrNull("purchasePrice") else CatalogExtras.byCode[o.optString("code").trim()]?.purchase,
    withdrawn = o.optBoolean("withdrawn"),
    content = o.optString("content").trim(),
    limit = o.optInt("limit").coerceIn(0, 999),
    addedAt = o.optLong("addedAt"),
)

class ProductStore(file: File) : ListStore<Product>(file) {
    init { load() }

    override fun encode(item: Product) = item.toJson()
    override fun decode(o: JSONObject) = productFromJson(o)
    override fun seed() = DefaultCatalog.products

    /**
     * Lista z poprzedniej wersji aplikacji nie miała kategorii ani dostawców — uzupełniamy je
     * dla produktów startowych, żeby działały promocje na kategorie i zamówienia według dostawców.
     */
    override fun afterLoad() {
        var changed = false
        items.indices.forEach { i ->
            val p = items[i]
            if (p.category.isNotBlank() && p.supplier.isNotBlank()) return@forEach
            val d = DefaultCatalog.products.firstOrNull { it.code == p.code } ?: return@forEach
            items[i] = p.copy(
                category = p.category.ifBlank { d.category },
                supplier = p.supplier.ifBlank { d.supplier },
                // jogurt ma teraz promocję „3 za 2” zamiast „drugi −50%”
                promo = if (p.code == "2000000000039" && p.promo == Promo.SecondHalfPrice) d.promo else p.promo,
            )
            changed = true
        }
        if (changed) save()
    }

    fun find(code: String): Product? {
        val c = code.trim()
        items.firstOrNull { it.code == c }?.let { return it }
        // UPC-A (12 cyfr) to EAN-13 z zerem na początku — i odwrotnie
        if (c.length == 12 && c.all(Char::isDigit)) items.firstOrNull { it.code == "0$c" }?.let { return it }
        if (c.length == 13 && c.startsWith("0")) items.firstOrNull { it.code == c.substring(1) }?.let { return it }
        return null
    }

    val categories: List<String> get() = items.map { it.category }.filter { it.isNotBlank() }.distinct().sorted()
    val suppliers: List<String> get() = items.map { it.supplier }.filter { it.isNotBlank() }.distinct().sorted()

    private fun validate(product: Product): String? = when {
        product.code.isBlank() -> "Podaj kod produktu"
        product.name.isBlank() -> "Podaj nazwę produktu"
        product.price < 0 -> "Cena nie może być ujemna"
        product.loyaltyPrice != null && product.loyaltyPrice >= product.price -> "Cena z kartą musi być niższa od zwykłej"
        else -> null
    }

    /** Dodaje lub zmienia produkt. Zwraca komunikat błędu albo null. */
    fun upsert(product: Product, originalCode: String?): String? {
        validate(product)?.let { return it }
        val oldCode = originalCode?.takeIf { it.isNotBlank() }
        if (product.code != oldCode && items.any { it.code == product.code }) return "Produkt o kodzie ${product.code} już istnieje"
        val index = if (oldCode != null) items.indexOfFirst { it.code == oldCode } else -1
        if (index >= 0) items[index] = product.copy(imageVersion = items[index].imageVersion) else items.add(product)
        save()
        return null
    }

    /** Import z Excela: dodaje nowe produkty i aktualizuje istniejące (po kodzie). Zwraca (dodane, zmienione, błędy). */
    fun importMany(products: List<Product>): Triple<Int, Int, List<String>> {
        var added = 0
        var updated = 0
        val errors = mutableListOf<String>()
        products.forEach { p ->
            val error = validate(p)
            if (error != null) {
                errors += "${p.code.ifBlank { "?" }}: $error"
                return@forEach
            }
            val i = items.indexOfFirst { it.code == p.code }
            if (i >= 0) {
                items[i] = p.copy(imageVersion = items[i].imageVersion)
                updated++
            } else {
                items.add(p)
                added++
            }
        }
        if (added + updated > 0) save()
        return Triple(added, updated, errors)
    }

    fun delete(code: String): Boolean {
        val removed = items.removeAll { it.code == code }
        if (removed) save()
        return removed
    }

    /** Zmiana stanów wielu produktów naraz: kod -> różnica (ujemna przy sprzedaży). */
    fun adjustStocks(deltas: Map<String, Double>) {
        if (deltas.isEmpty()) return
        deltas.forEach { (code, delta) ->
            val i = items.indexOfFirst { it.code == code }
            if (i >= 0) items[i] = items[i].copy(stock = round3(items[i].stock + delta))
        }
        save()
    }

    /** Ustawia stany po inwentaryzacji: kod -> policzona ilość. */
    fun setStocks(values: Map<String, Double>) {
        if (values.isEmpty()) return
        values.forEach { (code, value) ->
            val i = items.indexOfFirst { it.code == code }
            if (i >= 0) items[i] = items[i].copy(stock = round3(value))
        }
        save()
    }

    fun setImageVersion(code: String, version: Long) {
        val i = items.indexOfFirst { it.code == code }
        if (i >= 0) {
            items[i] = items[i].copy(imageVersion = version)
            save()
        }
    }
}

// ---------------------------------------------------------------- Bony kaucyjne

class VoucherStore(file: File) : ListStore<Voucher>(file) {
    /** Licznik numerów zapisany osobno, żeby po wyczyszczeniu historii kody bonów się nie powtórzyły. */
    private val counterFile = File(file.parentFile, "vouchers.next")

    init { load() }

    override fun encode(item: Voucher) = JSONObject().apply {
        put("number", item.number); put("code", item.code); put("amount", item.amount)
        put("containers", item.containers); put("createdAt", item.createdAt)
        put("usedInSale", item.usedInSale ?: JSONObject.NULL); put("usedAt", item.usedAt ?: JSONObject.NULL)
    }

    override fun decode(o: JSONObject) = Voucher(
        number = o.getInt("number"), code = o.getString("code"), amount = o.getInt("amount"),
        containers = o.optInt("containers"), createdAt = o.getLong("createdAt"),
        usedInSale = o.intOrNull("usedInSale"), usedAt = o.longOrNull("usedAt"),
    )

    fun find(code: String): Voucher? = items.firstOrNull { it.code == code.trim() }

    fun issue(amount: Grosze, containers: Int): Voucher {
        val saved = runCatching { counterFile.readText().trim().toInt() }.getOrDefault(1)
        val number = maxOf((items.maxOfOrNull { it.number } ?: 0) + 1, saved)
        runCatching { counterFile.writeText((number + 1).toString()) }
        val voucher = Voucher(
            number = number,
            code = Barcodes.ean13("29" + number.toString().padStart(10, '0')),
            amount = amount,
            containers = containers,
            createdAt = System.currentTimeMillis(),
        )
        items += voucher
        save()
        return voucher
    }

    fun markUsed(code: String, saleNumber: Int) {
        val i = items.indexOfFirst { it.code == code }
        if (i >= 0) items[i] = items[i].copy(usedInSale = saleNumber, usedAt = System.currentTimeMillis())
        save()
    }

    fun clear() {
        items.clear()
        save()
    }
}

// ---------------------------------------------------------------- Karty podarunkowe

class GiftCardStore(file: File) : ListStore<GiftCard>(file) {
    init { load() }

    override fun encode(item: GiftCard) = JSONObject().apply {
        put("number", item.number); put("code", item.code); put("initial", item.initial); put("balance", item.balance)
        put("createdAt", item.createdAt); put("createdBy", item.createdBy); put("lastUsedAt", item.lastUsedAt ?: JSONObject.NULL)
    }

    override fun decode(o: JSONObject) = GiftCard(
        number = o.getInt("number"), code = o.getString("code"), initial = o.getInt("initial"),
        balance = o.getInt("balance"), createdAt = o.getLong("createdAt"), createdBy = o.optString("createdBy"),
        lastUsedAt = o.longOrNull("lastUsedAt"),
    )

    fun find(code: String): GiftCard? = items.firstOrNull { it.code == code.trim() }

    fun create(amount: Grosze, createdBy: String): GiftCard {
        val number = (items.maxOfOrNull { it.number } ?: 0) + 1
        val card = GiftCard(number, Barcodes.ean13("26" + number.toString().padStart(10, '0')), amount, amount,
            System.currentTimeMillis(), createdBy)
        items += card
        save()
        return card
    }

    fun charge(code: String, amount: Grosze) {
        val i = items.indexOfFirst { it.code == code }
        if (i < 0 || amount <= 0) return
        items[i] = items[i].copy(balance = (items[i].balance - amount).coerceAtLeast(0), lastUsedAt = System.currentTimeMillis())
        save()
    }
}

// ---------------------------------------------------------------- Etykiety „krótka data”

class LabelStore(file: File) : ListStore<ShortDateLabel>(file) {
    private val counterFile = File(file.parentFile, "labels.next")

    init { load() }

    override fun encode(item: ShortDateLabel) = JSONObject().apply {
        put("code", item.code); put("productCode", item.productCode); put("percent", item.percent)
        put("createdAt", item.createdAt); put("usedInSale", item.usedInSale ?: JSONObject.NULL)
    }

    override fun decode(o: JSONObject) = ShortDateLabel(
        code = o.getString("code"), productCode = o.getString("productCode"), percent = o.getInt("percent"),
        createdAt = o.getLong("createdAt"), usedInSale = o.intOrNull("usedInSale"),
    )

    fun find(code: String): ShortDateLabel? = items.firstOrNull { it.code == code.trim() }

    fun create(productCode: String, percent: Int, count: Int): List<ShortDateLabel> {
        var serial = runCatching { counterFile.readText().trim().toInt() }.getOrDefault(1)
        val now = System.currentTimeMillis()
        val created = (1..count).map {
            ShortDateLabel(Barcodes.ean13("27" + (serial++).toString().padStart(10, '0')), productCode, percent, now)
        }
        runCatching { counterFile.writeText(serial.toString()) }
        items.addAll(created)
        while (items.size > 2000) items.removeAt(0)
        save()
        return created
    }

    fun markUsed(code: String, saleNumber: Int) {
        val i = items.indexOfFirst { it.code == code }
        if (i >= 0) {
            items[i] = items[i].copy(usedInSale = saleNumber)
            save()
        }
    }
}

// ---------------------------------------------------------------- Pracownicy

class EmployeeStore(file: File) : ListStore<Employee>(file) {
    init { load() }

    override fun encode(item: Employee) =
        JSONObject().put("id", item.id).put("name", item.name).put("pin", item.pin).put("role", item.role.name)

    override fun decode(o: JSONObject) = Employee(o.getString("id"), o.getString("name"), o.getString("pin"),
        runCatching { Role.valueOf(o.getString("role")) }.getOrDefault(Role.Cashier))

    override fun seed() = DefaultCatalog.employees

    override fun afterLoad() {
        if (items.none { it.role == Role.Manager }) {
            items.addAll(DefaultCatalog.employees.filter { e -> items.none { it.id == e.id } })
            save()
        }
    }

    fun byId(id: String?): Employee? = items.firstOrNull { it.id == id }
    fun byPin(pin: String): Employee? = items.firstOrNull { it.pin == pin }

    /** Czy któryś kierownik ma jeszcze domyślny PIN (wtedy kasa podpowiada PIN). */
    val usesDefaultPin: Boolean get() = items.any { it.role == Role.Manager && it.pin == DefaultCatalog.DEFAULT_PIN }

    /** Dodaje lub zmienia pracownika. Pusty PIN przy edycji = bez zmiany. Zwraca błąd albo null. */
    fun upsert(id: String?, name: String, pin: String, role: Role): String? {
        if (name.isBlank()) return "Podaj imię pracownika"
        val existing = byId(id)
        val newPin = pin.ifBlank { existing?.pin ?: "" }
        if (newPin.length != 4 || !newPin.all(Char::isDigit)) return "PIN musi mieć 4 cyfry"
        if (items.any { it.pin == newPin && it.id != existing?.id }) return "Ten PIN ma już inny pracownik"
        if (existing != null && existing.role == Role.Manager && role != Role.Manager &&
            items.count { it.role == Role.Manager } == 1
        ) return "Musi zostać co najmniej jeden kierownik"
        if (existing != null) {
            items[items.indexOf(existing)] = existing.copy(name = name.trim(), pin = newPin, role = role)
        } else {
            val nextId = "e" + ((items.mapNotNull { it.id.drop(1).toIntOrNull() }.maxOrNull() ?: 0) + 1)
            items += Employee(nextId, name.trim(), newPin, role)
        }
        save()
        return null
    }

    fun delete(id: String): String? {
        val e = byId(id) ?: return "Nie ma takiego pracownika"
        if (e.role == Role.Manager && items.count { it.role == Role.Manager } == 1) return "Nie można usunąć ostatniego kierownika"
        items.remove(e)
        save()
        return null
    }
}

// ---------------------------------------------------------------- Promocje

fun Promotion.toJson(): JSONObject = JSONObject().apply {
    put("id", id); put("name", name); put("kind", kind.name); put("productCodes", JSONArray(productCodes))
    put("category", category); put("percent", percent); put("buy", buy); put("pay", pay)
    put("bundleDiscount", bundleDiscount); put("minBasket", minBasket); put("loyaltyOnly", loyaltyOnly)
    put("validFrom", validFrom ?: JSONObject.NULL); put("validTo", validTo ?: JSONObject.NULL)
    put("hourFrom", hourFrom ?: JSONObject.NULL); put("hourTo", hourTo ?: JSONObject.NULL); put("active", active)
}

fun promotionFromJson(o: JSONObject): Promotion = Promotion(
    id = o.optString("id"),
    name = o.optString("name").trim(),
    kind = runCatching { PromoKind.valueOf(o.getString("kind")) }.getOrDefault(PromoKind.Percent),
    productCodes = o.optJSONArray("productCodes")?.strings()?.map { it.trim() }?.filter { it.isNotEmpty() } ?: emptyList(),
    category = o.optString("category").trim(),
    percent = o.optInt("percent"),
    buy = o.optInt("buy", 3),
    pay = o.optInt("pay", 2),
    bundleDiscount = o.optInt("bundleDiscount"),
    minBasket = o.optInt("minBasket"),
    loyaltyOnly = o.optBoolean("loyaltyOnly"),
    validFrom = o.stringOrNull("validFrom"),
    validTo = o.stringOrNull("validTo"),
    hourFrom = o.intOrNull("hourFrom"),
    hourTo = o.intOrNull("hourTo"),
    active = o.optBoolean("active", true),
)

class PromotionStore(file: File) : ListStore<Promotion>(file) {
    init { load() }

    override fun encode(item: Promotion) = item.toJson()
    override fun decode(o: JSONObject) = promotionFromJson(o)
    override fun seed() = DefaultCatalog.promotions(System.currentTimeMillis())

    /** Dodaje lub zmienia promocję. Zwraca błąd albo null. */
    fun upsert(p: Promotion): String? {
        if (p.name.isBlank()) return "Podaj nazwę promocji"
        when (p.kind) {
            PromoKind.Percent -> if (p.percent !in 1..90) return "Rabat musi mieć od 1 do 90%"
            PromoKind.MultiBuy -> if (p.pay < 1 || p.buy <= p.pay) return "„Kup X, zapłać za Y”: X musi być większe od Y"
            PromoKind.Bundle -> {
                if (p.productCodes.distinct().size < 2) return "Zestaw musi mieć co najmniej 2 różne produkty"
                if (p.bundleDiscount <= 0) return "Podaj, o ile taniej jest zestaw"
            }
            PromoKind.SecondHalf -> Unit
            PromoKind.Threshold -> {
                if (p.minBasket <= 0) return "Podaj, od jakiej kwoty zakupów działa próg"
                if (p.bundleDiscount <= 0 || p.bundleDiscount >= p.minBasket) return "Rabat progu musi być większy od 0 i mniejszy niż próg"
            }
        }
        if (p.kind != PromoKind.Bundle && p.kind != PromoKind.Threshold && p.productCodes.isEmpty() && p.category.isBlank()) return "Wybierz produkty albo kategorię"
        if ((p.hourFrom == null) != (p.hourTo == null)) return "Podaj obie godziny (od i do) albo żadnej"
        if (p.hourFrom != null && (p.hourFrom !in 0..23 || p.hourTo!! !in 0..24 || p.hourFrom == p.hourTo)) return "Nieprawidłowe godziny"
        if (p.validFrom != null && p.validTo != null && p.validFrom > p.validTo) return "Data „od” jest późniejsza niż „do”"
        val index = items.indexOfFirst { it.id == p.id }
        if (index >= 0 && p.id.isNotBlank()) {
            items[index] = p
        } else {
            val next = (items.mapNotNull { it.id.drop(1).toIntOrNull() }.maxOrNull() ?: 0) + 1
            items += p.copy(id = "p$next")
        }
        save()
        return null
    }

    fun delete(id: String): Promotion? {
        val p = items.firstOrNull { it.id == id } ?: return null
        items.remove(p)
        save()
        return p
    }

    fun setActive(id: String, active: Boolean): Promotion? {
        val i = items.indexOfFirst { it.id == id }
        if (i < 0) return null
        items[i] = items[i].copy(active = active)
        save()
        return items[i]
    }
}

// ---------------------------------------------------------------- Klienci (karta stałego klienta, punkty)

class CustomerStore(file: File) : ListStore<Customer>(file) {
    init { load() }

    override fun encode(item: Customer) = JSONObject().apply {
        put("phone", item.phone); put("points", item.points); put("visits", item.visits); put("spent", item.spent)
        put("joinedAt", item.joinedAt); put("lastVisit", item.lastVisit)
        if (item.allergens.isNotEmpty()) put("allergens", JSONArray(item.allergens.map { it.name }))
        item.birthday?.let { put("birthday", it) }
        if (item.birthdayUsedYear > 0) put("birthdayUsedYear", item.birthdayUsedYear)
        if (item.stamps > 0) put("stamps", item.stamps)
    }

    override fun decode(o: JSONObject) = Customer(o.getString("phone"), o.optInt("points"), o.optInt("visits"),
        o.optInt("spent"), o.optLong("joinedAt"), o.optLong("lastVisit"),
        allergens = Allergen.parse(o.optJSONArray("allergens")?.strings() ?: emptyList()),
        birthday = o.stringOrNull("birthday")?.takeIf { Loyalty.validBirthday(it) },
        birthdayUsedYear = o.optInt("birthdayUsedYear"),
        stamps = o.optInt("stamps"))

    private fun change(phone: String, f: (Customer) -> Customer): Customer? {
        val i = items.indexOfFirst { it.phone == phone }
        if (i < 0) return null
        items[i] = f(items[i])
        save()
        return items[i]
    }

    fun setAllergens(phone: String, allergens: Set<Allergen>) = change(phone) { it.copy(allergens = allergens) }
    fun setBirthday(phone: String, birthday: String?) = change(phone) { it.copy(birthday = birthday) }
    fun useBirthday(phone: String, year: Int) = change(phone) { it.copy(birthdayUsedYear = year) }
    fun addStamps(phone: String, delta: Int) = change(phone) { it.copy(stamps = (it.stamps + delta).coerceAtLeast(0)) }

    fun find(phone: String): Customer? = items.firstOrNull { it.phone == phone }

    /** Nowy członek programu dostaje punkty na start. */
    fun join(phone: String): Customer {
        find(phone)?.let { return it }
        val now = System.currentTimeMillis()
        val c = Customer(phone, WELCOME_BONUS, 0, 0, now, now)
        items += c
        save()
        return c
    }

    fun recordPurchase(phone: String, spent: Grosze, earned: Int, used: Int): Customer? {
        val i = items.indexOfFirst { it.phone == phone }
        if (i < 0) return null
        val c = items[i]
        items[i] = c.copy(points = (c.points + earned - used).coerceAtLeast(0), visits = c.visits + 1,
            spent = c.spent + spent, lastVisit = System.currentTimeMillis())
        save()
        return items[i]
    }

    fun adjustPoints(phone: String, delta: Int): Customer? {
        val i = items.indexOfFirst { it.phone == phone }
        if (i < 0) return null
        items[i] = items[i].copy(points = (items[i].points + delta).coerceAtLeast(0))
        save()
        return items[i]
    }

    companion object {
        const val WELCOME_BONUS = 50
    }
}

// ---------------------------------------------------------------- Zamówienia do dostawców

class OrderStore(file: File) : ListStore<PurchaseOrder>(file) {
    init { load() }

    override fun encode(item: PurchaseOrder) = JSONObject().apply {
        put("id", item.id); put("supplier", item.supplier); put("createdAt", item.createdAt); put("createdBy", item.createdBy)
        put("status", item.status.name); put("note", item.note)
        put("orderedAt", item.orderedAt ?: JSONObject.NULL); put("receivedAt", item.receivedAt ?: JSONObject.NULL)
        put("lines", JSONArray().apply {
            item.lines.forEach { put(JSONObject().put("code", it.code).put("name", it.name).put("quantity", it.quantity).put("weighed", it.weighed)) }
        })
    }

    override fun decode(o: JSONObject) = PurchaseOrder(
        id = o.getInt("id"), supplier = o.optString("supplier"), createdAt = o.getLong("createdAt"),
        createdBy = o.optString("createdBy"),
        status = runCatching { OrderStatus.valueOf(o.getString("status")) }.getOrDefault(OrderStatus.Draft),
        lines = o.optJSONArray("lines")?.objects()?.map {
            OrderLine(it.getString("code"), it.getString("name"), it.getDouble("quantity"), it.optBoolean("weighed"))
        } ?: emptyList(),
        note = o.optString("note"), orderedAt = o.longOrNull("orderedAt"), receivedAt = o.longOrNull("receivedAt"),
    )

    val nextId: Int get() = (items.maxOfOrNull { it.id } ?: 0) + 1
    fun find(id: Int): PurchaseOrder? = items.firstOrNull { it.id == id }

    fun put(order: PurchaseOrder) {
        val i = items.indexOfFirst { it.id == order.id }
        if (i >= 0) items[i] = order else items += order
        save()
    }

    fun delete(id: Int): Boolean {
        val removed = items.removeAll { it.id == id }
        if (removed) save()
        return removed
    }
}

// ---------------------------------------------------------------- Inwentaryzacje, faktury, oceny

class InventoryStore(file: File) : ListStore<InventoryRecord>(file) {
    init { load() }

    override fun encode(item: InventoryRecord) = JSONObject().apply {
        put("id", item.id); put("time", item.time); put("employee", item.employee)
        put("lines", JSONArray().apply {
            item.lines.forEach {
                put(JSONObject().put("code", it.code).put("name", it.name).put("before", it.before)
                    .put("counted", it.counted).put("weighed", it.weighed))
            }
        })
    }

    override fun decode(o: JSONObject) = InventoryRecord(
        o.getInt("id"), o.getLong("time"), o.optString("employee"),
        o.getJSONArray("lines").objects().map {
            InventoryLine(it.getString("code"), it.getString("name"), it.getDouble("before"), it.getDouble("counted"), it.optBoolean("weighed"))
        },
    )

    fun add(employee: String, lines: List<InventoryLine>): InventoryRecord {
        val r = InventoryRecord((items.maxOfOrNull { it.id } ?: 0) + 1, System.currentTimeMillis(), employee, lines)
        items += r
        save()
        return r
    }
}

class InvoiceStore(file: File) : ListStore<InvoiceRecord>(file) {
    init { load() }

    override fun encode(item: InvoiceRecord) = JSONObject().apply {
        put("id", item.id); put("number", item.number); put("saleNumber", item.saleNumber); put("time", item.time)
        put("nip", item.nip); put("company", item.company); put("address", item.address); put("employee", item.employee)
    }

    override fun decode(o: JSONObject) = InvoiceRecord(o.getInt("id"), o.getString("number"), o.getInt("saleNumber"),
        o.getLong("time"), o.getString("nip"), o.optString("company"), o.optString("address"), o.optString("employee"))

    fun forSale(saleNumber: Int): InvoiceRecord? = items.firstOrNull { it.saleNumber == saleNumber }
    fun find(id: Int): InvoiceRecord? = items.firstOrNull { it.id == id }

    fun add(saleNumber: Int, nip: String, company: String, address: String, employee: String): InvoiceRecord {
        val now = System.currentTimeMillis()
        val cal = Calendar.getInstance().apply { timeInMillis = now }
        val month = cal.get(Calendar.MONTH)
        val year = cal.get(Calendar.YEAR)
        val inMonth = items.count {
            val c = Calendar.getInstance().apply { timeInMillis = it.time }
            c.get(Calendar.MONTH) == month && c.get(Calendar.YEAR) == year
        }
        val number = "FV/${inMonth + 1}/%02d/%d".format(month + 1, year)
        val record = InvoiceRecord((items.maxOfOrNull { it.id } ?: 0) + 1, number, saleNumber, now, nip, company, address, employee)
        items += record
        save()
        return record
    }

    fun clear() {
        items.clear()
        save()
    }
}

class RatingStore(file: File) : ListStore<Rating>(file) {
    init { load() }

    override fun encode(item: Rating) = JSONObject().put("sale", item.saleNumber).put("stars", item.stars).put("time", item.time)
    override fun decode(o: JSONObject) = Rating(o.getInt("sale"), o.getInt("stars"), o.getLong("time"))

    fun rate(saleNumber: Int, stars: Int) {
        items.removeAll { it.saleNumber == saleNumber }
        items += Rating(saleNumber, stars.coerceIn(1, 5), System.currentTimeMillis())
        save()
    }

    fun clear() {
        items.clear()
        save()
    }
}

// ---------------------------------------------------------------- Ustawienia

class SettingsStore(private val file: File) {
    var value by mutableStateOf(Settings())
        private set

    init { load() }

    fun load() {
        value = runCatching { if (file.exists()) settingsFromJson(JSONObject(file.readText())) else Settings() }.getOrDefault(Settings())
    }

    fun update(transform: (Settings) -> Settings) {
        value = transform(value)
        file.writeAtomically(value.toJson().toString())
    }
}

// ---------------------------------------------------------------- Dziennik zdarzeń

data class AuditEntry(val time: Long, val who: String, val action: String, val source: String)

/** Kto, co i kiedy zrobił — dopisywane do pliku, w pamięci ostatnie 500 wpisów. */
class AuditLog(private val file: File) {
    private val items = mutableStateListOf<AuditEntry>()
    var version by mutableIntStateOf(0)
        private set
    val entries: List<AuditEntry> get() = items

    init { load() }

    fun load() {
        items.clear()
        runCatching {
            if (file.exists()) file.readLines().takeLast(500).forEach { line ->
                runCatching {
                    val o = JSONObject(line)
                    items += AuditEntry(o.getLong("t"), o.getString("who"), o.getString("action"), o.optString("src"))
                }
            }
        }
        version++
    }

    fun add(who: String, action: String, source: String) {
        val e = AuditEntry(System.currentTimeMillis(), who, action, source)
        items += e
        if (items.size > 500) items.removeAt(0)
        runCatching {
            file.appendText(JSONObject().put("t", e.time).put("who", who).put("action", action).put("src", source).toString() + "\n")
        }
        version++
    }
}
