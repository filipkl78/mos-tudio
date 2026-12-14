package pl.mostudio.kasa.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import pl.mostudio.kasa.data.Line
import pl.mostudio.kasa.data.Product
import pl.mostudio.kasa.data.formatClock
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.ShopTab
import pl.mostudio.kasa.ui.StaffAction
import pl.mostudio.kasa.ui.i18n.Lang
import pl.mostudio.kasa.ui.i18n.LocalLang
import pl.mostudio.kasa.ui.i18n.S
import pl.mostudio.kasa.ui.i18n.t
import pl.mostudio.kasa.ui.theme.Amber
import pl.mostudio.kasa.ui.theme.SaleRed

/*
 * Wygląd kasy samoobsługowej jak w sklepie: jasne tło, białe karty, zielony pasek „Wyszukaj po nazwie lub wprowadź kod”,
 * na dole „Pomoc”, „Język” i waga, po prawej koszyk z „Zapłać”. Kolory, nazwa i logo są sklepu z ustawień.
 */

val ScoBackground = Color(0xFFE9EEED)

const val CATEGORY_PRODUCE = "Owoce i warzywa"
const val CATEGORY_BAKERY = "Pieczywo"

/** Kategorie w kolejności jak na kasie: najpierw owoce i warzywa, pieczywo, potem reszta alfabetycznie. */
fun pickerCategories(products: List<Product>): List<String> {
    val all = products.filter { !it.isBag && it.category.isNotBlank() }.map { it.category }.distinct()
    val first = listOf(CATEGORY_PRODUCE, CATEGORY_BAKERY).filter { it in all }
    return first + (all - first.toSet()).sorted()
}

@Composable
fun ScoHeader(vm: KasaViewModel) {
    val elapsed = rememberElapsedMs(vm.startedAt)
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        StoreBadge(vm, MaterialTheme.colorScheme.onSurface, MaterialTheme.typography.titleLarge)
        Text(vm.settings.kioskName, color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.titleMedium)
        Spacer(Modifier.weight(1f))
        if (vm.settings.demoMode) Chip("🧪 DEMO", color = Amber.copy(alpha = 0.35f))
        Chip("⏱ ${formatClock(elapsed)}")
        if (vm.loyaltyActive) Chip("💚 " + S.PointsShort.t(vm.availablePoints), color = MaterialTheme.colorScheme.primaryContainer)
    }
}

/** Ekran skanowania: kamera, polecenie „Proszę zeskanować kolejny artykuł”, ostatni produkt i artykuły bez kodu. */
@Composable
fun ScanHome(vm: KasaViewModel) {
    val last = vm.lines.firstOrNull { it.id == vm.lastLineId } ?: vm.lines.lastOrNull()
    Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(16.dp)) {
        CameraBox(
            onCode = vm::onCameraCode,
            hint = S.CameraHint.t(),
            useFrontCamera = vm.useFrontCamera,
            onToggleCamera = { vm.useFrontCamera = !vm.useFrontCamera },
            modifier = Modifier
                .weight(1.1f)
                .fillMaxHeight(),
        )
        Column(
            Modifier
                .weight(1f)
                .fillMaxHeight()
                .verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Text(
                if (vm.lines.isEmpty()) S.ScoStartTitle.t() else S.ScoNextItem.t(),
                style = MaterialTheme.typography.headlineSmall,
            )
            if (last != null) LastItemCard(vm, last)
            Text(S.ScoNoBarcode.t(), style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
            QuickPick("🍎", S.ScoProduce.t()) { vm.openPicker(CATEGORY_PRODUCE) }
            QuickPick("🥖", S.ScoBakery.t()) { vm.openPicker(CATEGORY_BAKERY) }
            QuickPick("📋", S.ScoAllItems.t()) { vm.openPicker(null) }
        }
    }
}

@Composable
private fun LastItemCard(vm: KasaViewModel, line: Line) {
    Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.45f)) {
        Row(Modifier.padding(12.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            ProductVisual(line.product, size = 60.dp, emojiSize = 42.sp)
            Column(Modifier.weight(1f)) {
                Text(S.ScoLastAdded.t(), style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Text(line.product.name, style = MaterialTheme.typography.titleLarge, maxLines = 2, overflow = TextOverflow.Ellipsis)
                Text(line.detail(), color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            Text(formatPrice(vm.priceContext.total(line)), style = MaterialTheme.typography.headlineSmall)
        }
    }
}

@Composable
private fun QuickPick(icon: String, label: String, onClick: () -> Unit) {
    Surface(
        shape = RoundedCornerShape(14.dp),
        color = Color.White,
        border = BorderStroke(2.dp, MaterialTheme.colorScheme.primary.copy(alpha = 0.6f)),
        modifier = Modifier
            .fillMaxWidth()
            .height(60.dp)
            .clickable(onClick = onClick),
    ) {
        Row(Modifier.padding(horizontal = 16.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Text(icon, fontSize = 28.sp)
            Text(label, style = MaterialTheme.typography.titleLarge, color = MaterialTheme.colorScheme.primary, modifier = Modifier.weight(1f))
            Text("›", fontSize = 30.sp, color = MaterialTheme.colorScheme.primary)
        }
    }
}

/** Lista artykułów jak na kasie w sklepie: zakładki kategorii i kafelki ze zdjęciami. */
@Composable
fun PickerPanel(vm: KasaViewModel) {
    val lang = LocalLang.current
    val all = vm.shop.products.all.filter { !it.isBag }
    val categories = remember(all) { pickerCategories(all) }
    val selected = vm.pickerCategory
    val list = remember(all, selected) {
        (if (selected == null) all else all.filter { it.category == selected }).sortedBy { it.name.lowercase() }
    }
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            item { CategoryTab(S.ScoAllItems.t(), selected == null) { vm.openPicker(null) } }
            items(categories) { c -> CategoryTab(c, selected == c) { vm.openPicker(c) } }
        }
        if (vm.settings.produceCamera && (selected == CATEGORY_PRODUCE || selected == CATEGORY_BAKERY)) ProduceCameraStrip(vm)
        LazyVerticalGrid(
            columns = GridCells.Adaptive(150.dp),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
            modifier = Modifier.fillMaxSize(),
        ) {
            items(list, key = { it.code }) { p ->
                val price = formatPrice(p.price) + unitLabel(p.isWeighed, lang)
                Surface(
                    shape = RoundedCornerShape(12.dp),
                    color = Color.White,
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant),
                    modifier = Modifier.clickable { vm.selectProduct(p) },
                ) {
                    Column(Modifier.padding(8.dp)) {
                        Text(p.name.uppercase(), style = MaterialTheme.typography.labelLarge, fontSize = 13.sp, maxLines = 2,
                            overflow = TextOverflow.Ellipsis, lineHeight = 15.sp, modifier = Modifier.height(32.dp))
                        Box(Modifier.fillMaxWidth().aspectRatio(1.4f), contentAlignment = Alignment.Center) {
                            ProductVisual(p, size = 76.dp, emojiSize = 54.sp)
                        }
                        Text(price, style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.primary)
                    }
                }
            }
        }
    }
}

@Composable
private fun CategoryTab(label: String, selected: Boolean, onClick: () -> Unit) {
    Surface(
        shape = RoundedCornerShape(10.dp),
        color = if (selected) MaterialTheme.colorScheme.primary else Color(0xFF6E8C86),
        modifier = Modifier.clickable(onClick = onClick),
    ) {
        Text(label, color = Color.White, style = MaterialTheme.typography.titleMedium, textAlign = TextAlign.Center,
            modifier = Modifier.padding(horizontal = 14.dp, vertical = 10.dp))
    }
}

/** Kamera rozpoznająca owoce i warzywa nad listą („Czy to…?”). */
@Composable
fun ProduceCameraStrip(vm: KasaViewModel) {
    if (!vm.produceCamera) {
        OutlinedButton(onClick = vm::toggleProduceCamera, modifier = Modifier.fillMaxWidth().height(52.dp)) {
            Text(S.ProduceCamera.t(), fontSize = 19.sp)
        }
        return
    }
    Row(Modifier.fillMaxWidth().height(220.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        CameraBox(
            onCode = {},
            hint = S.ProduceLooking.t(),
            useFrontCamera = vm.useFrontCamera,
            onToggleCamera = { vm.useFrontCamera = !vm.useFrontCamera },
            modifier = Modifier.weight(1f).fillMaxHeight(),
            onScores = vm::onProduceScores,
        )
        Column(Modifier.weight(1f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text(S.ProduceIsIt.t(), style = MaterialTheme.typography.titleLarge)
            if (vm.produceSuggestions.isEmpty()) {
                Text(if (vm.produceNothing) S.ProduceNone.t() else S.ProduceLooking.t(),
                    style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            vm.produceSuggestions.forEach { p ->
                Surface(
                    shape = RoundedCornerShape(14.dp),
                    color = MaterialTheme.colorScheme.primaryContainer,
                    modifier = Modifier.fillMaxWidth().clickable { vm.pickSuggestion(p) },
                ) {
                    Row(Modifier.padding(8.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        ProductVisual(p, size = 40.dp, emojiSize = 30.sp)
                        Text(p.name, style = MaterialTheme.typography.titleLarge, modifier = Modifier.weight(1f), maxLines = 1,
                            overflow = TextOverflow.Ellipsis)
                        Text("✓", style = MaterialTheme.typography.titleLarge, color = MaterialTheme.colorScheme.primary)
                    }
                }
            }
            Spacer(Modifier.weight(1f))
            TextButton(onClick = vm::toggleProduceCamera) { Text(S.ProduceClose.t()) }
        }
    }
}

/** Zielony pasek „Wyszukaj po nazwie lub wprowadź kod” (i „Powrót”, gdy jesteśmy poza skanowaniem). */
@Composable
fun ScoSearchBar(vm: KasaViewModel, onOpen: () -> Unit = { vm.selectTab(ShopTab.Search) }) {
    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
        Surface(
            shape = RoundedCornerShape(12.dp),
            color = MaterialTheme.colorScheme.primary,
            modifier = Modifier
                .weight(1f)
                .height(62.dp)
                .clickable(onClick = onOpen),
        ) {
            Row(Modifier.padding(horizontal = 18.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                Text("🔍", fontSize = 26.sp)
                Text(S.ScoSearchBar.t(), color = Color.White, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold,
                    maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
        if (vm.screen == pl.mostudio.kasa.ui.Screen.Shopping && vm.tab != ShopTab.Scan) {
            Surface(
                shape = RoundedCornerShape(12.dp),
                color = Color(0xFF37474F),
                modifier = Modifier
                    .height(62.dp)
                    .clickable { vm.selectTab(ShopTab.Scan) },
            ) {
                Row(Modifier.padding(horizontal = 18.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text("‹  " + S.ScoBack.t(), color = Color.White, style = MaterialTheme.typography.titleLarge)
                }
            }
        }
    }
}

/** Dolny pasek: Pomoc, Język, Karta klienta, Butelki, Anuluj i waga. */
@Composable
fun ScoBottomBar(vm: KasaViewModel, onCancel: () -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        BottomAction("🙋", S.ScoHelp.t()) { vm.requestStaff(StaffAction.Help) }
        LanguageButton(vm)
        BottomAction("💚", S.ScoCard.t(), selected = vm.tab == ShopTab.MyCard) {
            // Bez karty: okienko z numerem telefonu jak w sklepie; z kartą: punkty, nagrody i kupony
            if (vm.loyaltyActive) vm.selectTab(ShopTab.MyCard) else vm.openLoyalty()
        }
        BottomAction("♻️", S.ScoBottles.t(), selected = vm.tab == ShopTab.Deposit) { vm.selectTab(ShopTab.Deposit) }
        BottomAction("✖️", S.ScoCancel.t(), color = SaleRed, onClick = onCancel)
        Spacer(Modifier.weight(1f))
        ScaleDisplay()
    }
}

@Composable
fun BottomAction(icon: String, label: String, selected: Boolean = false, onDark: Boolean = false, color: Color? = null, onClick: () -> Unit) {
    Column(
        Modifier
            .clip(RoundedCornerShape(12.dp))
            .background(if (selected) MaterialTheme.colorScheme.primaryContainer else Color.Transparent)
            .clickable(onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 4.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(icon, fontSize = 26.sp)
        Text(label, fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
            color = color ?: if (onDark) Color.White else MaterialTheme.colorScheme.onSurface)
    }
}

/** „Język” z flagą — rozwija listę języków. */
@Composable
fun LanguageButton(vm: KasaViewModel, onDark: Boolean = false) {
    var open by remember { mutableStateOf(false) }
    Box {
        BottomAction(vm.lang.flag, S.ScoLanguage.t(), onDark = onDark) { open = true }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            Lang.entries.forEach { l ->
                DropdownMenuItem(
                    text = { Text(l.flag + "   " + l.label, fontSize = 22.sp) },
                    onClick = {
                        open = false
                        vm.selectLanguage(l)
                    },
                )
            }
        }
    }
}

/** Waga pod skanerem (na niby) z limitami jak w sklepie. */
@Composable
fun ScaleDisplay(onDark: Boolean = false) {
    val color = if (onDark) Color.White else MaterialTheme.colorScheme.onSurface
    Column(horizontalAlignment = Alignment.End, modifier = Modifier.padding(end = 6.dp)) {
        Text("0,000 kg", color = color, fontSize = 28.sp, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold)
        Text(S.ScoScaleLimits.t(), color = color.copy(alpha = 0.7f), fontSize = 12.sp)
    }
}

/** Wiersz podsumowania koszyka (po prawej). */
@Composable
fun ScoTotalRow(label: String, value: String, color: Color = Color.Unspecified, big: Boolean = false) {
    Row(verticalAlignment = Alignment.Bottom) {
        Text(label, style = if (big) MaterialTheme.typography.titleLarge else MaterialTheme.typography.bodyLarge,
            color = color, modifier = Modifier.weight(1f))
        Text(value, style = if (big) MaterialTheme.typography.headlineSmall else MaterialTheme.typography.bodyLarge, color = color)
    }
}
