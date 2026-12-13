package pl.mostudio.kasa.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import kotlin.math.roundToLong

// Wszystkie magazyny danych są używane wyłącznie z głównego wątku.

internal fun File.writeAtomically(text: String) {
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

private fun round3(v: Double): Double = (v * 1000).roundToLong() / 1000.0

// ---------------------------------------------------------------- Produkty i magazyn

fun Product.toJson(): JSONObject = JSONObject().apply {
    put("code", code); put("name", name); put("price", price); put("emoji", emoji)
    put("vat", vat.name); put("unit", unit.name)
    put("loyaltyPrice", loyaltyPrice ?: JSONObject.NULL)
    put("promo", promo?.name ?: JSONObject.NULL)
    put("age", ageRestricted); put("hasBarcode", hasBarcode); put("isBag", isBag)
    put("deposit", deposit); put("stock", stock); put("minStock", minStock)
}

fun productFromJson(o: JSONObject): Product = Product(
    code = o.getString("code").trim(),
    name = o.getString("name").trim(),
    price = o.getInt("price"),
    emoji = o.optString("emoji").ifBlank { "📦" },
    vat = runCatching { Vat.valueOf(o.optString("vat")) }.getOrDefault(Vat.A),
    unit = runCatching { SaleUnit.valueOf(o.optString("unit")) }.getOrDefault(SaleUnit.Piece),
    loyaltyPrice = if (o.isNull("loyaltyPrice")) null else o.getInt("loyaltyPrice"),
    promo = if (o.isNull("promo")) null else runCatching { Promo.valueOf(o.getString("promo")) }.getOrNull(),
    ageRestricted = o.optBoolean("age"),
    hasBarcode = o.optBoolean("hasBarcode", true),
    isBag = o.optBoolean("isBag"),
    deposit = o.optInt("deposit"),
    stock = o.optDouble("stock", 0.0),
    minStock = o.optDouble("minStock", 0.0),
)

class ProductStore(private val file: File) {
    private val items = mutableStateListOf<Product>()
    var version by mutableIntStateOf(0)
        private set
    val all: List<Product> get() = items

    init {
        val loaded = file.readJsonArray()?.let { arr -> runCatching { arr.objects().map(::productFromJson) }.getOrNull() }
        items.addAll(loaded ?: DefaultCatalog.products)
        if (loaded == null) save()
    }

    fun find(code: String): Product? {
        val c = code.trim()
        items.firstOrNull { it.code == c }?.let { return it }
        // UPC-A (12 cyfr) to EAN-13 z zerem na początku — i odwrotnie
        if (c.length == 12 && c.all(Char::isDigit)) items.firstOrNull { it.code == "0$c" }?.let { return it }
        if (c.length == 13 && c.startsWith("0")) items.firstOrNull { it.code == c.substring(1) }?.let { return it }
        return null
    }

    /** Zapisuje produkt. Zwraca komunikat błędu albo null. */
    fun save(product: Product, originalCode: String?): String? {
        if (product.code.isBlank()) return "Podaj kod produktu"
        if (product.name.isBlank()) return "Podaj nazwę produktu"
        if (product.price < 0) return "Cena nie może być ujemna"
        if (product.loyaltyPrice != null && product.loyaltyPrice >= product.price) return "Cena z kartą musi być niższa od zwykłej"
        val oldCode = originalCode?.takeIf { it.isNotBlank() }
        if (product.code != oldCode && items.any { it.code == product.code }) return "Produkt o kodzie ${product.code} już istnieje"
        val index = if (oldCode != null) items.indexOfFirst { it.code == oldCode } else -1
        if (index >= 0) items[index] = product else items.add(product)
        save()
        return null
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

    private fun save() {
        file.writeAtomically(JSONArray().apply { items.forEach { put(it.toJson()) } }.toString())
        version++
    }
}

// ---------------------------------------------------------------- Bony kaucyjne

class VoucherStore(private val file: File) {
    private val items = mutableStateListOf<Voucher>()
    var version by mutableIntStateOf(0)
        private set
    val all: List<Voucher> get() = items

    init {
        file.readJsonArray()?.objects()?.forEach { o ->
            runCatching {
                items += Voucher(
                    number = o.getInt("number"), code = o.getString("code"), amount = o.getInt("amount"),
                    containers = o.optInt("containers"), createdAt = o.getLong("createdAt"),
                    usedInSale = if (o.isNull("usedInSale")) null else o.getInt("usedInSale"),
                    usedAt = if (o.isNull("usedAt")) null else o.getLong("usedAt"),
                )
            }
        }
    }

    /** Licznik numerów zapisany osobno, żeby po wyczyszczeniu historii kody bonów się nie powtórzyły. */
    private val counterFile = File(file.parentFile, "vouchers.next")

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

    fun clear() { items.clear(); save() }

    private fun save() {
        file.writeAtomically(JSONArray().apply {
            items.forEach { v ->
                put(JSONObject().apply {
                    put("number", v.number); put("code", v.code); put("amount", v.amount)
                    put("containers", v.containers); put("createdAt", v.createdAt)
                    put("usedInSale", v.usedInSale ?: JSONObject.NULL); put("usedAt", v.usedAt ?: JSONObject.NULL)
                })
            }
        }.toString())
        version++
    }
}

// ---------------------------------------------------------------- Pracownicy

class EmployeeStore(private val file: File) {
    private val items = mutableStateListOf<Employee>()
    var version by mutableIntStateOf(0)
        private set
    val all: List<Employee> get() = items

    init {
        val loaded = file.readJsonArray()?.objects()?.mapNotNull { o ->
            runCatching {
                Employee(o.getString("id"), o.getString("name"), o.getString("pin"),
                    runCatching { Role.valueOf(o.getString("role")) }.getOrDefault(Role.Cashier))
            }.getOrNull()
        }
        items.addAll(loaded?.takeIf { it.isNotEmpty() } ?: DefaultCatalog.employees)
        if (loaded.isNullOrEmpty()) save()
    }

    fun byId(id: String?): Employee? = items.firstOrNull { it.id == id }
    fun byPin(pin: String): Employee? = items.firstOrNull { it.pin == pin }

    /** Czy pierwszy kierownik ma jeszcze domyślny PIN (wtedy kasa podpowiada PIN). */
    val usesDefaultPin: Boolean get() = items.any { it.role == Role.Manager && it.pin == DefaultCatalog.DEFAULT_PIN }

    /** Dodaje lub zmienia pracownika. Pusty PIN przy edycji = bez zmiany. Zwraca błąd albo null. */
    fun save(id: String?, name: String, pin: String, role: Role): String? {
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

    private fun save() {
        file.writeAtomically(JSONArray().apply {
            items.forEach { put(JSONObject().put("id", it.id).put("name", it.name).put("pin", it.pin).put("role", it.role.name)) }
        }.toString())
        version++
    }
}

// ---------------------------------------------------------------- Ustawienia

class SettingsStore(private val file: File) {
    var value by mutableStateOf(Settings())
        private set

    init {
        runCatching {
            if (file.exists()) {
                val o = JSONObject(file.readText())
                value = Settings(
                    demoMode = o.optBoolean("demoMode"),
                    voiceEnabled = o.optBoolean("voiceEnabled", true),
                    outOfOrder = o.optBoolean("outOfOrder"),
                    outOfOrderMessage = o.optString("outOfOrderMessage"),
                    depositRate = o.optInt("depositRate", 50),
                    lockAfterUnknown = o.optInt("lockAfterUnknown", 3),
                )
            }
        }
    }

    fun update(transform: (Settings) -> Settings) {
        value = transform(value)
        val s = value
        file.writeAtomically(JSONObject().apply {
            put("demoMode", s.demoMode); put("voiceEnabled", s.voiceEnabled); put("outOfOrder", s.outOfOrder)
            put("outOfOrderMessage", s.outOfOrderMessage); put("depositRate", s.depositRate)
            put("lockAfterUnknown", s.lockAfterUnknown)
        }.toString())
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

    init {
        runCatching {
            if (file.exists()) file.readLines().takeLast(500).forEach { line ->
                runCatching {
                    val o = JSONObject(line)
                    items += AuditEntry(o.getLong("t"), o.getString("who"), o.getString("action"), o.optString("src"))
                }
            }
        }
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
