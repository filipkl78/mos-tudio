package pl.mostudio.kasa.ui.screens

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.basicMarquee
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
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
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import pl.mostudio.kasa.data.Opt
import pl.mostudio.kasa.data.Product
import pl.mostudio.kasa.data.PromoKind
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.data.on
import pl.mostudio.kasa.data.text
import pl.mostudio.kasa.ui.CheckMode
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.ShopTab
import pl.mostudio.kasa.ui.StaffAction
import pl.mostudio.kasa.ui.i18n.S
import pl.mostudio.kasa.ui.i18n.t
import pl.mostudio.kasa.ui.icons.Ic
import pl.mostudio.kasa.ui.theme.K
import pl.mostudio.kasa.ui.theme.TABULAR
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** Jedna promocja na ekranie powitalnym. */
private data class Deal(val product: Product?, val title: String, val big: String, val oldPrice: String?, val note: String)

@Composable
fun WelcomeScreen(vm: KasaViewModel) {
    val p = K.p
    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    LaunchedEffect(Unit) {
        while (true) {
            now = System.currentTimeMillis()
            delay(1000)
        }
    }
    Column(Modifier.fillMaxSize().background(p.bg)) {
        BrandHeader(vm, now)
        Row(
            Modifier.weight(1f).fillMaxWidth().padding(24.dp),
            horizontalArrangement = Arrangement.spacedBy(24.dp),
        ) {
            Column(Modifier.weight(1.1f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                if (vm.settings.kidsMode) KidsWelcome(vm, Modifier.weight(1f)) else StartPanel(vm, Modifier.weight(1f))
                SearchField(onClick = {
                    vm.start()
                    vm.selectTab(ShopTab.Search)
                })
                WelcomeActions(vm)
            }
            Column(Modifier.weight(1f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                vm.closingIn?.let { NoticeStrip(S.ClosingSoon.t(it), NoticeKind.Warn) }
                vm.productOfWeek?.let { pw ->
                    Panel(Modifier.fillMaxWidth().clickable { vm.showProductInfo(pw) }, padding = PaddingValues(14.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                            ProductPicture(pw, 56.dp)
                            Column(Modifier.weight(1f)) {
                                Text("⭐ " + S.ProductOfWeek.t(), fontSize = 14.sp, color = p.ink2)
                                Text(pw.name, fontSize = 19.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            }
                            Money(pw.loyaltyPrice ?: pw.price, size = 24.sp, weight = FontWeight.SemiBold, color = if (pw.loyaltyPrice != null) p.sale else p.ink)
                        }
                    }
                }
                PromoBoard(vm, now, Modifier.weight(1f).fillMaxWidth())
                Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                    ScanAndGoCard(vm, Modifier.weight(1f))
                    NowServingCard(vm, Modifier.width(190.dp))
                }
            }
        }
        Ticker(vm)
        BottomBar(vm, welcome = true)
    }
}

/** Nagłówek w kolorze sklepu: logo, nazwa, kasa i godzina. */
@Composable
fun BrandHeader(vm: KasaViewModel, now: Long = System.currentTimeMillis(), trailing: @Composable () -> Unit = {}) {
    val p = K.p
    val clock = remember(now / 60_000) { SimpleDateFormat("HH:mm", Locale.ROOT).format(Date(now)) }
    val date = remember(now / 3_600_000) { SimpleDateFormat("dd.MM.yyyy", Locale.ROOT).format(Date(now)) }
    Column {
        Row(
            Modifier.fillMaxWidth().height(64.dp).background(p.brand).padding(horizontal = 24.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            StoreLogo(vm, 40.dp)
            Text(vm.settings.storeName, color = p.onBrand, fontSize = 22.sp, fontWeight = FontWeight.SemiBold, maxLines = 1,
                overflow = TextOverflow.Ellipsis)
            Box(Modifier.width(1.dp).height(24.dp).background(p.onBrand.copy(alpha = 0.35f)))
            Text(vm.settings.kioskName, color = p.onBrand.copy(alpha = 0.85f), fontSize = 17.sp, maxLines = 1)
            if (vm.settings.demoMode) Tag(S.DemoBadge.t(), color = p.ink, background = p.warnSoft)
            vm.seasonGreeting?.let { Text(it, color = p.onBrand, fontSize = 18.sp, fontWeight = FontWeight.Medium, maxLines = 1) }
            if (vm.cashierMode && vm.settings.on(Opt.TrainingMode)) Tag("SZKOLENIE", color = p.ink, background = p.warnSoft)
            Spacer(Modifier.weight(1f))
            trailing()
            Text(date, color = p.onBrand.copy(alpha = 0.85f), fontSize = 16.sp, style = TextStyle(fontFeatureSettings = TABULAR))
            Text(clock, color = p.onBrand, fontSize = 24.sp, fontWeight = FontWeight.SemiBold, style = TextStyle(fontFeatureSettings = TABULAR))
        }
        p.stripe?.let { Box(Modifier.fillMaxWidth().height(5.dp).background(it)) }
    }
}

@Composable
private fun StartPanel(vm: KasaViewModel, modifier: Modifier) {
    val p = K.p
    Panel(
        modifier.fillMaxWidth().clickable(interactionSource = remember { MutableInteractionSource() }, indication = null, onClick = vm::start),
        padding = androidx.compose.foundation.layout.PaddingValues(32.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(24.dp)) {
            Box(Modifier.size(96.dp).clip(RoundedCornerShape(K.radius)).background(p.brandSoft), contentAlignment = Alignment.Center) {
                KIcon(Ic.scanLine, size = 56.dp, tint = if (p.highContrast) p.brand else p.brandDark)
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(S.ScoWelcomeTitle.t(), fontSize = 30.sp, fontWeight = FontWeight.SemiBold, lineHeight = 36.sp)
                Text(S.WelcomeLead.t(), fontSize = 18.sp, color = p.ink2)
            }
        }
        Spacer(Modifier.weight(1f))
        KButton(S.Start.t(), vm::start, Modifier.fillMaxWidth(), height = 76.dp, fontSize = 24.sp, icon = Ic.cart)
    }
}

/** Pole „Wyszukaj po nazwie lub wprowadź kod”. */
@Composable
fun SearchField(onClick: () -> Unit, modifier: Modifier = Modifier) {
    val p = K.p
    Row(
        modifier.fillMaxWidth().height(60.dp).clip(RoundedCornerShape(K.radius)).background(p.panel)
            .border(1.dp, p.lineStrong, RoundedCornerShape(K.radius)).clickable(onClick = onClick).padding(horizontal = 18.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        KIcon(Ic.search, size = 24.dp, tint = p.ink2)
        Text(S.ScoSearchBar.t(), fontSize = 18.sp, color = p.ink2, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

@Composable
private fun WelcomeActions(vm: KasaViewModel) {
    val s = vm.settings
    val items = buildList<Triple<ImageVector, String, () -> Unit>> {
        if (!s.kidsMode) add(Triple(Ic.loyalty, S.HaveCard.t(), vm::openLoyalty))
        add(Triple(Ic.recycle, S.ReturnBottles.t()) { vm.start(); vm.selectTab(ShopTab.Deposit) })
        if (s.on(Opt.PriceCheck)) add(Triple(Ic.tag, S.PriceCheck.t()) { vm.openCheck(CheckMode.Price) })
        if (!s.kidsMode) add(Triple(Ic.gift, S.GiftCheck.t()) { vm.openCheck(CheckMode.GiftCard) })
        add(Triple(Ic.circleHelp, S.HowItWorks.t(), vm::openTutorial))
        if (s.queueEnabled) add(Triple(Ic.ticket, S.TakeTicket.t(), vm::takeTicket))
    }
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        items.chunked(3).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                row.forEach { (icon, label, action) ->
                    KButton(label, action, Modifier.weight(1f), kind = BtnKind.Secondary, icon = icon, height = 64.dp, fontSize = 16.sp, center = false)
                }
                repeat(3 - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

/** Gazetka: promocje i ceny z kartą, zmieniane co kilka sekund. */
@Composable
private fun PromoBoard(vm: KasaViewModel, now: Long, modifier: Modifier) {
    val p = K.p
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
                promo.validTo?.let { end ->
                    val days = ((pl.mostudio.kasa.data.Dates.parseDay(end) ?: now) - pl.mostudio.kasa.data.Dates.startOfDay(now)) / 86_400_000L
                    if (days in 0..3) add(if (days == 0L) "ostatni dzień" else "jeszcze $days dni")
                }
            }.joinToString(" · ")
            list += Deal(first, promo.name, promo.describe, null, note)
        }
        products.filter { it.loyaltyPrice != null && !it.withdrawn }.forEach { pr ->
            list += Deal(pr, pr.name, formatPrice(pr.loyaltyPrice!!) + if (pr.isWeighed) "/kg" else "", formatPrice(pr.price), withCard)
        }
        list
    }
    Panel(modifier, padding = androidx.compose.foundation.layout.PaddingValues(0.dp)) {
        Row(Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 14.dp), verticalAlignment = Alignment.CenterVertically) {
            KIcon(Ic.badgePercent, size = 24.dp, tint = p.sale)
            Spacer(Modifier.width(10.dp))
            Text(S.PromosTitle.t(), fontSize = 20.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
            if (deals.isNotEmpty()) Text("${deals.size}", color = p.ink3, fontSize = 15.sp)
        }
        HLine()
        if (deals.isEmpty()) return@Panel
        var index by remember { mutableIntStateOf(0) }
        LaunchedEffect(deals.size) {
            while (true) {
                delay(5000)
                index = (index + 1) % deals.size
            }
        }
        val current = deals[index % deals.size]
        AnimatedContent(targetState = current, transitionSpec = { fadeIn() togetherWith fadeOut() }, label = "deal",
            modifier = Modifier.weight(1f).fillMaxWidth()) { deal ->
            Column(
                Modifier.fillMaxSize().padding(24.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(10.dp, Alignment.CenterVertically),
            ) {
                if (deal.product != null) ProductPicture(deal.product, 132.dp)
                Text(deal.title, fontSize = 24.sp, fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center, maxLines = 2,
                    overflow = TextOverflow.Ellipsis)
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    deal.oldPrice?.let {
                        Text(it, fontSize = 20.sp, color = p.ink3, textDecoration = TextDecoration.LineThrough)
                    }
                    Text(
                        deal.big,
                        fontSize = 40.sp,
                        fontWeight = FontWeight.Bold,
                        color = androidx.compose.ui.graphics.Color.White,
                        style = TextStyle(fontFeatureSettings = TABULAR),
                        modifier = Modifier.clip(RoundedCornerShape(K.radiusSmall)).background(p.sale).padding(horizontal = 16.dp, vertical = 2.dp),
                    )
                }
                if (deal.note.isNotBlank()) Text(deal.note, color = p.ink2, fontSize = 16.sp, textAlign = TextAlign.Center)
            }
        }
        Row(Modifier.fillMaxWidth().padding(bottom = 14.dp), horizontalArrangement = Arrangement.Center) {
            deals.indices.forEach { i ->
                val on = i == index % deals.size
                Box(Modifier.padding(3.dp).size(width = if (on) 18.dp else 8.dp, height = 4.dp).clip(RoundedCornerShape(2.dp))
                    .background(if (on) p.brand else p.line))
            }
        }
    }
}

/** Pasek ogłoszeń z panelu (każda linia to osobne ogłoszenie). */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun Ticker(vm: KasaViewModel) {
    val text = vm.settings.text(Opt.Ticker).lines().map { it.trim() }.filter { it.isNotEmpty() }
    if (text.isEmpty()) return
    val p = K.p
    Row(
        Modifier.fillMaxWidth().height(40.dp).background(p.ink).padding(horizontal = 16.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        KIcon(Ic.megaphone, size = 20.dp, tint = p.panel)
        Text(
            text.joinToString("      ·      "),
            color = p.panel,
            fontSize = 17.sp,
            maxLines = 1,
            modifier = Modifier.weight(1f).basicMarquee(iterations = Int.MAX_VALUE, velocity = 60.dp),
        )
    }
}

/** Dolny pasek kasy: Pomoc, Język, Dostępność (i na zakupach: Karta, Butelki, Anuluj) oraz waga. */
@Composable
fun BottomBar(vm: KasaViewModel, welcome: Boolean = false, onCancel: () -> Unit = {}) {
    val p = K.p
    Row(
        Modifier.fillMaxWidth().background(p.bar).border(width = 1.dp, color = p.line).padding(horizontal = 16.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        ToolButton(Ic.help, S.ScoHelp.t(), { vm.requestStaff(StaffAction.Help) })
        LanguageButton(vm)
        ToolButton(Ic.accessibility, S.A11yTitle.t(), vm::openAccessibility, selected = vm.largeText || vm.highContrast || vm.lowMode || vm.slowVoice)
        if (!welcome) {
            ToolButton(Ic.loyalty, S.ScoCard.t(), {
                if (vm.loyaltyActive) vm.selectTab(ShopTab.MyCard) else vm.openLoyalty()
            }, selected = vm.tab == ShopTab.MyCard)
            ToolButton(Ic.recycle, S.ScoBottles.t(), { vm.selectTab(ShopTab.Deposit) }, selected = vm.tab == ShopTab.Deposit)
            ToolButton(Ic.close, S.ScoCancel.t(), onCancel, danger = true)
            Spacer(Modifier.weight(1f))
        } else {
            Text(
                when {
                    vm.panelError != null -> vm.panelError!!
                    vm.panelAddress != null -> "Panel sklepu: " + vm.panelAddress + if (vm.panelsConnected > 0) " · połączono: ${vm.panelsConnected}" else ""
                    else -> "Panel sklepu: połącz tablet z Wi-Fi"
                },
                color = p.ink3, fontSize = 14.sp, textAlign = TextAlign.Center, maxLines = 1, overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f),
            )
        }
        ScaleDisplay()
    }
}
