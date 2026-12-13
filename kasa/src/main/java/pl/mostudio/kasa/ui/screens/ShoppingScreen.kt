package pl.mostudio.kasa.ui.screens

import android.Manifest
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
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
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.FilledTonalIconButton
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import kotlinx.coroutines.delay
import pl.mostudio.kasa.data.Catalog
import pl.mostudio.kasa.data.Line
import pl.mostudio.kasa.data.Product
import pl.mostudio.kasa.data.SaleUnit
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.StaffAction
import pl.mostudio.kasa.ui.theme.Amber
import pl.mostudio.kasa.ui.theme.OkGreen
import pl.mostudio.kasa.ui.theme.SaleRed

private enum class Tab(val label: String) { Scan("Skanuj / wpisz kod"), NoCode("Bez kodu"), Search("Szukaj") }

@Composable
fun ShoppingScreen(vm: KasaViewModel) {
    var tab by rememberSaveable { mutableStateOf(Tab.Scan) }

    Row(Modifier.fillMaxSize()) {
        Column(
            Modifier
                .weight(1.4f)
                .fillMaxHeight()
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Header(vm)
            NoticeBar(vm)
            if (vm.needsAgeCheck) AgeBanner(onCall = { vm.requestStaff(StaffAction.VerifyAge) })

            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Tab.entries.forEach { t ->
                    val selected = t == tab
                    Button(
                        onClick = { tab = t },
                        colors = if (selected) ButtonDefaults.buttonColors()
                        else ButtonDefaults.buttonColors(
                            containerColor = MaterialTheme.colorScheme.surface,
                            contentColor = MaterialTheme.colorScheme.onSurface,
                        ),
                        border = if (selected) null else BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant),
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier
                            .weight(1f)
                            .height(58.dp),
                    ) { Text(t.label) }
                }
            }

            Box(Modifier.weight(1f).fillMaxWidth()) {
                when (tab) {
                    Tab.Scan -> ScanPanel(vm)
                    Tab.NoCode -> ProductGrid(Catalog.noBarcode, onPick = vm::selectProduct)
                    Tab.Search -> SearchPanel(onPick = vm::selectProduct)
                }
            }

            Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                OutlinedButton(onClick = { vm.requestStaff(StaffAction.Help) }, modifier = Modifier.height(52.dp)) {
                    Text("🙋  Wezwij obsługę")
                }
                Spacer(Modifier.weight(1f))
                TextButton(
                    onClick = {
                        if (vm.lines.isEmpty()) vm.resetAll() else vm.requestStaff(StaffAction.CancelTransaction)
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
    Row(verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
            Text("Zeskanuj produkty", style = MaterialTheme.typography.headlineMedium)
            Text(Catalog.STORE_NAME + " · kasa samoobsługowa", color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        if (vm.loyaltyActive) {
            Surface(shape = RoundedCornerShape(50), color = MaterialTheme.colorScheme.primaryContainer) {
                Text(
                    "💚 Karta klienta •••${vm.loyaltyPhone.takeLast(3)}",
                    style = MaterialTheme.typography.titleMedium,
                    modifier = Modifier.padding(horizontal = 16.dp, vertical = 10.dp),
                )
            }
        } else {
            OutlinedButton(onClick = vm::openLoyalty, modifier = Modifier.height(52.dp)) {
                Text("💚  Mam kartę klienta")
            }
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
            modifier = Modifier.padding(horizontal = 18.dp, vertical = 12.dp),
        )
    }
}

@Composable
private fun AgeBanner(onCall: () -> Unit) {
    Surface(shape = RoundedCornerShape(14.dp), color = Amber.copy(alpha = 0.25f), modifier = Modifier.fillMaxWidth()) {
        Row(Modifier.padding(horizontal = 18.dp, vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
            Text("🔞", fontSize = 28.sp)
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

/** Kamera włączona od razu + klawiatura do ręcznego wpisania kodu. */
@Composable
private fun ScanPanel(vm: KasaViewModel) {
    val context = LocalContext.current
    var hasPermission by remember {
        mutableStateOf(
            ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED
        )
    }
    var permissionDenied by remember { mutableStateOf(false) }
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        hasPermission = granted
        permissionDenied = !granted
    }
    LaunchedEffect(Unit) {
        if (!hasPermission) launcher.launch(Manifest.permission.CAMERA)
    }
    var useFront by rememberSaveable { mutableStateOf(false) }
    var noCamera by remember { mutableStateOf(false) }
    var typed by rememberSaveable { mutableStateOf("") }

    Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(16.dp)) {
        // --- Kamera ---
        Box(
            Modifier
                .weight(1f)
                .fillMaxHeight()
                .clip(RoundedCornerShape(20.dp))
                .background(Color(0xFF101816)),
            contentAlignment = Alignment.Center,
        ) {
            when {
                hasPermission && !noCamera -> {
                    CameraScanner(
                        useFrontCamera = useFront,
                        onCode = vm::onCameraCode,
                        onNoCamera = { noCamera = true },
                        modifier = Modifier.fillMaxSize(),
                    )
                    // Ramka celownika
                    Box(
                        Modifier
                            .fillMaxWidth(0.75f)
                            .height(140.dp)
                            .border(3.dp, Color.White.copy(alpha = 0.85f), RoundedCornerShape(16.dp))
                    )
                    Text(
                        "Pokaż kod kreskowy kamerze",
                        color = Color.White,
                        style = MaterialTheme.typography.titleMedium,
                        modifier = Modifier
                            .align(Alignment.TopCenter)
                            .padding(top = 14.dp)
                            .background(Color.Black.copy(alpha = 0.45f), RoundedCornerShape(50))
                            .padding(horizontal = 16.dp, vertical = 6.dp),
                    )
                    FilledTonalIconButton(
                        onClick = { useFront = !useFront },
                        modifier = Modifier
                            .align(Alignment.BottomEnd)
                            .padding(12.dp)
                            .size(56.dp),
                    ) { Text("🔄", fontSize = 24.sp) }
                }
                noCamera -> CameraMessage("📷", "Nie znaleziono kamery.\nWpisz kod ręcznie obok.")
                else -> Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    CameraMessage(
                        "📷",
                        if (permissionDenied) "Brak dostępu do kamery.\nMożesz wpisać kod ręcznie obok."
                        else "Uruchamianie kamery…",
                    )
                    if (permissionDenied) {
                        Button(onClick = { launcher.launch(Manifest.permission.CAMERA) }, modifier = Modifier.padding(top = 12.dp)) {
                            Text("Zezwól na kamerę")
                        }
                    }
                }
            }
        }

        // --- Ręczne wpisywanie kodu ---
        Column(
            Modifier
                .width(300.dp)
                .fillMaxHeight(),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Text("Albo wpisz kod", style = MaterialTheme.typography.titleLarge)
            CodeDisplay(typed, placeholder = "kod z opakowania", fontSize = 24)
            NumericKeypad(
                onDigit = { if (typed.length < 14) typed += it },
                onBackspace = { typed = typed.dropLast(1) },
                onClear = { typed = "" },
                keyHeight = 60.dp,
            )
            Button(
                onClick = { if (vm.enterCode(typed)) typed = "" },
                enabled = typed.isNotEmpty(),
                shape = RoundedCornerShape(14.dp),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(64.dp),
            ) { Text("Dodaj produkt", fontSize = 20.sp) }
        }
    }
}

@Composable
private fun CameraMessage(icon: String, text: String) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Text(icon, fontSize = 56.sp)
        Text(text, color = Color.White, textAlign = TextAlign.Center, style = MaterialTheme.typography.titleMedium)
    }
}

@Composable
private fun ProductGrid(products: List<Product>, onPick: (Product) -> Unit) {
    LazyVerticalGrid(
        columns = GridCells.Adaptive(minSize = 150.dp),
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
                        .padding(vertical = 16.dp, horizontal = 8.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    Text(p.emoji, fontSize = 48.sp)
                    Text(p.name, style = MaterialTheme.typography.titleMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(
                        formatPrice(p.price) + unitLabel(p.unit == SaleUnit.Kilogram),
                        color = MaterialTheme.colorScheme.primary,
                        fontWeight = FontWeight.Bold,
                    )
                }
            }
        }
    }
}

@Composable
private fun SearchPanel(onPick: (Product) -> Unit) {
    var query by rememberSaveable { mutableStateOf("") }
    val results = remember(query) {
        val q = query.trim()
        if (q.isEmpty()) Catalog.all else Catalog.all.filter { it.name.contains(q, ignoreCase = true) || it.code.startsWith(q) }
    }
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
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
                    Row(Modifier.padding(14.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text(p.emoji, fontSize = 30.sp)
                        Column(
                            Modifier
                                .weight(1f)
                                .padding(horizontal = 14.dp)
                        ) {
                            Text(p.name, style = MaterialTheme.typography.titleMedium)
                            Text("Kod: ${p.code}", color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        Text(
                            formatPrice(p.price) + unitLabel(p.unit == SaleUnit.Kilogram),
                            style = MaterialTheme.typography.titleMedium,
                            color = MaterialTheme.colorScheme.primary,
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun ReceiptPanel(vm: KasaViewModel, modifier: Modifier) {
    val listState = rememberLazyListState()
    LaunchedEffect(vm.lastLineId, vm.lines.size) {
        val index = vm.lines.indexOfFirst { it.id == vm.lastLineId }
        if (index >= 0) listState.animateScrollToItem(index)
    }
    val totals = vm.totals

    Surface(modifier = modifier, color = MaterialTheme.colorScheme.surface, shadowElevation = 8.dp) {
        Column(Modifier.padding(20.dp)) {
            Text("Twoje zakupy", style = MaterialTheme.typography.headlineSmall)
            Text("Produktów: ${vm.count}", color = MaterialTheme.colorScheme.onSurfaceVariant)

            if (vm.lines.isEmpty()) {
                Box(
                    Modifier
                        .weight(1f)
                        .fillMaxWidth(),
                    contentAlignment = Alignment.Center,
                ) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("🧺", fontSize = 64.sp)
                        Text("Zeskanuj pierwszy produkt", style = MaterialTheme.typography.titleMedium)
                    }
                }
            } else {
                LazyColumn(
                    state = listState,
                    contentPadding = PaddingValues(vertical = 10.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp),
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
                }
            }

            HorizontalDivider()
            Column(Modifier.padding(vertical = 12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                if (totals.discount > 0) {
                    TotalRow("Suma bez rabatów", formatPrice(totals.regular))
                    TotalRow("Oszczędzasz", formatPrice(-totals.discount), color = SaleRed)
                }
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
                    .height(76.dp),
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
        Row(Modifier.padding(horizontal = 8.dp, vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(line.product.emoji, fontSize = 28.sp)
            Column(
                Modifier
                    .weight(1f)
                    .padding(horizontal = 10.dp)
            ) {
                Text(line.product.name, style = MaterialTheme.typography.titleMedium, maxLines = 2,
                    overflow = TextOverflow.Ellipsis)
                Text(line.detail(), color = MaterialTheme.colorScheme.onSurfaceVariant)
                line.discounts(loyalty).forEach { (label, amount) ->
                    Text("$label  ${formatPrice(-amount)}", color = SaleRed, style = MaterialTheme.typography.bodyMedium)
                }
                if (line.product.ageRestricted) {
                    Text("🔞 18+", style = MaterialTheme.typography.bodyMedium)
                }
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
private fun TotalRow(label: String, value: String, color: Color = Color.Unspecified) {
    Row {
        Text(label, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.weight(1f))
        Text(value, style = MaterialTheme.typography.bodyLarge, color = color)
    }
}
