package pl.mostudio.kasa.ui.screens

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import pl.mostudio.kasa.data.Product
import pl.mostudio.kasa.data.PromoKind
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.ShopTab
import pl.mostudio.kasa.ui.i18n.S
import pl.mostudio.kasa.ui.i18n.t
import pl.mostudio.kasa.ui.theme.Amber
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** Jedna promocja na ekranie powitalnym. */
private data class Deal(val product: Product?, val emoji: String, val title: String, val big: String, val oldPrice: String?, val note: String)

@Composable
fun WelcomeScreen(vm: KasaViewModel) {
    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    LaunchedEffect(Unit) {
        while (true) {
            now = System.currentTimeMillis()
            delay(1000)
        }
    }
    val clock = remember(now / 60_000) { SimpleDateFormat("HH:mm", Locale.ROOT).format(Date(now)) }

    Box(
        Modifier
            .fillMaxSize()
            .background(Brush.linearGradient(listOf(MaterialTheme.colorScheme.primary, MaterialTheme.colorScheme.onPrimaryContainer)))
    ) {
        Column(Modifier.fillMaxSize()) {
            // Pasek górny: sklep, kasa, język, godzina
            Row(
                Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 24.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                StoreBadge(vm, Color.White, MaterialTheme.typography.titleLarge)
                Text(vm.settings.kioskName, color = Color.White.copy(alpha = 0.7f), style = MaterialTheme.typography.titleMedium)
                Spacer(Modifier.weight(1f))
                if (vm.settings.demoMode) {
                    Text(
                        S.DemoBadge.t(),
                        color = Color.Black,
                        style = MaterialTheme.typography.titleMedium,
                        modifier = Modifier
                            .background(Amber, RoundedCornerShape(50))
                            .padding(horizontal = 14.dp, vertical = 6.dp),
                    )
                }
                Text(clock, color = Color.White, style = MaterialTheme.typography.headlineSmall)
            }

            Row(
                Modifier
                    .weight(1f)
                    .fillMaxWidth()
                    .padding(horizontal = 24.dp),
                horizontalArrangement = Arrangement.spacedBy(24.dp),
            ) {
                // Lewa strona jak na kasie w sklepie: duże pole „Rozpocznij skanowanie…”, pasek wyszukiwania, skróty
                Column(
                    Modifier
                        .weight(1.15f)
                        .fillMaxHeight()
                        .verticalScroll(rememberScrollState()),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(14.dp, Alignment.CenterVertically),
                ) {
                    Surface(
                        shape = RoundedCornerShape(22.dp),
                        color = if (vm.settings.kidsMode) Color.Transparent else Color.White,
                        shadowElevation = if (vm.settings.kidsMode) 0.dp else 6.dp,
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable(interactionSource = remember { MutableInteractionSource() }, indication = null, onClick = vm::start),
                    ) {
                        Column(
                            Modifier.padding(horizontal = 28.dp, vertical = 26.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            if (vm.settings.kidsMode) {
                                KidsWelcome(vm)
                            } else {
                                StoreLogo(vm, 84.dp)
                                Text(S.ScoWelcomeTitle.t(), style = MaterialTheme.typography.headlineLarge, textAlign = TextAlign.Center,
                                    color = MaterialTheme.colorScheme.onSurface)
                                Text(S.TouchToStart.t(), style = MaterialTheme.typography.titleLarge, textAlign = TextAlign.Center,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                            Button(
                                onClick = vm::start,
                                shape = RoundedCornerShape(14.dp),
                                modifier = Modifier
                                    .width(340.dp)
                                    .height(70.dp),
                            ) { Text(S.Start.t(), fontSize = 26.sp, fontWeight = FontWeight.Bold) }
                        }
                    }
                    // Pasek „Wyszukaj po nazwie lub wprowadź kod” — od razu do wyszukiwarki
                    Surface(
                        shape = RoundedCornerShape(14.dp),
                        color = Color.White.copy(alpha = 0.95f),
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(64.dp)
                            .clickable {
                                vm.start()
                                vm.selectTab(ShopTab.Search)
                            },
                    ) {
                        Row(Modifier.padding(horizontal = 20.dp), verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                            Text("🔍", fontSize = 26.sp)
                            Text(S.ScoSearchBar.t(), style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold,
                                color = MaterialTheme.colorScheme.primary)
                        }
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        if (!vm.settings.kidsMode) WelcomeOutlined(S.HaveCard.t(), vm::openLoyalty)
                        WelcomeOutlined(S.ReturnBottles.t()) {
                            vm.start()
                            vm.selectTab(ShopTab.Deposit)
                        }
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        WelcomeOutlined(S.HowItWorks.t(), vm::openTutorial)
                        if (vm.settings.queueEnabled) WelcomeOutlined(S.TakeTicket.t(), vm::takeTicket)
                    }
                }

                // Prawa strona: promocje, „Skanuj i kupuj” i numerki
                Column(Modifier.weight(1f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    PromoBoard(vm, now, Modifier.weight(1f).fillMaxWidth().padding(top = 8.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                        ScanAndGoCard(vm, Modifier.weight(1f))
                        NowServingCard(vm, Modifier.width(170.dp))
                    }
                }
            }

            // Dół jak na kasie w sklepie: Pomoc, Język, adres panelu dla obsługi i waga
            Row(
                Modifier
                    .fillMaxWidth()
                    .background(Color.Black.copy(alpha = 0.12f))
                    .padding(horizontal = 16.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                BottomAction("🙋", S.ScoHelp.t(), onDark = true) { vm.requestStaff(pl.mostudio.kasa.ui.StaffAction.Help) }
                LanguageButton(vm, onDark = true)
                Text(
                    when {
                        vm.panelError != null -> "⚠️ " + vm.panelError
                        vm.panelAddress != null -> "💻 Panel sklepu na laptopie: " + vm.panelAddress +
                            if (vm.panelsConnected > 0) "  ·  połączono (${vm.panelsConnected})" else ""
                        else -> "💻 Panel sklepu: połącz tablet z Wi-Fi"
                    },
                    color = Color.White.copy(alpha = 0.85f),
                    style = MaterialTheme.typography.bodyLarge,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.weight(1f),
                )
                ScaleDisplay(onDark = true)
            }
        }
    }
}

@Composable
private fun WelcomeOutlined(text: String, onClick: () -> Unit) {
    OutlinedButton(
        onClick = onClick,
        shape = RoundedCornerShape(20.dp),
        border = BorderStroke(2.dp, Color.White),
        colors = ButtonDefaults.outlinedButtonColors(contentColor = Color.White),
        modifier = Modifier
            .width(280.dp)
            .height(68.dp),
    ) { Text(text, fontSize = 18.sp, textAlign = TextAlign.Center, maxLines = 2) }
}

/** Gazetka: aktualne promocje i ceny z kartą, przewijane co kilka sekund. */
@Composable
private fun PromoBoard(vm: KasaViewModel, now: Long, modifier: Modifier) {
    val products = vm.shop.products.all
    val withCard = S.WithCard.t()
    val deals = remember(products.toList(), vm.shop.promotions.all.toList(), now / 60_000, withCard) {
        val list = mutableListOf<Deal>()
        vm.shop.promotions.all.filter { it.isRunning(now) }.forEach { promo ->
            val first = promo.productCodes.firstNotNullOfOrNull { code -> products.firstOrNull { it.code == code } }
                ?: products.firstOrNull { promo.category.isNotBlank() && it.category == promo.category }
            val note = buildList {
                if (promo.kind == PromoKind.Bundle) add(promo.productCodes.mapNotNull { c -> products.firstOrNull { it.code == c }?.name }.joinToString(" + "))
                else if (promo.category.isNotBlank()) add(promo.category)
                if (promo.whenText.isNotBlank()) add(promo.whenText)
            }.joinToString(" · ")
            list += Deal(first, first?.emoji ?: "🏷️", promo.name, promo.describe, null, note)
        }
        products.filter { it.loyaltyPrice != null }.forEach { p ->
            list += Deal(p, p.emoji, p.name, formatPrice(p.loyaltyPrice!!) + if (p.isWeighed) "/kg" else "", formatPrice(p.price), "💚 $withCard")
        }
        list
    }
    if (deals.isEmpty()) {
        Box(modifier)
        return
    }
    var index by remember { mutableIntStateOf(0) }
    LaunchedEffect(deals.size) {
        while (true) {
            delay(4000)
            index = (index + 1) % deals.size
        }
    }
    val current = deals[index % deals.size]
    Column(modifier, verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text(S.PromosTitle.t(), color = Color.White, style = MaterialTheme.typography.headlineSmall)
        AnimatedContent(
            targetState = current,
            transitionSpec = { (slideInHorizontally { it / 3 } + fadeIn()) togetherWith (slideOutHorizontally { -it / 3 } + fadeOut()) },
            label = "deal",
            modifier = Modifier.weight(1f),
        ) { deal ->
            Surface(shape = RoundedCornerShape(28.dp), color = Color.White, modifier = Modifier.fillMaxSize()) {
                Column(
                    Modifier.padding(24.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterVertically),
                ) {
                    if (deal.product != null) ProductVisual(deal.product, size = 120.dp, emojiSize = 84.sp)
                    else Text(deal.emoji, fontSize = 84.sp)
                    Text(deal.title, style = MaterialTheme.typography.headlineSmall, textAlign = TextAlign.Center, maxLines = 2,
                        overflow = TextOverflow.Ellipsis)
                    deal.oldPrice?.let {
                        Text(it, style = MaterialTheme.typography.titleLarge, color = Color.Gray, textDecoration = TextDecoration.LineThrough)
                    }
                    Text(
                        deal.big,
                        fontSize = 44.sp,
                        fontWeight = FontWeight.Black,
                        color = Color.White,
                        modifier = Modifier
                            .background(Color(0xFFD32F2F), RoundedCornerShape(16.dp))
                            .padding(horizontal = 18.dp, vertical = 4.dp),
                    )
                    if (deal.note.isNotBlank()) Text(deal.note, color = Color.DarkGray, textAlign = TextAlign.Center)
                }
            }
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center) {
            deals.indices.forEach { i ->
                Box(
                    Modifier
                        .padding(3.dp)
                        .size(if (i == index % deals.size) 12.dp else 8.dp)
                        .background(Color.White.copy(alpha = if (i == index % deals.size) 1f else 0.5f), CircleShape)
                )
            }
        }
    }
}
