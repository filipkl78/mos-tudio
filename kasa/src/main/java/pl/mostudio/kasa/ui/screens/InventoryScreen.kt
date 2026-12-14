package pl.mostudio.kasa.ui.screens

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import pl.mostudio.kasa.data.Product
import pl.mostudio.kasa.data.formatAmount
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.theme.OkGreen
import pl.mostudio.kasa.ui.theme.SaleRed
import kotlin.math.abs
import kotlin.math.roundToInt

/** Inwentaryzacja (dla obsługi): liczenie towaru skanerem, zapis stanów magazynu. */
@Composable
fun InventoryScreen(vm: KasaViewModel) {
    var query by remember { mutableStateOf("") }
    var editing by remember { mutableStateOf<Product?>(null) }
    val counted = vm.inventoryCounts.mapNotNull { (code, value) -> vm.shop.products.find(code)?.let { it to value } }
        .sortedBy { it.first.name }
    val diffs = counted.count { (p, v) -> abs(p.stock - v) > 1e-9 }

    Column(
        Modifier
            .fillMaxSize()
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Column(Modifier.weight(1f)) {
                Text("📋 Inwentaryzacja", style = MaterialTheme.typography.headlineMedium)
                Text("Liczy: ${vm.inventoryBy?.name ?: "—"} · zeskanuj każdą sztukę albo wpisz ilość · produkty, których nie policzysz, zostają bez zmian",
                    color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 2)
            }
            TextButton(onClick = vm::cancelInventory) { Text("Przerwij", color = SaleRed) }
            Button(
                onClick = vm::finishInventory,
                enabled = counted.isNotEmpty(),
                colors = ButtonDefaults.buttonColors(containerColor = OkGreen),
                modifier = Modifier.height(56.dp),
            ) { Text("✔ Zapisz stany (${counted.size})") }
        }
        vm.notice?.let { n ->
            LaunchedEffect(n) {
                delay(3000)
                vm.clearNotice(n)
            }
            Text((if (n.isError) "⚠️ " else "✅ ") + n.text, color = if (n.isError) SaleRed else OkGreen, style = MaterialTheme.typography.titleMedium)
        }
        Row(Modifier.weight(1f), horizontalArrangement = Arrangement.spacedBy(16.dp)) {
            Column(
                Modifier
                    .weight(1f)
                    .fillMaxHeight(),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                CameraBox(
                    onCode = vm::onCameraCode,
                    hint = "Skanuj kolejne sztuki",
                    useFrontCamera = vm.useFrontCamera,
                    onToggleCamera = { vm.useFrontCamera = !vm.useFrontCamera },
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxWidth(),
                )
                OutlinedTextField(
                    value = query,
                    onValueChange = { query = it },
                    singleLine = true,
                    placeholder = { Text("Produkt bez kodu? Wpisz nazwę, np. banany") },
                    modifier = Modifier.fillMaxWidth(),
                )
                if (query.isNotBlank()) {
                    val matches = vm.shop.products.all.filter { it.name.contains(query.trim(), ignoreCase = true) }.take(4)
                    matches.forEach { p ->
                        Surface(
                            shape = RoundedCornerShape(12.dp),
                            color = MaterialTheme.colorScheme.surface,
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable {
                                    vm.inventoryPick(p)
                                    query = ""
                                },
                        ) {
                            Row(Modifier.padding(10.dp), verticalAlignment = Alignment.CenterVertically) {
                                ProductVisual(p, size = 32.dp, emojiSize = 22.sp)
                                Text(p.name, modifier = Modifier.padding(start = 10.dp).weight(1f))
                                Text("w systemie: " + formatAmount(p.stock, p.isWeighed), color = MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                        }
                    }
                }
            }
            Surface(
                shape = RoundedCornerShape(18.dp),
                color = MaterialTheme.colorScheme.surface,
                shadowElevation = 4.dp,
                modifier = Modifier
                    .width(460.dp)
                    .fillMaxHeight(),
            ) {
                Column(Modifier.padding(14.dp)) {
                    Text("Policzone: ${counted.size} produktów · różnice: $diffs", style = MaterialTheme.typography.titleLarge)
                    if (counted.isEmpty()) {
                        Text("Zeskanuj pierwszy produkt z półki.", color = MaterialTheme.colorScheme.onSurfaceVariant,
                            modifier = Modifier.padding(top = 20.dp))
                    }
                    LazyColumn(verticalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.padding(top = 8.dp)) {
                        items(counted, key = { it.first.code }) { (p, value) ->
                            val diff = value - p.stock
                            Surface(
                                shape = RoundedCornerShape(12.dp),
                                color = if (p.code == vm.inventoryLast) MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.5f) else Color.Transparent,
                            ) {
                                Row(Modifier.padding(6.dp), verticalAlignment = Alignment.CenterVertically) {
                                    ProductVisual(p, size = 36.dp, emojiSize = 24.sp)
                                    Column(
                                        Modifier
                                            .weight(1f)
                                            .padding(horizontal = 8.dp)
                                    ) {
                                        Text(p.name, style = MaterialTheme.typography.titleMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                        Text(
                                            "w systemie ${formatAmount(p.stock, p.isWeighed)}" +
                                                if (abs(diff) > 1e-9) " · różnica ${if (diff > 0) "+" else ""}${formatAmount(diff, p.isWeighed)}" else " · zgodne",
                                            color = if (abs(diff) > 1e-9) SaleRed else OkGreen,
                                            style = MaterialTheme.typography.bodyMedium,
                                        )
                                    }
                                    if (!p.isWeighed) {
                                        FilledTonalButton(onClick = { vm.setInventoryCount(p.code, (value - 1).coerceAtLeast(0.0)) }) { Text("−") }
                                    }
                                    TextButton(onClick = { editing = p }) {
                                        Text(formatAmount(value, p.isWeighed), fontWeight = FontWeight.Bold, fontSize = 18.sp)
                                    }
                                    if (!p.isWeighed) {
                                        FilledTonalButton(onClick = { vm.setInventoryCount(p.code, value + 1) }) { Text("+") }
                                    }
                                    TextButton(onClick = { vm.removeInventoryCount(p.code) }) { Text("✕", color = SaleRed) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    editing?.let { p ->
        AmountDialog(
            title = "${p.emoji} ${p.name}",
            subtitle = if (p.isWeighed) "Ile kilogramów? Wpisz w gramach (np. 1250 = 1,250 kg)." else "Ile sztuk jest na półce?",
            weighed = p.isWeighed,
            initial = vm.inventoryCounts[p.code],
            onConfirm = {
                vm.setInventoryCount(p.code, if (p.isWeighed) it else it.roundToInt().toDouble())
                editing = null
            },
            onDismiss = { editing = null },
        )
    }
}
