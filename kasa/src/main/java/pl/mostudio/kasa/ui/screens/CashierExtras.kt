package pl.mostudio.kasa.ui.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import pl.mostudio.kasa.data.CashierMath
import pl.mostudio.kasa.data.Dates
import pl.mostudio.kasa.data.Denomination
import pl.mostudio.kasa.data.Opt
import pl.mostudio.kasa.data.cashTotal
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.data.num
import pl.mostudio.kasa.ui.CashierDialog
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.icons.Ic
import pl.mostudio.kasa.ui.theme.K
import pl.mostudio.kasa.ui.theme.TABULAR

/*
 * Funkcje kasy pracownika pod klawiszem MENU: zmiana ceny, rabaty, odkładanie paragonu, wpłaty i wypłaty z kasety,
 * zamknięcie zmiany z liczeniem kasety, kopia paragonu, anulowanie paragonu i ściągawka skrótów klawiszowych.
 */

@Composable
fun CashierExtraDialogs(vm: KasaViewModel) {
    when (vm.cashierDialog) {
        CashierDialog.Menu -> MenuDialog(vm)
        CashierDialog.PriceChange -> PriceChangeDialog(vm)
        CashierDialog.LineDiscount -> DiscountDialog(vm, wholeReceipt = false)
        CashierDialog.ReceiptDiscount -> DiscountDialog(vm, wholeReceipt = true)
        CashierDialog.Park -> ParkDialog(vm)
        CashierDialog.CashMove -> CashMoveDialog(vm)
        CashierDialog.CloseShift -> CloseShiftDialog(vm)
        CashierDialog.VoidReceipt -> VoidReceiptDialog(vm)
        CashierDialog.Keys -> KeysDialog(vm)
        else -> Unit
    }
    vm.managerRequest?.let { ManagerPinDialog(vm, it.title) }
}

@Composable
private fun MenuDialog(vm: KasaViewModel) {
    val context = LocalContext.current
    val items: List<Triple<ImageVector, String, () -> Unit>> = listOf(
        Triple(Ic.tag, "Zmiana ceny") { vm.cashierOpen(CashierDialog.PriceChange) },
        Triple(Ic.percent, "Rabat na pozycję") { vm.cashierOpen(CashierDialog.LineDiscount) },
        Triple(Ic.badgePercent, "Rabat na paragon") { vm.cashierOpen(CashierDialog.ReceiptDiscount) },
        Triple(Ic.pause, "Odłóż / przywołaj paragon") { vm.cashierOpen(CashierDialog.Park) },
        Triple(Ic.coins, "Wpłata / wypłata (KP / KW)") { vm.cashierOpen(CashierDialog.CashMove) },
        Triple(Ic.receiptText, "Kopia ostatniego paragonu") {
            vm.cashierCloseDialog()
            vm.cashierCopyLast()?.let { sharePdf(context, it, "Kopia paragonu") }
        },
        Triple(Ic.receipt, "E-paragon (kod QR)") { vm.cashierOpen(CashierDialog.EReceipt) },
        Triple(Ic.chartBar, "Raport dobowy") { vm.cashierOpen(CashierDialog.Report) },
        Triple(Ic.xCircle, "Anuluj paragon") { vm.cashierOpen(CashierDialog.VoidReceipt) },
        Triple(Ic.calculator, "Zamknij zmianę (liczenie kasety)") { vm.cashierOpen(CashierDialog.CloseShift) },
        Triple(Ic.keyboard, "Skróty klawiszowe") { vm.cashierOpen(CashierDialog.Keys) },
        Triple(Ic.logout, "Przerwa (zamknij kasę)") { vm.cashierCloseDialog(); vm.cashierLogout() },
    )
    KDialog("Menu kasjera", vm::cashierCloseDialog, width = 860.dp, icon = Ic.menu) {
        items.chunked(4).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                row.forEach { (icon, label, action) -> IconTile(icon, label, action, Modifier.weight(1f).height(110.dp)) }
                repeat(4 - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

/** Kwota wpisywana z klawiatury („12,50”). */
@Composable
private fun AmountPad(text: String, onChange: (String) -> Unit, placeholder: String = "0,00 zł") {
    Display(if (text.isEmpty()) "" else "$text zł", placeholder)
    Keypad(
        onDigit = { c ->
            val ok = when {
                c == ',' -> text.isNotEmpty() && !text.contains(',')
                text.contains(',') -> text.substringAfter(',').length < 2
                else -> text.length < 6
            }
            if (ok) onChange(text + c)
        },
        onBackspace = { onChange(text.dropLast(1)) },
        onClear = { onChange("") },
        comma = true,
        keyHeight = 50.dp,
    )
}

@Composable
private fun ReasonChips(reasons: List<String>, selected: String, onSelect: (String) -> Unit) {
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        reasons.forEach { r ->
            KButton(r, { onSelect(r) }, Modifier.weight(1f), kind = if (selected == r) BtnKind.Primary else BtnKind.Secondary, height = 46.dp, fontSize = 14.sp)
        }
    }
}

@Composable
private fun PriceChangeDialog(vm: KasaViewModel) {
    val line = vm.lines.firstOrNull { it.id == vm.selectedLineId } ?: vm.lines.lastOrNull()
    var text by remember { mutableStateOf("") }
    var reason by remember { mutableStateOf("") }
    KDialog("Zmiana ceny", vm::cashierCloseDialog, width = 560.dp, icon = Ic.tag, actions = {
        KButton("Anuluj", vm::cashierCloseDialog, Modifier.weight(1f), kind = BtnKind.Secondary)
        KButton("Zmień cenę", { CashierMath.parseCash(text)?.let { vm.cashierChangePrice(it, reason) } }, Modifier.weight(1f),
            enabled = line != null && CashierMath.parseCash(text) != null)
    }) {
        if (line == null) {
            NoticeStrip("Najpierw dodaj albo zaznacz pozycję w tabeli", NoticeKind.Warn)
            return@KDialog
        }
        Text(line.product.name + " — teraz " + formatPrice(line.product.price) + if (line.isWeighed) "/kg" else "", fontSize = 18.sp,
            fontWeight = FontWeight.Medium)
        ReasonChips(listOf("Błąd ceny na półce", "Uszkodzone", "Krótka data"), reason) { reason = it }
        AmountPad(text, { text = it })
        if (vm.settings.num(Opt.MaxDiscount) < 100) Text("Bez PIN-u kierownika: tylko kierownik", fontSize = 13.sp, color = K.p.ink3)
    }
}

@Composable
private fun DiscountDialog(vm: KasaViewModel, wholeReceipt: Boolean) {
    var percent by remember { mutableStateOf(0) }
    var amountText by remember { mutableStateOf("") }
    var reason by remember { mutableStateOf("") }
    val max = vm.settings.num(Opt.MaxDiscount)
    val amount = CashierMath.parseCash(amountText) ?: 0
    val line = vm.lines.firstOrNull { it.id == vm.selectedLineId } ?: vm.lines.lastOrNull()
    KDialog(if (wholeReceipt) "Rabat na paragon" else "Rabat na pozycję", vm::cashierCloseDialog, width = 600.dp, icon = Ic.percent, actions = {
        KButton("Anuluj", vm::cashierCloseDialog, Modifier.weight(1f), kind = BtnKind.Secondary)
        KButton("Udziel rabatu", {
            if (wholeReceipt) vm.cashierReceiptDiscount(percent, amount, reason) else vm.cashierLineDiscount(percent, amount, reason)
        }, Modifier.weight(1f), enabled = percent > 0 || amount > 0)
    }) {
        if (!wholeReceipt) Text(line?.product?.name ?: "Brak pozycji", fontSize = 18.sp, fontWeight = FontWeight.Medium)
        Text("Procent (najwyżej $max%)", fontSize = 15.sp, color = K.p.ink2)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            listOf(5, 10, 15, 20, 30, 50).filter { it <= max }.forEach { v ->
                KButton("$v%", { percent = if (percent == v) 0 else v; amountText = "" }, Modifier.weight(1f),
                    kind = if (percent == v) BtnKind.Primary else BtnKind.Secondary, height = 48.dp)
            }
        }
        Text("albo kwota", fontSize = 15.sp, color = K.p.ink2)
        AmountPad(amountText, { amountText = it; percent = 0 })
        ReasonChips(listOf("Stały klient", "Uszkodzone", "Reklamacja", "Promocja"), reason) { reason = it }
    }
}

@Composable
private fun ParkDialog(vm: KasaViewModel) {
    val p = K.p
    var note by remember { mutableStateOf("") }
    KDialog("Odłożone paragony", vm::cashierCloseDialog, width = 640.dp, icon = Ic.pause) {
        if (vm.lines.isNotEmpty()) {
            Panel(padding = PaddingValues(14.dp)) {
                Text("Bieżący paragon: ${vm.lines.size} poz., ${formatPrice(vm.totals.toPay)}", fontSize = 17.sp, fontWeight = FontWeight.Medium)
                Spacer(Modifier.height(8.dp))
                KTextField(note, { note = it.take(40) }, "Notatka, np. „klient poszedł po mleko”")
                Spacer(Modifier.height(8.dp))
                KButton("Odłóż bieżący paragon", { vm.cashierPark(note) }, Modifier.fillMaxWidth(), icon = Ic.pause)
            }
        }
        val parked = vm.shop.parked.all
        if (parked.isEmpty()) Text("Nie ma odłożonych paragonów.", fontSize = 16.sp, color = p.ink2)
        parked.forEach { r ->
            Panel(padding = PaddingValues(14.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Column(Modifier.weight(1f)) {
                        Text("Nr ${r.id} · ${formatPrice(r.total)} · ${r.lines.size} poz.", fontSize = 17.sp, fontWeight = FontWeight.Medium)
                        Text(Dates.time(r.time).take(5) + " · " + r.cashier + (if (r.note.isNotBlank()) " · ${r.note}" else ""), fontSize = 14.sp, color = p.ink2)
                    }
                    KButton("Przywołaj", { vm.cashierRecall(r.id) }, enabled = vm.lines.isEmpty(), height = 46.dp, fontSize = 15.sp)
                }
            }
        }
    }
}

@Composable
private fun CashMoveDialog(vm: KasaViewModel) {
    var payIn by remember { mutableStateOf(true) }
    var text by remember { mutableStateOf("") }
    var reason by remember { mutableStateOf("") }
    val amount = CashierMath.parseCash(text)
    KDialog("Wpłata / wypłata z kasety", vm::cashierCloseDialog, width = 600.dp, icon = Ic.coins, actions = {
        KButton("Anuluj", vm::cashierCloseDialog, Modifier.weight(1f), kind = BtnKind.Secondary)
        KButton(if (payIn) "Wpłać (KP)" else "Wypłać (KW)", { amount?.let { vm.cashierCashMove(payIn, it, reason) } }, Modifier.weight(1f),
            enabled = amount != null && reason.isNotBlank())
    }) {
        Text("W kasecie (na niby): ${formatPrice(vm.shop.cash.total)}", fontSize = 17.sp, color = K.p.ink2)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            KButton("Wpłata (KP)", { payIn = true; reason = "" }, Modifier.weight(1f), kind = if (payIn) BtnKind.Primary else BtnKind.Secondary, height = 48.dp)
            KButton("Wypłata (KW)", { payIn = false; reason = "" }, Modifier.weight(1f), kind = if (!payIn) BtnKind.Primary else BtnKind.Secondary, height = 48.dp)
        }
        ReasonChips(if (payIn) listOf("Wpłata drobnych", "Zwrot zaliczki", "Inne") else listOf("Odbiór do sejfu", "Zakupy sklepowe", "Inne"), reason) { reason = it }
        AmountPad(text, { text = it })
    }
}

@Composable
private fun CloseShiftDialog(vm: KasaViewModel) {
    val p = K.p
    val context = LocalContext.current
    val report = vm.shiftReport()
    val counts = remember { mutableStateMapOf<Denomination, Int>() }
    KDialog("Zamknięcie zmiany", vm::cashierCloseDialog, width = 860.dp, icon = Ic.calculator, actions = {
        KButton("Anuluj", vm::cashierCloseDialog, Modifier.weight(1f), kind = BtnKind.Secondary)
        KButton("Wpisz stan kasety z kasy", {
            counts.clear(); counts.putAll(vm.shop.cash.counts)
        }, Modifier.weight(1f), kind = BtnKind.Secondary)
        KButton("Zamknij zmianę", {
            vm.cashierCloseShift(counts.toMap())?.let { sharePdf(context, it, "Raport zmiany") }
        }, Modifier.weight(1f), kind = BtnKind.Pay, enabled = report != null && vm.lines.isEmpty())
    }) {
        if (report == null) {
            NoticeStrip("Brak otwartej zmiany", NoticeKind.Warn)
            return@KDialog
        }
        Row(horizontalArrangement = Arrangement.spacedBy(24.dp)) {
            BigValue("Paragony", "${report.receipts}")
            BigValue("Sprzedaż", formatPrice(report.revenue))
            BigValue("Powinno być w kasecie", formatPrice(report.expectedCash))
            val counted = counts.toMap().cashTotal()
            BigValue("Policzono", formatPrice(counted), color = if (counted == report.expectedCash) p.ok else p.sale)
        }
        Text("Przelicz banknoty i monety w kasecie:", fontSize = 16.sp, color = p.ink2)
        Denomination.entries.filter { it.accepted || it.isNote }.chunked(4).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                row.forEach { d ->
                    val n = counts[d] ?: 0
                    Row(Modifier.weight(1f), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text(d.label, fontSize = 15.sp, modifier = Modifier.width(62.dp))
                        KButton("", { counts[d] = (n - 1).coerceAtLeast(0) }, kind = BtnKind.Secondary, icon = Ic.minus, height = 40.dp)
                        Text("$n", fontSize = 17.sp, fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center, modifier = Modifier.width(34.dp),
                            style = TextStyle(fontFeatureSettings = TABULAR))
                        KButton("", { counts[d] = n + 1 }, kind = BtnKind.Secondary, icon = Ic.plus, height = 40.dp)
                    }
                }
                repeat(4 - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
        Text("Gotówka ${formatPrice(report.cash)} · karta ${formatPrice(report.card)} · KP ${formatPrice(report.payIns)} · KW ${formatPrice(report.payOuts)}" +
            " · cashback ${formatPrice(report.cashback)} · storna: ${report.voids}", fontSize = 14.sp, color = p.ink2)
    }
}

@Composable
private fun VoidReceiptDialog(vm: KasaViewModel) {
    var reason by remember { mutableStateOf("") }
    KDialog("Anulowanie paragonu", vm::cashierCloseDialog, width = 600.dp, icon = Ic.xCircle, actions = {
        KButton("Nie anuluj", vm::cashierCloseDialog, Modifier.weight(1f), kind = BtnKind.Secondary)
        KButton("Anuluj paragon", { vm.cashierVoidReceipt(reason) }, Modifier.weight(1f), kind = BtnKind.Danger, enabled = reason.isNotBlank())
    }) {
        Text("Paragon: ${vm.lines.size} poz., ${formatPrice(vm.totals.toPay)}", fontSize = 18.sp, fontWeight = FontWeight.Medium)
        Text("Powód:", fontSize = 15.sp, color = K.p.ink2)
        ReasonChips(listOf("Klient zrezygnował", "Brak środków"), reason) { reason = it }
        ReasonChips(listOf("Błąd kasjera", "Awaria terminala"), reason) { reason = it }
    }
}

@Composable
private fun KeysDialog(vm: KasaViewModel) {
    val keys = listOf(
        "Cyfry i przecinek" to "wpisywanie kodu, ilości, kwoty",
        "Enter" to "KOD PLU (dodaj wpisany kod)",
        "F1" to "ILOŚĆ ×", "F2" to "KOD PLU", "F3" to "WAŻENIE", "F4 / Delete" to "STORNO",
        "F5" to "KARTA", "F6" to "GOTÓWKA", "F7" to "Wyszukaj towar", "F8" to "Karta lojalnościowa",
        "F9" to "Rabat na pozycję", "F10" to "MENU", "F12" to "Ta ściągawka", "Esc" to "Wyczyść / zamknij okienko",
        "Backspace" to "Usuń ostatnią cyfrę",
    )
    KDialog("Skróty klawiszowe", vm::cashierCloseDialog, width = 640.dp, icon = Ic.keyboard) {
        Text("Działają z klawiaturą USB albo Bluetooth podłączoną do tabletu.", fontSize = 15.sp, color = K.p.ink2)
        keys.forEach { (k, v) ->
            Row(verticalAlignment = Alignment.CenterVertically) {
                Tag(k, color = K.p.ink, background = K.p.field, modifier = Modifier.width(140.dp))
                Spacer(Modifier.width(14.dp))
                Text(v, fontSize = 16.sp)
            }
        }
    }
}

@Composable
private fun ManagerPinDialog(vm: KasaViewModel, title: String) {
    var pin by remember(title) { mutableStateOf("") }
    var error by remember(title) { mutableStateOf(false) }
    KDialog("PIN kierownika", vm::cancelManager, width = 460.dp, icon = Ic.key) {
        Text(title, fontSize = 18.sp, fontWeight = FontWeight.Medium)
        Text("Tę operację zatwierdza kierownik zmiany.", fontSize = 15.sp, color = K.p.ink2)
        Display("●".repeat(pin.length), "PIN kierownika")
        if (error) NoticeStrip("To nie jest PIN kierownika", NoticeKind.Error)
        Keypad(onDigit = {
            if (pin.length < 8) pin += it
            error = false
            if (pin.length >= 4 && vm.managerPin(pin)) pin = ""
        }, onBackspace = { pin = pin.dropLast(1) }, onClear = { pin = ""; error = false }, keyHeight = 52.dp)
        KButton("Zatwierdź", { error = !vm.managerPin(pin); pin = "" }, Modifier.fillMaxWidth(), enabled = pin.length >= 4)
    }
}
