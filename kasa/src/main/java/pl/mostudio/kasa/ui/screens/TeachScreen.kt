package pl.mostudio.kasa.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.theme.OkGreen

/** Obsługa „pokazuje” kasie owoce, warzywa i pieczywo — kasa zapamiętuje ich wygląd. */
@Composable
fun TeachScreen(vm: KasaViewModel) {
    val products = vm.shop.products.all.filter { !it.hasBarcode && !it.isBag }
    val version = vm.shop.produce.version
    Row(
        Modifier
            .fillMaxSize()
            .padding(20.dp),
        horizontalArrangement = Arrangement.spacedBy(20.dp),
    ) {
        Column(Modifier.weight(1f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text("🍎 Naucz kasę rozpoznawać produkty", style = MaterialTheme.typography.headlineMedium)
            Text(
                "1. Dotknij produktu po prawej.  2. Trzymaj go przed kamerą i powoli obracaj przez ok. 3 sekundy.  " +
                    "3. Powtórz 2–3 razy z różnych stron. Banany, jabłka, cytryny, ogórki i chleb kasa zna od razu.",
                style = MaterialTheme.typography.bodyLarge,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            CameraBox(
                onCode = {},
                hint = vm.teachProduct?.let { "Pokaż: ${it.emoji} ${it.name}" } ?: "Wybierz produkt po prawej",
                useFrontCamera = vm.useFrontCamera,
                onToggleCamera = { vm.useFrontCamera = !vm.useFrontCamera },
                modifier = Modifier.weight(1f).fillMaxWidth(),
                onScores = vm::onTeachScores,
            )
            vm.teachProduct?.let { p ->
                Text("Uczę się: ${p.emoji} ${p.name}", style = MaterialTheme.typography.titleLarge)
                LinearProgressIndicator(
                    progress = { vm.teachFrames / KasaViewModel.TEACH_FRAMES.toFloat() },
                    modifier = Modifier.fillMaxWidth().height(10.dp),
                )
            }
            vm.teachMessage?.let { Text(it, style = MaterialTheme.typography.titleMedium, color = OkGreen) }
            Surface(shape = RoundedCornerShape(14.dp), color = MaterialTheme.colorScheme.surfaceVariant) {
                Text(
                    "Kasa widzi: " + vm.teachPreview.joinToString("  ·  ") { (p, s) -> "${p.emoji} ${p.name} ${(s * 100).toInt()}%" }
                        .ifBlank { "nic pewnego" },
                    modifier = Modifier.padding(12.dp).fillMaxWidth(),
                    style = MaterialTheme.typography.titleMedium,
                )
            }
        }
        Column(Modifier.weight(1f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            LazyVerticalGrid(GridCells.Adaptive(150.dp), modifier = Modifier.weight(1f),
                horizontalArrangement = Arrangement.spacedBy(10.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                items(products, key = { it.code }) { p ->
                    val count = version.let { vm.shop.produce.count(p.code) }
                    val selected = vm.teachProduct?.code == p.code
                    Surface(
                        shape = RoundedCornerShape(18.dp),
                        color = if (selected) MaterialTheme.colorScheme.primaryContainer else MaterialTheme.colorScheme.surface,
                        border = BorderStroke(2.dp, if (selected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outlineVariant),
                        modifier = Modifier.clickable { vm.teachPick(p) },
                    ) {
                        Column(Modifier.padding(10.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                            ProductVisual(p, size = 56.dp, emojiSize = 40.sp)
                            Text(p.name, style = MaterialTheme.typography.titleMedium, maxLines = 1, overflow = TextOverflow.Ellipsis,
                                textAlign = TextAlign.Center)
                            Text(if (count > 0) "✓ wzorców: $count" else "jeszcze nie pokazany",
                                style = MaterialTheme.typography.bodyMedium,
                                color = if (count > 0) OkGreen else MaterialTheme.colorScheme.onSurfaceVariant)
                            if (count > 0) TextButton(onClick = { vm.teachForget(p) }) { Text("Usuń wzorce") }
                        }
                    }
                }
            }
            Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.CenterEnd) {
                Button(onClick = vm::finishTeaching, modifier = Modifier.height(56.dp)) { Text("Zakończ naukę") }
            }
        }
    }
}
