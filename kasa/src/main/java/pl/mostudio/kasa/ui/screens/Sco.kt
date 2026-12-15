package pl.mostudio.kasa.ui.screens

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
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
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import pl.mostudio.kasa.data.Line
import pl.mostudio.kasa.data.Product
import pl.mostudio.kasa.data.formatClock
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.ShopTab
import pl.mostudio.kasa.ui.i18n.Lang
import pl.mostudio.kasa.ui.i18n.LocalLang
import pl.mostudio.kasa.ui.i18n.S
import pl.mostudio.kasa.ui.i18n.t
import pl.mostudio.kasa.ui.icons.Ic
import pl.mostudio.kasa.ui.theme.K
import pl.mostudio.kasa.ui.theme.PlexMono
import pl.mostudio.kasa.ui.theme.TABULAR

/*
 * Ekran zakupów jak na kasie w sklepie: nagłówek w kolorze sklepu, kamera i polecenie „Proszę zeskanować kolejny
 * artykuł”, skróty do artykułów bez kodu, pole wyszukiwania i pasek narzędzi na dole, koszyk po prawej.
 */

const val CATEGORY_PRODUCE = "Owoce i warzywa"
const val CATEGORY_BAKERY = "Pieczywo"

/** Kategorie w kolejności jak na kasie: najpierw owoce i warzywa, pieczywo, potem reszta alfabetycznie. */
fun pickerCategories(products: List<Product>): List<String> {
    val all = products.filter { !it.isBag && !it.withdrawn && it.category.isNotBlank() }.map { it.category }.distinct()
    val first = listOf(CATEGORY_PRODUCE, CATEGORY_BAKERY).filter { it in all }
    return first + (all - first.toSet()).sorted()
}

/** Nagłówek ekranu zakupów: sklep, czas zakupów i punkty z karty. */
@Composable
fun ScoHeader(vm: KasaViewModel) {
    val elapsed = rememberElapsedMs(vm.startedAt)
    val p = K.p
    BrandHeader(vm) {
        if (vm.loyaltyActive) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                KIcon(Ic.loyalty, size = 20.dp, tint = p.onBrand)
                Text(S.PointsShort.t(vm.availablePoints), color = p.onBrand, fontSize = 17.sp, fontWeight = FontWeight.Medium)
                vm.customerTier?.let { Tag(it.label, color = p.ink, background = p.panel) }
            }
            Spacer(Modifier.width(20.dp))
        }
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            KIcon(Ic.timer, size = 20.dp, tint = p.onBrand.copy(alpha = 0.85f))
            Text(formatClock(elapsed), color = p.onBrand, fontSize = 17.sp, style = TextStyle(fontFeatureSettings = TABULAR))
        }
        Spacer(Modifier.width(20.dp))
    }
}

/** Skanowanie: kamera, polecenie, ostatni produkt (z „Cofnij”), artykuły bez kodu, popularne i lista zakupów. */
@Composable
fun ScanHome(vm: KasaViewModel) {
    val last = vm.lines.firstOrNull { it.id == vm.lastLineId } ?: vm.lines.lastOrNull()
    Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(20.dp)) {
        CameraBox(
            onCode = vm::onCameraCode,
            hint = S.CameraHint.t(),
            useFrontCamera = vm.useFrontCamera,
            onToggleCamera = { vm.useFrontCamera = !vm.useFrontCamera },
            modifier = Modifier.weight(1f).fillMaxHeight(),
        )
        Column(
            Modifier.weight(1f).fillMaxHeight().verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Text(if (vm.lines.isEmpty()) S.ScoStartTitle.t() else S.ScoNextItem.t(), fontSize = 24.sp, fontWeight = FontWeight.SemiBold,
                lineHeight = 30.sp)
            if (last != null) LastItemCard(vm, last)
            vm.shoppingList?.let { ShoppingListCard(vm) }
            SectionLabel(S.ScoNoBarcode.t())
            QuickPick("apple", S.ScoProduce.t()) { vm.openPicker(CATEGORY_PRODUCE) }
            QuickPick("bread", S.ScoBakery.t()) { vm.openPicker(CATEGORY_BAKERY) }
            QuickPick(null, S.ScoAllItems.t()) { vm.openPicker(null) }
            val popular = vm.popular
            if (popular.isNotEmpty() && vm.shoppingList == null) {
                SectionLabel(S.Popular.t(), Modifier.padding(top = 4.dp))
                popular.chunked(3).forEach { row ->
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        row.forEach { pr -> SmallTile(vm, pr, Modifier.weight(1f)) }
                        repeat(3 - row.size) { Spacer(Modifier.weight(1f)) }
                    }
                }
            }
        }
    }
}

@Composable
private fun LastItemCard(vm: KasaViewModel, line: Line) {
    val p = K.p
    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    val undoLeft = ((vm.undoUntil - now) / 1000).toInt()
    LaunchedEffect(vm.undoUntil) {
        while (System.currentTimeMillis() < vm.undoUntil) {
            now = System.currentTimeMillis()
            delay(250)
        }
        now = System.currentTimeMillis()
    }
    Panel(padding = PaddingValues(14.dp), border = p.brand) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            ProductPicture(line.product, 64.dp)
            Column(Modifier.weight(1f)) {
                Text(S.ScoLastAdded.t(), fontSize = 14.sp, color = p.ink2)
                Text(line.product.name, fontSize = 20.sp, fontWeight = FontWeight.SemiBold, maxLines = 2, overflow = TextOverflow.Ellipsis)
                Text(line.detail(), fontSize = 15.sp, color = p.ink2)
            }
            Money(vm.priceContext.total(line), size = 24.sp, weight = FontWeight.SemiBold)
        }
        if (vm.undoLineId == line.id && undoLeft >= 0) {
            Spacer(Modifier.height(10.dp))
            KButton(S.Undo.t() + " (${undoLeft + 1} s)", vm::undoLast, Modifier.fillMaxWidth(), kind = BtnKind.Secondary,
                icon = Ic.undo, height = 48.dp, fontSize = 16.sp)
        }
    }
}

@Composable
private fun QuickPick(pictogram: String?, label: String, onClick: () -> Unit) {
    val p = K.p
    Row(
        Modifier.fillMaxWidth().height(60.dp).clip(RoundedCornerShape(K.radius)).background(p.panel)
            .border(1.dp, p.lineStrong, RoundedCornerShape(K.radius)).clickable(onClick = onClick).padding(horizontal = 16.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        if (pictogram != null) Pictogram(pictogram, 30.dp, tint = if (p.highContrast) p.ink else p.brandDark)
        else KIcon(Ic.grid, size = 28.dp, tint = if (p.highContrast) p.ink else p.brandDark)
        Text(label, fontSize = 19.sp, fontWeight = FontWeight.Medium, modifier = Modifier.weight(1f))
        KIcon(Ic.next, size = 24.dp, tint = p.ink3)
    }
}

@Composable
private fun SmallTile(vm: KasaViewModel, product: Product, modifier: Modifier) {
    val p = K.p
    val shown = vm.shownProduct(product)
    Column(
        modifier.clip(RoundedCornerShape(K.radius)).background(p.panel).border(1.dp, p.line, RoundedCornerShape(K.radius))
            .clickable { vm.selectProduct(product) }.padding(10.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        ProductPicture(product, 48.dp)
        Text(product.name, fontSize = 14.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Text(formatPrice(shown.price) + unitLabel(product.isWeighed, LocalLang.current), fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
            style = TextStyle(fontFeatureSettings = TABULAR))
    }
}

/** Lista zakupów z telefonu: pozycje odhaczają się, gdy trafią do koszyka. */
@Composable
private fun ShoppingListCard(vm: KasaViewModel) {
    val list = vm.shoppingList ?: return
    val p = K.p
    val progress = vm.listProgress
    val done = list.items.count { (progress[it.code] ?: 0) >= it.quantity }
    Panel(padding = PaddingValues(14.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            KIcon(Ic.listChecks, size = 22.dp, tint = p.brand)
            Spacer(Modifier.width(10.dp))
            Text(S.ListTitle.t() + "  $done / ${list.items.size}", fontSize = 18.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
            Box(Modifier.size(40.dp).clip(RoundedCornerShape(K.radius)).clickable(onClick = vm::closeShoppingList), contentAlignment = Alignment.Center) {
                KIcon(Ic.close, size = 20.dp, tint = p.ink3)
            }
        }
        Spacer(Modifier.height(6.dp))
        list.items.forEach { item ->
            val have = progress[item.code] ?: 0
            val ok = have >= item.quantity
            Row(Modifier.fillMaxWidth().padding(vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                KIcon(if (ok) Ic.squareCheck else Ic.square, size = 22.dp, tint = if (ok) p.ok else p.ink3)
                Spacer(Modifier.width(10.dp))
                Text(item.name, fontSize = 16.sp, color = if (ok) p.ink3 else p.ink, modifier = Modifier.weight(1f), maxLines = 1,
                    overflow = TextOverflow.Ellipsis)
                Text("$have / ${item.quantity}", fontSize = 15.sp, color = p.ink2, style = TextStyle(fontFeatureSettings = TABULAR))
            }
        }
        if (done == list.items.size) {
            Spacer(Modifier.height(6.dp))
            NoticeStrip(S.ListDone.t(), NoticeKind.Ok)
        }
    }
}

/** Artykuły bez kodu i cała lista: zakładki kategorii i kafelki. Przytrzymanie kafelka = karta produktu. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun PickerPanel(vm: KasaViewModel) {
    val p = K.p
    val lang = LocalLang.current
    val all = vm.shop.products.all.filter { !it.isBag && !it.withdrawn }
    val categories = remember(all) { pickerCategories(all) }
    val selected = vm.pickerCategory
    val list = remember(all, selected) {
        (if (selected == null) all else all.filter { it.category == selected }).sortedBy { it.name.lowercase() }
    }
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        LazyRow(horizontalArrangement = Arrangement.spacedBy(0.dp), modifier = Modifier.border(width = 0.dp, color = Color.Transparent)) {
            item { CategoryTab(S.ScoAllItems.t(), selected == null) { vm.openPicker(null) } }
            items(categories) { c -> CategoryTab(c, selected == c) { vm.openPicker(c) } }
        }
        HLine()
        if (vm.settings.produceCamera && (selected == CATEGORY_PRODUCE || selected == CATEGORY_BAKERY)) ProduceCameraStrip(vm)
        LazyVerticalGrid(
            columns = GridCells.Adaptive(156.dp),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
            modifier = Modifier.fillMaxSize(),
        ) {
            items(list, key = { it.code }) { pr ->
                val shown = vm.shownProduct(pr)
                val unit = vm.unitPriceText(pr)
                Column(
                    Modifier.clip(RoundedCornerShape(K.radius)).background(p.panel).border(1.dp, p.line, RoundedCornerShape(K.radius))
                        .combinedClickable(onClick = { vm.selectProduct(pr) }, onLongClick = { vm.showProductInfo(pr) })
                        .padding(10.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Box(Modifier.fillMaxWidth().height(84.dp), contentAlignment = Alignment.Center) {
                        ProductPicture(pr, 76.dp)
                        ProductBadge(pr, Modifier.align(Alignment.TopStart))
                    }
                    Text(pr.name, fontSize = 15.sp, maxLines = 2, overflow = TextOverflow.Ellipsis, lineHeight = 18.sp, modifier = Modifier.height(36.dp))
                    Row(verticalAlignment = Alignment.Bottom) {
                        Text(formatPrice(shown.price), fontSize = 17.sp, fontWeight = FontWeight.SemiBold, style = TextStyle(fontFeatureSettings = TABULAR))
                        Text(unitLabel(pr.isWeighed, lang), fontSize = 13.sp, color = p.ink2)
                    }
                    if (unit != null && !pr.isWeighed) Text(unit, fontSize = 12.sp, color = p.ink3, maxLines = 1)
                }
            }
        }
    }
}

@Composable
private fun CategoryTab(label: String, selected: Boolean, onClick: () -> Unit) {
    val p = K.p
    Column(Modifier.clickable(onClick = onClick).padding(horizontal = 4.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Text(label, fontSize = 17.sp, fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Normal,
            color = if (selected) p.ink else p.ink2, modifier = Modifier.padding(horizontal = 14.dp, vertical = 12.dp))
        Box(Modifier.height(3.dp).fillMaxWidth().background(if (selected) p.brand else Color.Transparent))
    }
}

/** Kamera rozpoznająca owoce i warzywa nad listą („Czy to…?”). */
@Composable
fun ProduceCameraStrip(vm: KasaViewModel) {
    val p = K.p
    if (!vm.produceCamera) {
        KButton(S.ProduceCamera.t(), vm::toggleProduceCamera, Modifier.fillMaxWidth(), kind = BtnKind.Secondary, icon = Ic.camera, height = 52.dp)
        return
    }
    Row(Modifier.fillMaxWidth().height(220.dp), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        CameraBox(
            onCode = {},
            hint = S.ProduceLooking.t(),
            useFrontCamera = vm.useFrontCamera,
            onToggleCamera = { vm.useFrontCamera = !vm.useFrontCamera },
            modifier = Modifier.weight(1f).fillMaxHeight(),
            onScores = vm::onProduceScores,
        )
        Column(Modifier.weight(1f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text(S.ProduceIsIt.t(), fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
            if (vm.produceSuggestions.isEmpty()) {
                Text(if (vm.produceNothing) S.ProduceNone.t() else S.ProduceLooking.t(), fontSize = 16.sp, color = p.ink2)
            }
            vm.produceSuggestions.forEach { pr ->
                Row(
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(K.radius)).background(p.brandSoft).clickable { vm.pickSuggestion(pr) }.padding(8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    ProductPicture(pr, 40.dp)
                    Text(pr.name, fontSize = 18.sp, fontWeight = FontWeight.Medium, modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                    KIcon(Ic.check, size = 22.dp, tint = p.brand)
                }
            }
            Spacer(Modifier.weight(1f))
            KButton(S.ProduceClose.t(), vm::toggleProduceCamera, kind = BtnKind.Ghost, height = 44.dp, fontSize = 15.sp)
        }
    }
}

/** Pole wyszukiwania pod treścią (i „Powrót”, gdy nie jesteśmy na skanowaniu). */
@Composable
fun ScoSearchBar(vm: KasaViewModel, onOpen: () -> Unit = { vm.selectTab(ShopTab.Search) }) {
    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
        if (vm.tab != ShopTab.Scan) {
            KButton(S.ScoBack.t(), { vm.selectTab(ShopTab.Scan) }, kind = BtnKind.Dark, icon = Ic.back, height = 60.dp)
        }
        SearchField(onClick = onOpen, modifier = Modifier.weight(1f))
    }
}

/** „Język” z flagą — rozwija listę języków. */
@Composable
fun LanguageButton(vm: KasaViewModel) {
    var open by remember { mutableStateOf(false) }
    Box {
        ToolButton(Ic.language, vm.lang.label, { open = true }, leading = { Flag(vm.lang, width = 30.dp) })
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            Lang.entries.forEach { l ->
                DropdownMenuItem(
                    text = { Text(l.label, fontSize = 20.sp) },
                    leadingIcon = { Flag(l, width = 32.dp) },
                    onClick = {
                        open = false
                        vm.selectLanguage(l)
                    },
                )
            }
        }
    }
}

/** Waga pod skanerem (na niby) z limitami — wyświetlacz jak w prawdziwej wadze. */
@Composable
fun ScaleDisplay() {
    val p = K.p
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        Column(horizontalAlignment = Alignment.End) {
            Text(S.Scale.t(), fontSize = 13.sp, color = p.ink2)
            Text(S.ScoScaleLimits.t(), fontSize = 11.sp, color = p.ink3)
        }
        Box(Modifier.clip(RoundedCornerShape(K.radiusSmall)).background(Color(0xFF1C2127)).padding(horizontal = 12.dp, vertical = 6.dp)) {
            Text("0,000 kg", color = Color(0xFFB8F5C8), fontSize = 24.sp, fontFamily = PlexMono, fontWeight = FontWeight.SemiBold)
        }
    }
}

/** Wiersz podsumowania koszyka (po prawej). */
@Composable
fun ScoTotalRow(label: String, value: String, color: Color = Color.Unspecified, big: Boolean = false) {
    Row(verticalAlignment = Alignment.Bottom) {
        Text(label, fontSize = if (big) 22.sp else 17.sp, fontWeight = if (big) FontWeight.SemiBold else FontWeight.Normal,
            color = if (color == Color.Unspecified) K.p.ink2.takeIf { !big } ?: Color.Unspecified else color, modifier = Modifier.weight(1f))
        Text(value, fontSize = if (big) 30.sp else 17.sp, fontWeight = if (big) FontWeight.SemiBold else FontWeight.Medium, color = color,
            style = TextStyle(fontFeatureSettings = TABULAR))
    }
}


/** Znaczek na kafelku: „Nowość”, „Ostatnie sztuki!” albo limit na klienta. */
@Composable
fun ProductBadge(product: Product, modifier: Modifier = Modifier) {
    val p = K.p
    when {
        product.limit > 0 -> Tag(S.LimitTag.t(product.limit), modifier = modifier)
        product.lastPieces -> Tag(S.LastPieces.t(), color = p.ink, background = p.warnSoft, modifier = modifier)
        product.isNew(System.currentTimeMillis()) -> Tag(S.NewTag.t(), color = p.onBrand, background = p.brand, modifier = modifier)
    }
}
