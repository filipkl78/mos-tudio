package pl.mostudio.kasa.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import pl.mostudio.kasa.data.Coupon
import pl.mostudio.kasa.data.DefaultCatalog
import pl.mostudio.kasa.data.Grosze
import pl.mostudio.kasa.data.Line
import pl.mostudio.kasa.data.Product
import pl.mostudio.kasa.data.formatClock
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.ShopTab
import pl.mostudio.kasa.ui.StaffAction
import pl.mostudio.kasa.ui.theme.Amber
import pl.mostudio.kasa.ui.theme.OkGreen
import pl.mostudio.kasa.ui.theme.SaleRed
import pl.mostudio.kasa.ui.theme.Teal
import pl.mostudio.kasa.ui.theme.TealDark

@Composable
fun ShoppingScreen(vm: KasaViewModel) {
    Row(Modifier.fillMaxSize()) {
        Column(
            Modifier
                .weight(1.45f)
                .fillMaxHeight()
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Header(vm)
            NoticeBar(vm)
            if (vm.needsAgeCheck) AgeBanner(onCall = { vm.requestStaff(StaffAction.VerifyAge) })
            TabBar(vm)
            Box(
                Modifier
                    .weight(1f)
                    .fillMaxWidth()
            ) {
                when (vm.tab) {
                    ShopTab.Scan -> ScanPanel(vm)
                    ShopTab.NoCode -> ProductGrid(vm.shop.products.all.filter { !it.hasBarcode }, onPick = vm::selectProduct)
                    ShopTab.Search -> SearchPanel(vm.shop.products.all, onPick = vm::selectProduct)
                    ShopTab.MyCard -> MyCardPanel(vm)
                    ShopTab.Deposit -> DepositPanel(vm)
                }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                OutlinedButton(onClick = { vm.requestStaff(StaffAction.Help) }, modifier = Modifier.height(48.dp)) {
                    Text("🙋  Wezwij obsługę")
                }
                Box(Modifier.weight(1f))
                TextButton(
                    onClick = {
                        if (vm.lines.isEmpty() && vm.containers.isEmpty()) vm.resetAll()
                        else vm.requestStaff(StaffAction.CancelTransaction)
                    },
                ) { Text("Anuluj zakupy", color = SaleRed) }
            }
        }

        ReceiptPanel(
            vm,
            Modifier
                .weight(1f)
                .fillMaxHeight(),
        )
    }
}

@Composable
private fun Header(vm: KasaViewModel) {
    val elapsed = rememberElapsedMs(vm.startedAt)
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Column(Modifier.weight(1f)) {
            Text(
                when (vm.tab) {
                    ShopTab.Deposit -> "Zwrot opakowań"
                    ShopTab.MyCard -> "Moja karta"
                    ShopTab.NoCode -> "Produkty bez kodu"
                    ShopTab.Search -> "Wyszukaj produkt"
                    ShopTab.Scan -> "Zeskanuj produkty"
                },
                style = MaterialTheme.typography.headlineMedium,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
            Text(DefaultCatalog.STORE_NAME + " · kasa samoobsługowa", color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1)
        }
        if (vm.settings.demoMode) Chip("🧪 DEMO", color = Amber.copy(alpha = 0.35f))
        Chip("⏱ ${formatClock(elapsed)}")
        if (vm.loyaltyActive) {
            Chip("💚 •••${vm.loyaltyPhone.takeLast(3)}", color = MaterialTheme.colorScheme.primaryContainer)
        } else {
            OutlinedButton(onClick = { vm.selectTab(ShopTab.MyCard) }, modifier = Modifier.height(44.dp)) { Text("💚 Mam kartę") }
        }
    }
}

@Composable
private fun NoticeBar(vm: KasaViewModel) {
    val notice = vm.notice ?: return
    LaunchedEffect(notice) {
        delay(4000)
        vm.clearNotice(notice)
    }
    Surface(
        shape = RoundedCornerShape(14.dp),
        color = if (notice.isError) Color(0xFFFFEBEE) else Color(0xFFE8F5E9),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Text(
            (if (notice.isError) "⚠️  " else "✅  ") + notice.text,
            color = if (notice.isError) SaleRed else OkGreen,
            style = MaterialTheme.typography.titleMedium,
            maxLines = 2,
            modifier = Modifier.padding(horizontal = 16.dp, vertical = 10.dp),
        )
    }
}

@Composable
private fun AgeBanner(onCall: () -> Unit) {
    Surface(shape = RoundedCornerShape(14.dp), color = Amber.copy(alpha = 0.25f), modifier = Modifier.fillMaxWidth()) {
        Row(Modifier.padding(horizontal = 16.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
            Text("🔞", fontSize = 26.sp)
            Text(
                "Zakup alkoholu — obsługa musi potwierdzić Twój wiek",
                style = MaterialTheme.typography.titleMedium,
                modifier = Modifier
                    .weight(1f)
                    .padding(horizontal = 12.dp),
            )
            Button(onClick = onCall) { Text("Wezwij obsługę") }
        }
    }
}

@Composable
private fun TabBar(vm: KasaViewModel) {
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        ShopTab.entries.forEach { t ->
            val selected = t == vm.tab
            Button(
                onClick = { vm.selectTab(t) },
                colors = if (selected) ButtonDefaults.buttonColors()
                else ButtonDefaults.buttonColors(
                    containerColor = MaterialTheme.colorScheme.surface,
                    contentColor = MaterialTheme.colorScheme.onSurface,
                ),
                border = if (selected) null else BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant),
                shape = RoundedCornerShape(14.dp),
                contentPadding = PaddingValues(horizontal = 6.dp),
                modifier = Modifier
                    .weight(1f)
                    .height(52.dp),
            ) {
                Text(t.label, fontSize = 15.sp, maxLines = 2, textAlign = TextAlign.Center, lineHeight = 17.sp)
            }
        }
    }
}

// ------------------------------------------------------------------ Skanuj / wpisz kod

/** Kamera włączona od razu + klawiatura do ręcznego wpisania kodu (produkt, kupon lub bon). */
@Composable
private fun ScanPanel(vm: KasaViewModel) {
    var typed by rememberSaveable { mutableStateOf("") }
    Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        CameraBox(
            onCode = vm::onCameraCode,
            hint = "Pokaż kod kreskowy kamerze",
            useFrontCamera = vm.useFrontCamera,
            onToggleCamera = { vm.useFrontCamera = !vm.useFrontCamera },
            modifier = Modifier
                .weight(1f)
                .fillMaxHeight(),
        )
        BoxWithConstraints(
            Modifier
                .width(280.dp)
                .fillMaxHeight()
        ) {
            val keyHeight = keyHeightFor(maxHeight, 214.dp)
            Column(
                Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text("Albo wpisz kod", style = MaterialTheme.typography.titleLarge)
                CodeDisplay(typed, placeholder = "produkt, kupon lub bon", fontSize = 21, height = 58.dp)
                NumericKeypad(
                    onDigit = { if (typed.length < 14) typed += it },
                    onBackspace = { typed = typed.dropLast(1) },
                    onClear = { typed = "" },
                    keyHeight = keyHeight,
                )
                Button(
                    onClick = { if (vm.enterCode(typed)) typed = "" },
                    enabled = typed.isNotEmpty(),
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(58.dp),
                ) { Text("Dodaj", fontSize = 20.sp) }
            }
        }
    }
}

// ------------------------------------------------------------------ Bez kodu / Szukaj

@Composable
private fun ProductGrid(products: List<Product>, onPick: (Product) -> Unit) {
    LazyVerticalGrid(
        columns = GridCells.Adaptive(minSize = 140.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
        modifier = Modifier.fillMaxSize(),
    ) {
        items(products, key = { it.code }) { p ->
            Surface(
                shape = RoundedCornerShape(18.dp),
                color = MaterialTheme.colorScheme.surface,
                shadowElevation = 2.dp,
                modifier = Modifier.clickable { onPick(p) },
            ) {
                Column(
                    Modifier
                        .fillMaxWidth()
                        .padding(vertical = 14.dp, horizontal = 8.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    Text(p.emoji, fontSize = 44.sp)
                    Text(p.name, style = MaterialTheme.typography.titleMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(
                        formatPrice(p.price) + unitLabel(p.isWeighed),
                        color = MaterialTheme.colorScheme.primary,
                        fontWeight = FontWeight.Bold,
                    )
                }
            }
        }
    }
}

@Composable
private fun SearchPanel(all: List<Product>, onPick: (Product) -> Unit) {
    var query by rememberSaveable { mutableStateOf("") }
    val results = remember(query, all) {
        val q = query.trim()
        val list = all.filter { !it.isBag }
        if (q.isEmpty()) list.sortedBy { it.name }
        else list.filter { it.name.contains(q, ignoreCase = true) || it.code.startsWith(q) }
    }
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        OutlinedTextField(
            value = query,
            onValueChange = { query = it },
            singleLine = true,
            placeholder = { Text("Nazwa produktu, np. mleko") },
            leadingIcon = { Icon(Icons.Filled.Search, contentDescription = null) },
            shape = RoundedCornerShape(14.dp),
            modifier = Modifier.fillMaxWidth(),
        )
        LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            items(results, key = { it.code }) { p ->
                Surface(
                    shape = RoundedCornerShape(14.dp),
                    color = MaterialTheme.colorScheme.surface,
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable { onPick(p) },
                ) {
                    Row(Modifier.padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text(p.emoji, fontSize = 28.sp)
                        Column(
                            Modifier
                                .weight(1f)
                                .padding(horizontal = 12.dp)
                        ) {
                            Text(p.name, style = MaterialTheme.typography.titleMedium)
                            Text("Kod: ${p.code}", color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        Text(
                            formatPrice(p.price) + unitLabel(p.isWeighed),
                            style = MaterialTheme.typography.titleMedium,
                            color = MaterialTheme.colorScheme.primary,
                        )
                    }
                }
            }
        }
    }
}

// ------------------------------------------------------------------ Moja karta

@Composable
private fun MyCardPanel(vm: KasaViewModel) {
    if (!vm.loyaltyActive) {
        var phone by rememberSaveable { mutableStateOf("") }
        Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(20.dp)) {
            Column(
                Modifier
                    .weight(1f)
                    .fillMaxHeight()
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                LoyaltyCard(phone = null)
                Text("Dodaj kartę stałego klienta", style = MaterialTheme.typography.titleLarge)
                Benefit("💰", "Niższe ceny z kartą, np. kawa, jaja, mleko, jabłka")
                Benefit("🎟️", "Kupony rabatowe — aktywujesz je jednym dotknięciem")
                Benefit("📱", "Wystarczy numer telefonu")
            }
            BoxWithConstraints(
                Modifier
                    .width(280.dp)
                    .fillMaxHeight()
            ) {
                val keyHeight = keyHeightFor(maxHeight, 214.dp)
                Column(
                    Modifier
                        .fillMaxSize()
                        .verticalScroll(rememberScrollState()),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Text("Numer telefonu", style = MaterialTheme.typography.titleLarge)
                    CodeDisplay(phone.chunked(3).joinToString(" "), placeholder = "9 cyfr", height = 58.dp)
                    NumericKeypad(
                        onDigit = { if (phone.length < 9) phone += it },
                        onBackspace = { phone = phone.dropLast(1) },
                        onClear = { phone = "" },
                        keyHeight = keyHeight,
                    )
                    Button(
                        onClick = {
                            vm.activateLoyalty(phone)
                            phone = ""
                        },
                        enabled = phone.length == 9,
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(58.dp),
                    ) { Text("Dodaj kartę", fontSize = 20.sp) }
                }
            }
        }
    } else {
        Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(20.dp)) {
            Column(
                Modifier
                    .weight(1f)
                    .fillMaxHeight()
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                LoyaltyCard(phone = vm.loyaltyPhone)
                Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.primaryContainer, modifier = Modifier.fillMaxWidth()) {
                    Column(Modifier.padding(16.dp)) {
                        Text("W tych zakupach oszczędzasz", style = MaterialTheme.typography.titleMedium)
                        Text(formatPrice(vm.totals.discount), style = MaterialTheme.typography.headlineMedium, color = OkGreen)
                    }
                }
                Text(
                    "Kupony możesz też zeskanować kamerą albo wpisać ich kod w zakładce „Skanuj”.",
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            Column(
                Modifier
                    .weight(1.15f)
                    .fillMaxHeight(),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text("Twoje kupony", style = MaterialTheme.typography.titleLarge)
                LazyColumn(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    items(DefaultCatalog.coupons, key = { it.code }) { c ->
                        val index = vm.coupons.indexOfFirst { it.code == c.code }
                        CouponRow(
                            coupon = c,
                            active = index >= 0,
                            value = if (index >= 0) vm.totals.coupons.getOrNull(index)?.value else null,
                            onActivate = { vm.applyCoupon(c) },
                            onRemove = { vm.removeCoupon(c) },
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun LoyaltyCard(phone: String?) {
    Box(
        Modifier
            .widthIn(max = 400.dp)
            .fillMaxWidth()
            .aspectRatio(1.75f)
            .clip(RoundedCornerShape(20.dp))
            .background(Brush.linearGradient(listOf(Teal, TealDark)))
            .padding(20.dp)
    ) {
        Text("💚 KARTA STAŁEGO KLIENTA", color = Color.White, fontWeight = FontWeight.Bold, modifier = Modifier.align(Alignment.TopStart))
        Text(
            if (phone == null) "•••  •••  •••" else "•••  •••  ${phone.takeLast(3)}",
            color = Color.White,
            fontFamily = FontFamily.Monospace,
            fontSize = 26.sp,
            modifier = Modifier.align(Alignment.CenterStart),
        )
        Text(
            if (phone == null) "Nieaktywna" else "✓ Aktywna",
            color = Color.White.copy(alpha = 0.9f),
            style = MaterialTheme.typography.titleMedium,
            modifier = Modifier.align(Alignment.BottomStart),
        )
        Text(DefaultCatalog.STORE_NAME, color = Color.White.copy(alpha = 0.8f), modifier = Modifier.align(Alignment.BottomEnd))
    }
}

@Composable
private fun Benefit(icon: String, text: String) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text(icon, fontSize = 24.sp)
        Text(text, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.padding(start = 12.dp))
    }
}

@Composable
private fun CouponRow(coupon: Coupon, active: Boolean, value: Grosze?, onActivate: () -> Unit, onRemove: () -> Unit) {
    Surface(
        shape = RoundedCornerShape(16.dp),
        color = if (active) MaterialTheme.colorScheme.primaryContainer else MaterialTheme.colorScheme.surface,
        border = BorderStroke(1.dp, if (active) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outlineVariant),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Row(Modifier.padding(14.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(coupon.emoji, fontSize = 30.sp)
            Column(
                Modifier
                    .weight(1f)
                    .padding(horizontal = 12.dp)
            ) {
                Text(coupon.name, style = MaterialTheme.typography.titleMedium)
                Text(coupon.conditions, color = MaterialTheme.colorScheme.onSurfaceVariant)
                if (active && value == 0) Text("Warunek kuponu jeszcze niespełniony", color = SaleRed)
                if (active && value != null && value > 0) Text("Naliczono ${formatPrice(-value)}", color = OkGreen, fontWeight = FontWeight.Bold)
            }
            if (active) {
                TextButton(onClick = onRemove) { Text("Usuń") }
            } else {
                Button(onClick = onActivate) { Text("Aktywuj") }
            }
        }
    }
}

// ------------------------------------------------------------------ Kaucja

@Composable
private fun DepositPanel(vm: KasaViewModel) {
    var typing by rememberSaveable { mutableStateOf(false) }
    var typed by rememberSaveable { mutableStateOf("") }
    Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        CameraBox(
            onCode = vm::onCameraCode,
            hint = "Pokaż kod butelki lub puszki",
            useFrontCamera = vm.useFrontCamera,
            onToggleCamera = { vm.useFrontCamera = !vm.useFrontCamera },
            modifier = Modifier
                .weight(1f)
                .fillMaxHeight(),
        )
        BoxWithConstraints(
            Modifier
                .width(280.dp)
                .fillMaxHeight()
        ) {
            val keyHeight = keyHeightFor(maxHeight, 330.dp)
            Column(
                Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Surface(shape = RoundedCornerShape(18.dp), color = MaterialTheme.colorScheme.primaryContainer, modifier = Modifier.fillMaxWidth()) {
                    Column(Modifier.padding(14.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("♻️ Oddane opakowania", style = MaterialTheme.typography.titleMedium)
                        Text("${vm.containers.size}", fontSize = 46.sp, fontWeight = FontWeight.Bold)
                        Text("× ${formatPrice(vm.settings.depositRate)}", color = MaterialTheme.colorScheme.onSurfaceVariant)
                        Text("Do zwrotu: ${formatPrice(vm.containersValue)}", style = MaterialTheme.typography.titleLarge)
                    }
                }
                Button(
                    onClick = vm::finishDepositReturn,
                    enabled = vm.containers.isNotEmpty(),
                    colors = ButtonDefaults.buttonColors(containerColor = OkGreen),
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(60.dp),
                ) { Text("🎫 Wydaj bon", fontSize = 20.sp) }
                if (typing) {
                    CodeDisplay(typed, placeholder = "kod z opakowania", fontSize = 21, height = 56.dp)
                    NumericKeypad(
                        onDigit = { if (typed.length < 14) typed += it },
                        onBackspace = { typed = typed.dropLast(1) },
                        onClear = { typed = "" },
                        keyHeight = keyHeight,
                    )
                    OutlinedButton(
                        onClick = {
                            vm.addContainer(typed)
                            typed = ""
                        },
                        enabled = typed.isNotEmpty(),
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(52.dp),
                    ) { Text("Dodaj opakowanie") }
                } else {
                    TextButton(onClick = { typing = true }, modifier = Modifier.fillMaxWidth()) { Text("⌨️  Wpisz kod ręcznie") }
                }
                if (vm.containers.isNotEmpty()) {
                    TextButton(onClick = vm::clearContainers, modifier = Modifier.fillMaxWidth()) {
                        Text("Wyczyść licznik", color = SaleRed)
                    }
                }
                Text(
                    "Każdy zeskanowany kod to jedno opakowanie. Bon odliczysz od zakupów albo zachowasz na później.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
    }
}

// ------------------------------------------------------------------ Paragon (prawa strona)

@Composable
private fun ReceiptPanel(vm: KasaViewModel, modifier: Modifier) {
    val listState = rememberLazyListState()
    LaunchedEffect(vm.lastLineId, vm.lines.size) {
        val index = vm.lines.indexOfFirst { it.id == vm.lastLineId }
        if (index >= 0) listState.animateScrollToItem(index)
    }
    val totals = vm.totals

    Surface(modifier = modifier, color = MaterialTheme.colorScheme.surface, shadowElevation = 8.dp) {
        Column(Modifier.padding(18.dp)) {
            Text("Twoje zakupy", style = MaterialTheme.typography.headlineSmall)
            Text("Produktów: ${vm.count}", color = MaterialTheme.colorScheme.onSurfaceVariant)

            if (vm.lines.isEmpty() && vm.vouchers.isEmpty() && vm.coupons.isEmpty()) {
                Box(
                    Modifier
                        .weight(1f)
                        .fillMaxWidth(),
                    contentAlignment = Alignment.Center,
                ) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("🧺", fontSize = 60.sp)
                        Text("Zeskanuj pierwszy produkt", style = MaterialTheme.typography.titleMedium)
                    }
                }
            } else {
                LazyColumn(
                    state = listState,
                    contentPadding = PaddingValues(vertical = 8.dp),
                    verticalArrangement = Arrangement.spacedBy(4.dp),
                    modifier = Modifier.weight(1f),
                ) {
                    items(vm.lines, key = { it.id }) { line ->
                        ReceiptLine(
                            line = line,
                            loyalty = vm.loyaltyActive,
                            highlighted = line.id == vm.lastLineId,
                            onPlus = { vm.increase(line) },
                            onRemove = { vm.requestStaff(StaffAction.RemoveLine(line.id)) },
                        )
                    }
                    itemsIndexed(vm.coupons, key = { _, c -> "c" + c.code }) { i, c ->
                        val value = totals.coupons.getOrNull(i)?.value ?: 0
                        AdjustmentRow(
                            icon = "🎟️",
                            title = "Kupon: ${c.name}",
                            subtitle = if (value == 0) "Warunek: ${c.conditions}" else null,
                            amount = -value,
                            onRemove = { vm.removeCoupon(c) },
                        )
                    }
                    itemsIndexed(vm.vouchers, key = { _, v -> "v" + v.code }) { i, v ->
                        val used = totals.vouchers.getOrNull(i)?.value ?: 0
                        AdjustmentRow(
                            icon = "🎫",
                            title = "Bon kaucyjny nr ${v.number}",
                            subtitle = if (used < v.amount) "Wartość ${formatPrice(v.amount)} — resztę dostaniesz na nowym bonie" else null,
                            amount = -used,
                            onRemove = { vm.removeVoucher(v) },
                        )
                    }
                }
            }

            if (vm.containers.isNotEmpty()) {
                Text(
                    "♻️ Zeskanowane opakowania: ${vm.containers.size} (${formatPrice(vm.containersValue)}) — odliczymy przy płatności",
                    color = OkGreen,
                    style = MaterialTheme.typography.bodyMedium,
                    modifier = Modifier.padding(vertical = 4.dp),
                )
            }

            HorizontalDivider()
            Column(Modifier.padding(vertical = 10.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                if (totals.discount > 0) {
                    TotalRow("Suma bez rabatów", formatPrice(totals.regular))
                    TotalRow("Rabaty i kupony", formatPrice(-totals.discount), color = SaleRed)
                }
                if (totals.deposits > 0) TotalRow("Kaucja za opakowania", formatPrice(totals.deposits))
                if (totals.voucherTotal > 0) TotalRow("Bony kaucyjne", formatPrice(-totals.voucherTotal), color = OkGreen)
                Row(verticalAlignment = Alignment.Bottom) {
                    Text("Do zapłaty", style = MaterialTheme.typography.headlineSmall, modifier = Modifier.weight(1f))
                    Text(formatPrice(totals.toPay), style = MaterialTheme.typography.headlineLarge)
                }
            }
            Button(
                onClick = vm::proceedToPayment,
                enabled = vm.lines.isNotEmpty(),
                shape = RoundedCornerShape(16.dp),
                colors = ButtonDefaults.buttonColors(containerColor = OkGreen),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(68.dp),
            ) { Text("Zapłać", fontSize = 26.sp, fontWeight = FontWeight.Bold) }
        }
    }
}

@Composable
private fun ReceiptLine(line: Line, loyalty: Boolean, highlighted: Boolean, onPlus: () -> Unit, onRemove: () -> Unit) {
    Surface(
        shape = RoundedCornerShape(12.dp),
        color = if (highlighted) MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.5f) else Color.Transparent,
    ) {
        Row(Modifier.padding(horizontal = 6.dp, vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(line.product.emoji, fontSize = 26.sp)
            Column(
                Modifier
                    .weight(1f)
                    .padding(horizontal = 10.dp)
            ) {
                Text(line.product.name, style = MaterialTheme.typography.titleMedium, maxLines = 2, overflow = TextOverflow.Ellipsis)
                Text(line.detail(), color = MaterialTheme.colorScheme.onSurfaceVariant)
                line.discounts(loyalty).forEach { (label, amount) ->
                    Text("$label  ${formatPrice(-amount)}", color = SaleRed, style = MaterialTheme.typography.bodyMedium)
                }
                if (line.depositTotal > 0) {
                    Text("+ kaucja ${formatPrice(line.depositTotal)}", style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                if (line.product.ageRestricted) Text("🔞 18+", style = MaterialTheme.typography.bodyMedium)
            }
            Column(horizontalAlignment = Alignment.End) {
                Text(formatPrice(line.total(loyalty)), style = MaterialTheme.typography.titleMedium)
                Row {
                    if (!line.isWeighed) {
                        IconButton(onClick = onPlus) { Text("+", fontSize = 24.sp, fontWeight = FontWeight.Bold) }
                    }
                    IconButton(onClick = onRemove) {
                        Icon(Icons.Filled.Delete, contentDescription = "Usuń", tint = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
            }
        }
    }
}

@Composable
private fun AdjustmentRow(icon: String, title: String, subtitle: String?, amount: Grosze, onRemove: () -> Unit) {
    Surface(shape = RoundedCornerShape(12.dp), color = Color(0xFFE8F5E9)) {
        Row(Modifier.padding(horizontal = 6.dp, vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(icon, fontSize = 24.sp)
            Column(
                Modifier
                    .weight(1f)
                    .padding(horizontal = 10.dp)
            ) {
                Text(title, style = MaterialTheme.typography.titleMedium)
                if (subtitle != null) Text(subtitle, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            Text(formatPrice(amount), style = MaterialTheme.typography.titleMedium, color = OkGreen)
            IconButton(onClick = onRemove) {
                Icon(Icons.Filled.Delete, contentDescription = "Usuń", tint = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
    }
}

@Composable
private fun TotalRow(label: String, value: String, color: Color = Color.Unspecified) {
    Row {
        Text(label, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.weight(1f))
        Text(value, style = MaterialTheme.typography.bodyLarge, color = color)
    }
}
