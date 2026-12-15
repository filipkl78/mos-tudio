package pl.mostudio.kasa.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import kotlinx.coroutines.delay
import pl.mostudio.kasa.data.CashierMath
import pl.mostudio.kasa.data.Dates
import pl.mostudio.kasa.data.ReceiptContent
import pl.mostudio.kasa.data.ReceiptPdf
import pl.mostudio.kasa.data.SaleRecord
import pl.mostudio.kasa.data.bundleLabel
import pl.mostudio.kasa.data.formatAmount
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.ui.CashierDialog
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.Screen
import pl.mostudio.kasa.ui.theme.SaleRed

/*
 * Kasa pracownika (z kasjerem): tabela pozycji z VAT, klawiatura z ILOŚĆ ×, KOD PLU, WAŻENIE, STORNO,
 * płatność kartą i gotówką, klawisze funkcyjne (karta klienta, wyszukiwanie, zwrot, faktura, e-paragon,
 * cashback, przerwa, raport dobowy). Ekran dla obsługi — po polsku.
 */

private val Navy = Color(0xFF1F3A52)
private val PosBackground = Color(0xFFE9EDF2)
private val KeyGray = Color(0xFFE4E7EB)
private val KeyBlue = Color(0xFF3D6FA8)
private val KeyRed = Color(0xFFC0392B)
private val KeyAmber = Color(0xFFE6A817)
private val KeyGreen = Color(0xFF2E8B57)
private val FnSlate = Color(0xFF4A5563)
private val RowSelected = Color(0xFFFFECB3)

@Composable
fun CashierApp(vm: KasaViewModel) {
    if (vm.cashier == null) CashierLogin(vm) else CashierScreen(vm)
}

// ------------------------------------------------------------------ Logowanie kasjera

@Composable
private fun CashierLogin(vm: KasaViewModel) {
    var pin by remember { mutableStateOf("") }
    var error by remember { mutableStateOf(false) }
    Box(
        Modifier
            .fillMaxSize()
            .background(Navy),
        contentAlignment = Alignment.Center,
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Text("${vm.settings.kioskName.uppercase()} · ${vm.settings.storeName}", color = Color.White.copy(alpha = 0.8f),
                style = MaterialTheme.typography.titleLarge)
            Text("KASA ZAMKNIĘTA", color = Color.White, fontSize = 44.sp, fontWeight = FontWeight.Black)
            Text("Kasjer: wpisz swój PIN, aby otworzyć kasę", color = Color.White.copy(alpha = 0.85f), style = MaterialTheme.typography.titleMedium)
            Surface(shape = RoundedCornerShape(20.dp), color = Color.White, modifier = Modifier.width(380.dp)) {
                Column(Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    CodeDisplay("•".repeat(pin.length), placeholder = "PIN")
                    if (error) Text("Nieprawidłowy PIN", color = SaleRed, style = MaterialTheme.typography.titleMedium)
                    NumericKeypad(
                        onDigit = { if (pin.length < 8) pin += it; error = false },
                        onBackspace = { pin = pin.dropLast(1) },
                        onClear = { pin = "" },
                        keyHeight = 56.dp,
                    )
                    Button(
                        onClick = {
                            error = !vm.cashierLogin(pin)
                            pin = ""
                        },
                        enabled = pin.length >= 4,
                        colors = ButtonDefaults.buttonColors(containerColor = KeyGreen),
                        modifier = Modifier.fillMaxWidth().height(58.dp),
                    ) { Text("Otwórz kasę", fontSize = 20.sp) }
                    if (vm.shop.employees.usesDefaultPin) {
                        Text("Na start: kierownik, PIN 1234", color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center,
                            modifier = Modifier.fillMaxWidth())
                    }
                }
            }
            TextButton(onClick = { vm.requestStaff(pl.mostudio.kasa.ui.StaffAction.Help) }) {
                Text("Panel obsługi (zmiana na kasę samoobsługową)", color = Color.White)
            }
        }
    }
}

// ------------------------------------------------------------------ Ekran kasy

@Composable
private fun CashierScreen(vm: KasaViewModel) {
    Column(
        Modifier
            .fillMaxSize()
            .background(PosBackground)
    ) {
        CashierHeader(vm)
        Row(
            Modifier
                .weight(1f)
                .fillMaxWidth()
                .padding(10.dp),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Column(Modifier.weight(1.85f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                ItemsTable(vm, Modifier.weight(1f))
                ToPayBar(vm)
            }
            Column(Modifier.weight(1f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                ScanInfo(vm)
                Keypad(vm, Modifier.weight(1f))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.height(86.dp)) {
                    PosKey("KARTA", KeyGreen, Color.White, Modifier.weight(1f).fillMaxHeight(), fontSize = 22.sp, onClick = vm::cashierPayCard)
                    PosKey("GOTÓWKA", KeyGreen, Color.White, Modifier.weight(1f).fillMaxHeight(), fontSize = 22.sp, onClick = vm::cashierPayCash)
                }
            }
        }
        FunctionKeys(vm)
    }
    // Okienka i komunikaty
    if (vm.needsAgeCheck && vm.screen == Screen.Shopping && !vm.cardInProgress) AgeConfirm(vm)
    if (vm.cardInProgress) CardTerminal(vm)
    if (vm.screen == Screen.Finished) vm.completed?.let { FinishedOverlay(vm, it) }
    when (vm.cashierDialog) {
        CashierDialog.Search -> SearchDialog(vm)
        CashierDialog.Return -> ReturnDialog(vm)
        CashierDialog.Cashback -> CashbackDialog(vm)
        CashierDialog.Report -> ReportDialog(vm)
        CashierDialog.EReceipt -> EReceiptDialog(vm)
        else -> Unit
    }
    CashierExtraDialogs(vm)
}

@Composable
private fun CashierHeader(vm: KasaViewModel) {
    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    LaunchedEffect(Unit) {
        while (true) {
            now = System.currentTimeMillis()
            delay(1000)
        }
    }
    val who = vm.cashier
    Row(
        Modifier
            .fillMaxWidth()
            .background(Navy)
            .padding(horizontal = 18.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(18.dp),
    ) {
        Text("${vm.settings.kioskName.uppercase()} · ${vm.settings.storeName}", color = Color.White, fontSize = 22.sp, fontWeight = FontWeight.Bold,
            maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
        StatusDot("Drukarka paragonów (na niby)", true)
        StatusDot("Terminal płatniczy", true)
        StatusDot("Serwer sklepu", vm.panelAddress != null && vm.panelError == null)
        if (who != null) Text("Kasjer: ${vm.cashierNumber(who)} ${CashierMath.shortName(who.name)}", color = Color.White, fontSize = 17.sp)
        Text(Dates.dateTime(now), color = Color.White, fontSize = 17.sp)
    }
}

@Composable
private fun StatusDot(label: String, ok: Boolean) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        Box(Modifier.size(10.dp).background(if (ok) Color(0xFF4CD07D) else Color(0xFFE57373), CircleShape))
        Text(label, color = Color.White, fontSize = 15.sp)
    }
}

@Composable
private fun ItemsTable(vm: KasaViewModel, modifier: Modifier) {
    val ctx = vm.priceContext
    val totals = vm.totals
    val listState = rememberLazyListState()
    LaunchedEffect(vm.lastLineId, vm.lines.size) {
        val index = vm.lines.indexOfFirst { it.id == vm.lastLineId }
        if (index >= 0) listState.animateScrollToItem(index)
    }
    Surface(shape = RoundedCornerShape(10.dp), color = Color.White, modifier = modifier.fillMaxWidth()) {
        Column {
            TableRow(
                listOf("#", "Towar", "Ilość", "Cena", "Wartość", "VAT"),
                header = true,
                modifier = Modifier.background(Color(0xFFDDE2E8)),
            )
            LazyColumn(state = listState, modifier = Modifier.weight(1f)) {
                itemsIndexed(vm.lines, key = { _, l -> l.id }) { i, line ->
                    val selected = line.id == vm.selectedLineId || (vm.selectedLineId == null && line.id == vm.lastLineId)
                    Column(
                        Modifier
                            .background(if (selected) RowSelected else Color.Transparent)
                            .clickable { vm.cashierSelect(line.id) }
                    ) {
                        TableRow(
                            listOf(
                                (i + 1).toString(),
                                line.product.name + (if (line.product.ageRestricted) " (18+)" else "") +
                                    (line.overriddenFrom?.let { " — cena zmieniona" } ?: ""),
                                if (line.isWeighed) formatAmount(line.amount, true) else "${line.quantity} szt",
                                formatPrice(line.product.price).removeSuffix(" zł"),
                                formatPrice(line.regularTotal).removeSuffix(" zł"),
                                line.product.vat.letter.toString(),
                            ),
                        )
                        ctx.discounts(line).forEach { (label, amount) ->
                            DiscountRow(label, formatPrice(-amount).removeSuffix(" zł"))
                        }
                        if (line.depositTotal > 0) DiscountRow("Kaucja za opakowanie", "+" + formatPrice(line.depositTotal).removeSuffix(" zł"), color = Color(0xFF546E7A))
                        HorizontalDivider(color = Color(0xFFEEF0F3))
                    }
                }
                items(totals.bundles) { b -> DiscountRow(bundleLabel(b.label), formatPrice(-b.value).removeSuffix(" zł")) }
                items(totals.coupons.filter { it.value > 0 }) { c -> DiscountRow("Kupon: " + c.label, formatPrice(-c.value).removeSuffix(" zł")) }
                items(totals.rewards.filter { it.value > 0 }) { r -> DiscountRow(r.label, formatPrice(-r.value).removeSuffix(" zł")) }
                items(totals.vouchers.filter { it.value > 0 }) { v -> DiscountRow(v.label, formatPrice(-v.value).removeSuffix(" zł"), color = KeyGreen) }
                items(totals.giftCards.filter { it.value > 0 }) { g -> DiscountRow(g.label, formatPrice(-g.value).removeSuffix(" zł"), color = KeyGreen) }
            }
            Row(
                Modifier
                    .fillMaxWidth()
                    .background(Color(0xFFF1F3F6))
                    .padding(horizontal = 16.dp, vertical = 10.dp),
                horizontalArrangement = Arrangement.spacedBy(18.dp),
            ) {
                totals.vat.forEach { r -> Text("${r.vat.letter} ${r.vat.percent}%: ${formatPrice(r.gross).removeSuffix(" zł")}", fontSize = 16.sp) }
                Spacer(Modifier.weight(1f))
                Text("Pozycji: ${vm.lines.size} · Karta lojalnościowa: ${if (vm.loyaltyActive) "tak" else "—"}" +
                    (vm.buyerNip?.let { " · NIP: tak" } ?: "") + (vm.shop.parked.all.size.takeIf { it > 0 }?.let { " · odłożone: $it" } ?: ""), fontSize = 16.sp)
            }
        }
    }
}

private val COLUMN_WEIGHTS = listOf(0.35f, 3.2f, 1.1f, 0.9f, 1.0f, 0.5f)

@Composable
private fun TableRow(cells: List<String>, modifier: Modifier = Modifier, header: Boolean = false) {
    Row(modifier.fillMaxWidth().padding(horizontal = 14.dp, vertical = if (header) 10.dp else 12.dp), verticalAlignment = Alignment.CenterVertically) {
        cells.forEachIndexed { i, c ->
            Text(
                c,
                modifier = Modifier.weight(COLUMN_WEIGHTS[i]),
                textAlign = if (i >= 2) TextAlign.End else TextAlign.Start,
                fontWeight = if (header) FontWeight.Bold else FontWeight.Normal,
                fontSize = if (header) 16.sp else 19.sp,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                color = if (header) Color(0xFF37474F) else Color(0xFF1B2B28),
            )
        }
    }
}

@Composable
private fun DiscountRow(label: String, value: String, color: Color = SaleRed) {
    Row(Modifier.fillMaxWidth().padding(start = 14.dp, end = 14.dp, bottom = 6.dp)) {
        Spacer(Modifier.weight(COLUMN_WEIGHTS[0]))
        Text(label, color = color, fontSize = 16.sp, modifier = Modifier.weight(COLUMN_WEIGHTS[1] + COLUMN_WEIGHTS[2] + COLUMN_WEIGHTS[3]),
            maxLines = 1, overflow = TextOverflow.Ellipsis)
        Text(value, color = color, fontSize = 16.sp, textAlign = TextAlign.End, modifier = Modifier.weight(COLUMN_WEIGHTS[4]))
        Spacer(Modifier.weight(COLUMN_WEIGHTS[5]))
    }
}

@Composable
private fun ToPayBar(vm: KasaViewModel) {
    val totals = vm.totals
    Row(
        Modifier
            .fillMaxWidth()
            .background(Navy, RoundedCornerShape(10.dp))
            .padding(horizontal = 22.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text("DO ZAPŁATY", color = Color.White, fontSize = 26.sp)
            if (vm.cashback > 0) Text("+ wypłata gotówki (cashback) ${formatPrice(vm.cashback)} — tylko kartą", color = Color(0xFFFFE082), fontSize = 15.sp)
            if (totals.discount > 0) Text("Rabaty: ${formatPrice(-totals.discount)}", color = Color(0xFFB0BEC5), fontSize = 15.sp)
        }
        Text(formatPrice(totals.toPay), color = Color.White, fontSize = 52.sp, fontWeight = FontWeight.Black)
    }
}

@Composable
private fun ScanInfo(vm: KasaViewModel) {
    val last = vm.lines.firstOrNull { it.id == vm.lastLineId }
    Surface(shape = RoundedCornerShape(10.dp), color = Color.White) {
        Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(buildString {
                append("Ostatnio zeskanowano: ")
                append(last?.product?.name ?: "—")
            }, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text("Waga: 0,000 kg · Skaner: gotowy" + (vm.cashierQty?.let { " · Ilość: ${formatAmount(it, it != Math.floor(it)).removeSuffix(" szt.")} ×" } ?: ""),
                fontSize = 16.sp, color = Color(0xFF546E7A))
            Surface(
                shape = RoundedCornerShape(6.dp),
                border = BorderStroke(2.dp, Navy),
                modifier = Modifier.fillMaxWidth().height(58.dp),
            ) {
                Row(Modifier.padding(horizontal = 14.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        if (vm.cashierInput.isNotEmpty()) vm.cashierInput else "EAN:  " + vm.lastCode,
                        fontFamily = FontFamily.Monospace, fontSize = 26.sp, maxLines = 1, modifier = Modifier.weight(1f),
                        color = if (vm.cashierInput.isNotEmpty()) Color.Black else Color(0xFF455A64),
                    )
                    if (vm.cashierInput.isNotEmpty() || vm.cashierQty != null) {
                        TextButton(onClick = vm::cashierBackspace) { KIcon(pl.mostudio.kasa.ui.icons.Ic.arrowLeft, size = 24.dp, tint = Navy) }
                        TextButton(onClick = vm::cashierClear) { Text("C", fontSize = 22.sp) }
                    }
                }
            }
            vm.notice?.let { n -> Text(n.text, color = if (n.isError) SaleRed else KeyGreen, fontSize = 16.sp, maxLines = 2) }
        }
    }
}

@Composable
private fun Keypad(vm: KasaViewModel, modifier: Modifier) {
    val rows = listOf(
        listOf("7", "8", "9", "ILOŚĆ ×"),
        listOf("4", "5", "6", "KOD PLU"),
        listOf("1", "2", "3", "WAŻENIE"),
        listOf("0", ",", "STORNO", "WEZWIJ\nKIEROWNIKA"),
    )
    Column(modifier, verticalArrangement = Arrangement.spacedBy(8.dp)) {
        rows.forEach { row ->
            Row(Modifier.weight(1f), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                row.forEach { key ->
                    val (bg, fg) = when (key) {
                        "ILOŚĆ ×", "KOD PLU", "WAŻENIE" -> KeyBlue to Color.White
                        "STORNO" -> KeyRed to Color.White
                        "WEZWIJ\nKIEROWNIKA" -> KeyAmber to Color(0xFF2B2B2B)
                        else -> KeyGray to Color(0xFF1B2B28)
                    }
                    val digit = key.length == 1
                    PosKey(key, bg, fg, Modifier.weight(1f).fillMaxHeight(), fontSize = if (digit) 32.sp else if (key.contains("KIEROWNIKA")) 13.sp else 16.sp) {
                        when (key) {
                            "ILOŚĆ ×" -> vm.cashierQuantity()
                            "KOD PLU" -> vm.cashierPlu()
                            "WAŻENIE" -> vm.cashierWeigh()
                            "STORNO" -> vm.cashierStorno()
                            "WEZWIJ\nKIEROWNIKA" -> vm.requestStaff(pl.mostudio.kasa.ui.StaffAction.Help)
                            else -> vm.cashierType(key.first())
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun PosKey(label: String, bg: Color, fg: Color, modifier: Modifier, fontSize: TextUnit = 18.sp, onClick: () -> Unit) {
    Surface(
        shape = RoundedCornerShape(8.dp),
        color = bg,
        shadowElevation = 1.dp,
        modifier = modifier.clickable(onClick = onClick),
    ) {
        Box(contentAlignment = Alignment.Center, modifier = Modifier.padding(4.dp)) {
            Text(label, color = fg, fontSize = fontSize, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center, lineHeight = fontSize * 1.1f)
        }
    }
}

@Composable
private fun FunctionKeys(vm: KasaViewModel) {
    val keys: List<Pair<String, () -> Unit>> = listOf(
        "Karta lojalnościowa /\naplikacja" to vm::openLoyalty,
        "Wyszukaj towar" to { vm.cashierOpen(CashierDialog.Search) },
        "Zwrot towaru" to { vm.cashierOpen(CashierDialog.Return) },
        "Faktura (NIP)" to vm::openNip,
        "E-paragon" to { vm.cashierOpen(CashierDialog.EReceipt) },
        "Wypłata gotówki\n(cashback)" to { vm.cashierOpen(CashierDialog.Cashback) },
        "Rabat" to { vm.cashierOpen(CashierDialog.LineDiscount) },
        "MENU" to { vm.cashierOpen(CashierDialog.Menu) },
    )
    Row(
        Modifier
            .fillMaxWidth()
            .height(78.dp)
            .padding(start = 10.dp, end = 10.dp, bottom = 10.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        keys.forEach { (label, action) ->
            PosKey(label, FnSlate, Color.White, Modifier.weight(1f).fillMaxHeight(), fontSize = 15.sp, onClick = action)
        }
    }
}

// ------------------------------------------------------------------ Okienka

@Composable
private fun PosDialog(onDismiss: () -> Unit, width: Dp = 620.dp, content: @Composable () -> Unit) {
    Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Surface(shape = RoundedCornerShape(16.dp), color = Color.White, modifier = Modifier.widthIn(max = width).padding(16.dp)) {
            Column(Modifier.padding(22.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) { content() }
        }
    }
}

@Composable
private fun AgeConfirm(vm: KasaViewModel) {
    PosDialog(onDismiss = {}) {
        Text("Produkt dla pełnoletnich (18+)", style = MaterialTheme.typography.headlineSmall)
        Text("Sprawdź dokument klienta. Czy klient ma ukończone 18 lat?", style = MaterialTheme.typography.titleMedium)
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Button(onClick = { vm.cashierAge(true) }, colors = ButtonDefaults.buttonColors(containerColor = KeyGreen),
                modifier = Modifier.weight(1f).height(58.dp)) { Text("Tak, pełnoletni", fontSize = 18.sp) }
            Button(onClick = { vm.cashierAge(false) }, colors = ButtonDefaults.buttonColors(containerColor = KeyRed),
                modifier = Modifier.weight(1f).height(58.dp)) { Text("Nie — usuń produkty 18+", fontSize = 18.sp) }
        }
    }
}

@Composable
private fun CardTerminal(vm: KasaViewModel) {
    PosDialog(onDismiss = {}, width = 460.dp) {
        Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
            KIcon(pl.mostudio.kasa.ui.icons.Ic.card, size = 64.dp, tint = Navy)
            Text("Terminal: klient przykłada kartę…", style = MaterialTheme.typography.titleLarge, textAlign = TextAlign.Center)
            Text(formatPrice(vm.totals.toPay + vm.cashback), fontSize = 40.sp, fontWeight = FontWeight.Black)
            if (vm.cashback > 0) Text("w tym wypłata gotówki ${formatPrice(vm.cashback)}", color = Color(0xFF8D6E00))
            CircularProgressIndicator()
            Text("Płatność na niby — nic nie jest pobierane", color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
private fun FinishedOverlay(vm: KasaViewModel, sale: SaleRecord) {
    val context = LocalContext.current
    PosDialog(onDismiss = vm::resetAll, width = 860.dp) {
        Row(horizontalArrangement = Arrangement.spacedBy(20.dp)) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("Paragon nr ${sale.number} zapisany", style = MaterialTheme.typography.headlineMedium)
                Text("${sale.method}: ${formatPrice(sale.toPay)}", style = MaterialTheme.typography.titleLarge)
                if (sale.change > 0) {
                    Text("RESZTA DLA KLIENTA", style = MaterialTheme.typography.titleMedium, color = KeyGreen)
                    Text(formatPrice(sale.change), fontSize = 54.sp, fontWeight = FontWeight.Black, color = KeyGreen)
                }
                if (sale.cashback > 0) Text("Wypłać klientowi gotówkę: ${formatPrice(sale.cashback)}", style = MaterialTheme.typography.titleLarge,
                    color = Color(0xFF8D6E00))
                vm.receiptUrl(sale)?.let { url ->
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        QrImage(url, Modifier.size(130.dp))
                        Text("E-paragon: klient skanuje kod telefonem (ta sama sieć Wi-Fi)", style = MaterialTheme.typography.bodyLarge)
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedButton(onClick = { shareReceipt(context, sale, vm.receiptFile(sale)) }, modifier = Modifier.height(54.dp)) {
                        Text("Udostępnij PDF")
                    }
                    Button(onClick = vm::resetAll, colors = ButtonDefaults.buttonColors(containerColor = KeyGreen), modifier = Modifier.height(54.dp)) {
                        Text("Następny klient (${vm.secondsToReset} s)", fontSize = 18.sp)
                    }
                }
            }
            Box(Modifier.width(320.dp).heightIn(max = 520.dp)) { ReceiptView(ReceiptContent.forSale(sale)) }
        }
    }
}

@Composable
private fun SearchDialog(vm: KasaViewModel) {
    var query by remember { mutableStateOf("") }
    val results = remember(query, vm.shop.products.all.size) {
        val q = query.trim()
        vm.shop.products.all.filter { !it.isBag && (q.isEmpty() || it.name.contains(q, true) || it.code.startsWith(q)) }.sortedBy { it.name }.take(80)
    }
    PosDialog(onDismiss = vm::cashierCloseDialog, width = 700.dp) {
        Text("Wyszukaj towar", style = MaterialTheme.typography.headlineSmall)
        OutlinedTextField(value = query, onValueChange = { query = it }, singleLine = true, placeholder = { Text("Nazwa albo początek kodu") },
            modifier = Modifier.fillMaxWidth())
        LazyColumn(Modifier.heightIn(max = 420.dp)) {
            items(results, key = { it.code }) { p ->
                Row(
                    Modifier
                        .fillMaxWidth()
                        .clickable {
                            vm.cashierCloseDialog()
                            vm.cashierCode(p.code)
                        }
                        .padding(vertical = 10.dp, horizontal = 6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Text(p.emoji, fontSize = 26.sp)
                    Column(Modifier.weight(1f)) {
                        Text(p.name, style = MaterialTheme.typography.titleMedium)
                        Text("PLU/EAN ${p.code} · VAT ${p.vat.letter}", color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    Text(formatPrice(p.price) + if (p.isWeighed) "/kg" else "", style = MaterialTheme.typography.titleMedium)
                }
                HorizontalDivider()
            }
        }
        TextButton(onClick = vm::cashierCloseDialog) { Text("Zamknij") }
    }
}

@Composable
private fun CashbackDialog(vm: KasaViewModel) {
    PosDialog(onDismiss = vm::cashierCloseDialog, width = 560.dp) {
        Text("Wypłata gotówki (cashback)", style = MaterialTheme.typography.headlineSmall)
        Text("Klient płaci kartą o tyle więcej, a kasjer wydaje mu gotówkę z kasety. W kasecie: ${vm.shop.cash.total.let(::formatPrice)}.",
            style = MaterialTheme.typography.bodyLarge)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            CashierMath.CASHBACK_AMOUNTS.forEach { a ->
                Button(onClick = { vm.cashierSetCashback(a) }, modifier = Modifier.weight(1f).height(56.dp),
                    contentPadding = PaddingValues(2.dp)) { Text(formatPrice(a).removeSuffix(",00 zł") + " zł", fontSize = 17.sp) }
            }
        }
        OutlinedButton(onClick = { vm.cashierSetCashback(0) }, modifier = Modifier.fillMaxWidth()) { Text("Bez wypłaty") }
        vm.notice?.takeIf { it.isError }?.let { Text(it.text, color = SaleRed) }
    }
}

@Composable
private fun ReportDialog(vm: KasaViewModel) {
    val context = LocalContext.current
    val rows = remember { vm.cashierReport() }
    PosDialog(onDismiss = vm::cashierCloseDialog, width = 520.dp) {
        Text("Raport dobowy", style = MaterialTheme.typography.headlineSmall)
        // ReceiptView przewija się sam — bez drugiego przewijania dookoła
        Box(Modifier.heightIn(max = 480.dp)) { ReceiptView(rows) }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            OutlinedButton(onClick = {
                val file = vm.reportFile(Dates.dayKey(System.currentTimeMillis()))
                runCatching { ReceiptPdf.write(rows, file) }
                sharePdf(context, file, "Raport dobowy")
            }) { Text("Udostępnij PDF") }
            Button(onClick = vm::cashierCloseDialog) { Text("Zamknij") }
        }
    }
}

@Composable
private fun EReceiptDialog(vm: KasaViewModel) {
    val sale = vm.lastSale
    PosDialog(onDismiss = vm::cashierCloseDialog, width = 480.dp) {
        Text("E-paragon", style = MaterialTheme.typography.headlineSmall)
        if (sale == null) {
            Text("Na tej kasie nie ma jeszcze paragonów.")
        } else {
            Text("Paragon nr ${sale.number} · ${formatPrice(sale.toPay)} · ${Dates.dateTime(sale.timestamp)}")
            val url = vm.receiptUrl(sale)
            if (url != null) {
                Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) { QrImage(url, Modifier.size(220.dp)) }
                Text("Klient skanuje kod telefonem w tej samej sieci Wi-Fi i pobiera PDF.", textAlign = TextAlign.Center)
            } else {
                Text("Tablet nie jest w sieci Wi-Fi — użyj „Udostępnij PDF” w podsumowaniu paragonu.")
            }
        }
        Button(onClick = vm::cashierCloseDialog, modifier = Modifier.fillMaxWidth()) { Text("Zamknij") }
    }
}

/** Zwrot towaru: numer paragonu → co klient oddaje → gotówką albo na kartę. */
@Composable
private fun ReturnDialog(vm: KasaViewModel) {
    var number by remember { mutableStateOf(vm.returnPrefill?.toString() ?: "") }
    // Zeskanowany kod z paragonu od razu otwiera ten paragon
    var sale by remember { mutableStateOf<SaleRecord?>(vm.returnPrefill?.let { vm.shop.sales.find(it) }) }
    var message by remember { mutableStateOf<String?>(null) }
    val amounts = remember { mutableStateMapOf<Int, Double>() }
    var reason by remember { mutableStateOf("Zwrot klienta") }
    PosDialog(onDismiss = vm::cashierCloseDialog, width = 760.dp) {
        Text("Zwrot towaru", style = MaterialTheme.typography.headlineSmall)
        val s = sale
        if (s == null) {
            Text("Wpisz numer paragonu (jest na paragonie i w e-paragonie).", style = MaterialTheme.typography.bodyLarge)
            Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                Column(Modifier.width(300.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    CodeDisplay(number, placeholder = "nr paragonu")
                    NumericKeypad(onDigit = { if (number.length < 7) number += it }, onBackspace = { number = number.dropLast(1) },
                        onClear = { number = "" }, keyHeight = 50.dp)
                }
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Button(onClick = {
                        val found = number.toIntOrNull()?.let { vm.shop.sales.find(it) }
                        if (found == null) message = "Nie ma paragonu nr $number" else { sale = found; message = null }
                    }, enabled = number.isNotEmpty(), modifier = Modifier.fillMaxWidth().height(56.dp)) { Text("Znajdź paragon") }
                    vm.lastSale?.let { last ->
                        OutlinedButton(onClick = { sale = last }, modifier = Modifier.fillMaxWidth()) { Text("Ostatni paragon (nr ${last.number})") }
                    }
                    message?.let { Text(it, color = SaleRed) }
                }
            }
        } else {
            val returned = remember(s.number) { vm.shop.sales.returnedAmounts(s.number) }
            Text("Paragon nr ${s.number} · ${Dates.dateTime(s.timestamp)} · ${formatPrice(s.toPay)}", style = MaterialTheme.typography.titleMedium)
            LazyColumn(Modifier.heightIn(max = 300.dp)) {
                itemsIndexed(s.items) { i, item ->
                    val left = item.amount - (returned[i] ?: 0.0)
                    val chosen = amounts[i] ?: 0.0
                    Row(Modifier.fillMaxWidth().padding(vertical = 6.dp), verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        Text(item.emoji, fontSize = 22.sp)
                        Column(Modifier.weight(1f)) {
                            Text(item.name, style = MaterialTheme.typography.titleMedium)
                            Text("kupiono ${formatAmount(item.amount, item.isWeighed)}, można zwrócić ${formatAmount(left, item.isWeighed)}",
                                color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        if (left <= 1e-9) {
                            Text("zwrócone", color = MaterialTheme.colorScheme.onSurfaceVariant)
                        } else if (item.isWeighed) {
                            OutlinedButton(onClick = { amounts[i] = if (chosen > 0) 0.0 else left }) { Text(if (chosen > 0) "całość (zaznaczone)" else "zwróć całość") }
                        } else {
                            OutlinedButton(onClick = { amounts[i] = (chosen - 1).coerceAtLeast(0.0) }) { Text("−") }
                            Text(formatAmount(chosen, false).removeSuffix(" szt."), style = MaterialTheme.typography.titleLarge)
                            OutlinedButton(onClick = { amounts[i] = (chosen + 1).coerceAtMost(left) }) { Text("+") }
                        }
                    }
                }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                listOf("Zwrot klienta", "Wadliwy towar", "Pomyłka przy kasie").forEach { r ->
                    OutlinedButton(onClick = { reason = r }, border = BorderStroke(if (reason == r) 3.dp else 1.dp, Navy)) { Text(r) }
                }
            }
            message?.let { Text(it, color = if (it.startsWith("Zwrot nr")) KeyGreen else SaleRed, style = MaterialTheme.typography.titleMedium) }
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                listOf("Gotówka", "Karta").forEach { method ->
                    Button(onClick = {
                        vm.cashierReturn(s.number, amounts.toMap(), method, reason).fold(
                            onSuccess = { r ->
                                message = "Zwrot nr ${r.id}: oddaj klientowi ${formatPrice(r.total)} (${method.lowercase()})"
                                amounts.clear()
                                sale = vm.shop.sales.find(s.number)
                            },
                            onFailure = { message = it.message },
                        )
                    }, enabled = amounts.values.any { it > 0 }, colors = ButtonDefaults.buttonColors(containerColor = KeyGreen),
                        modifier = Modifier.weight(1f).height(56.dp)) { Text("Zwróć: $method") }
                }
                OutlinedButton(onClick = vm::cashierCloseDialog, modifier = Modifier.height(56.dp)) { Text("Zamknij") }
            }
        }
    }
}
