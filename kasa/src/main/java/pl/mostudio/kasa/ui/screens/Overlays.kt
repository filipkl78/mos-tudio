package pl.mostudio.kasa.ui.screens

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import pl.mostudio.kasa.data.Opt
import pl.mostudio.kasa.data.OpeningHours
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.data.text
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.StaffAction
import pl.mostudio.kasa.ui.i18n.S
import pl.mostudio.kasa.ui.i18n.t
import pl.mostudio.kasa.ui.icons.Ic
import pl.mostudio.kasa.ui.theme.K
import pl.mostudio.kasa.ui.theme.TABULAR

/** Blokada transakcji: zakupy wstrzymane, dopóki pracownik nie odblokuje kasy (PIN albo panel). */
@Composable
fun LockOverlay(vm: KasaViewModel) {
    val p = K.p
    Box(
        Modifier.fillMaxSize().background(Color(0xE6101418)).clickable(remember { MutableInteractionSource() }, null) {},
        contentAlignment = Alignment.Center,
    ) {
        Column(
            Modifier.width(640.dp).clip(RoundedCornerShape(8.dp)).background(p.panel).padding(36.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                Box(Modifier.size(64.dp).clip(RoundedCornerShape(K.radius)).background(p.warnSoft), contentAlignment = Alignment.Center) {
                    KIcon(if (vm.lockReasonKey == S.LockRandomCheck) Ic.search else Ic.pause, size = 36.dp, tint = p.warn)
                }
                Text(S.LockTitle.t(), fontSize = 32.sp, fontWeight = FontWeight.SemiBold)
            }
            Text(vm.lockReasonKey?.t() ?: vm.lockReason, fontSize = 22.sp, color = p.warn, fontWeight = FontWeight.Medium)
            Text(S.LockWait.t(), fontSize = 19.sp, color = p.ink2)
            KButton(S.LockUnlock.t(), { vm.requestStaff(StaffAction.Unlock) }, Modifier.fillMaxWidth(), kind = BtnKind.Dark, icon = Ic.key, height = 64.dp)
        }
    }
}

/** Tryb awarii: kasa informuje, że jest nieczynna. */
@Composable
fun OutOfOrderScreen(vm: KasaViewModel) {
    BlockedScreen(
        vm,
        icon = Ic.construction,
        title = S.OutTitle.t(),
        lead = vm.settings.outOfOrderMessage.ifBlank { S.OutSorry.t() },
        body = S.OutOther.t(),
        onStaff = { vm.requestStaff(StaffAction.EndOutOfOrder) },
    )
}

/** Poza godzinami otwarcia: „Sklep zamknięty, zapraszamy jutro 7:00”. Obsługa może otworzyć kasę PIN-em. */
@Composable
fun ClosedScreen(vm: KasaViewModel) {
    val hours = vm.settings.text(Opt.OpeningHours)
    BlockedScreen(
        vm,
        icon = Ic.clock,
        title = S.ClosedTitle.t(),
        lead = vm.nextOpening?.let { S.ClosedNext.t(it) } ?: "",
        body = if (hours.isNotBlank() && OpeningHours.parse(hours) != null) S.ClosedHours.t() + ": " + hours else "",
        onStaff = { vm.requestStaff(StaffAction.Help) },
    )
}

@Composable
private fun BlockedScreen(vm: KasaViewModel, icon: androidx.compose.ui.graphics.vector.ImageVector, title: String, lead: String, body: String, onStaff: () -> Unit) {
    val p = K.p
    Column(Modifier.fillMaxSize().background(p.bg)) {
        BrandHeader(vm)
        Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
            Column(Modifier.width(720.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                Box(Modifier.size(88.dp).clip(RoundedCornerShape(K.radius)).background(p.field), contentAlignment = Alignment.Center) {
                    KIcon(icon, size = 52.dp, tint = p.ink2)
                }
                Text(title, fontSize = 44.sp, fontWeight = FontWeight.SemiBold)
                if (lead.isNotBlank()) Text(lead, fontSize = 24.sp, color = p.brand, fontWeight = FontWeight.Medium)
                if (body.isNotBlank()) Text(body, fontSize = 19.sp, color = p.ink2)
            }
        }
        Row(Modifier.fillMaxWidth().padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
            LanguageSwitch(vm)
            Spacer(Modifier.weight(1f))
            KButton("Obsługa", onStaff, kind = BtnKind.Ghost, icon = Ic.key, height = 48.dp, fontSize = 15.sp)
        }
    }
}

/** Wygaszacz z promocjami po kilku minutach bez klienta — dotknięcie wraca do ekranu startowego. */
@Composable
fun ScreensaverOverlay(vm: KasaViewModel) {
    val p = K.p
    val now = System.currentTimeMillis()
    val promos = remember(vm.shop.promotions.all.toList(), vm.shop.products.all.toList()) {
        val products = vm.shop.products.all
        vm.shop.promotions.all.filter { it.isRunning(now) }.map { promo ->
            val product = promo.productCodes.firstNotNullOfOrNull { c -> products.firstOrNull { it.code == c } }
                ?: products.firstOrNull { promo.category.isNotBlank() && it.category == promo.category }
            Triple(product, promo.name, promo.describe)
        } + products.filter { it.loyaltyPrice != null && !it.withdrawn }.map { Triple(it, it.name, formatPrice(it.loyaltyPrice!!)) }
    }
    var index by remember { mutableIntStateOf(0) }
    LaunchedEffect(promos.size) {
        while (promos.isNotEmpty()) {
            delay(6000)
            index = (index + 1) % promos.size
        }
    }
    Box(Modifier.fillMaxSize().background(p.brand).clickable(remember { MutableInteractionSource() }, null) { vm.activity() }) {
        Column(Modifier.fillMaxSize().padding(48.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                StoreLogo(vm, 56.dp)
                Text(vm.settings.storeName, color = p.onBrand, fontSize = 34.sp, fontWeight = FontWeight.SemiBold)
            }
            Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                if (promos.isNotEmpty()) {
                    AnimatedContent(promos[index % promos.size], transitionSpec = { fadeIn() togetherWith fadeOut() }, label = "saver") { (product, name, big) ->
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(40.dp)) {
                            if (product != null) Box(Modifier.clip(RoundedCornerShape(12.dp)).background(p.panel).padding(28.dp)) {
                                ProductPicture(product, 200.dp, background = false)
                            }
                            Column(verticalArrangement = Arrangement.spacedBy(14.dp), modifier = Modifier.width(560.dp)) {
                                Text(name, color = p.onBrand, fontSize = 40.sp, fontWeight = FontWeight.SemiBold, lineHeight = 46.sp)
                                Text(big, color = Color.White, fontSize = 64.sp, fontWeight = FontWeight.Bold, style = TextStyle(fontFeatureSettings = TABULAR),
                                    modifier = Modifier.clip(RoundedCornerShape(K.radiusSmall)).background(p.sale).padding(horizontal = 20.dp))
                            }
                        }
                    }
                }
            }
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                KIcon(Ic.scanLine, size = 32.dp, tint = p.onBrand)
                Text(S.Screensaver.t(), color = p.onBrand, fontSize = 26.sp, fontWeight = FontWeight.Medium)
            }
        }
    }
}

/** Komunikat z panelu (np. „Zapraszamy do kasy 2”) — pasek u góry ekranu. */
@Composable
fun PanelMessageBanner(vm: KasaViewModel) {
    val text = vm.panelMessage ?: return
    val p = K.p
    Box(Modifier.fillMaxWidth().padding(top = 72.dp, start = 24.dp, end = 24.dp), contentAlignment = Alignment.TopCenter) {
        Row(
            Modifier.clip(RoundedCornerShape(K.radius)).background(p.info).padding(horizontal = 24.dp, vertical = 14.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            KIcon(Ic.megaphone, size = 26.dp, tint = Color.White)
            Text(text, color = Color.White, fontSize = 22.sp, fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Start)
        }
    }
}

/** Tryb czyszczenia: ekran ciemny, dotyk nic nie robi, po czasie wraca sam. */
@Composable
fun CleaningOverlay(vm: KasaViewModel) {
    var left by remember { mutableIntStateOf(((vm.cleaningUntil - System.currentTimeMillis()) / 1000).toInt().coerceAtLeast(0)) }
    LaunchedEffect(vm.cleaningUntil) {
        while (true) {
            left = ((vm.cleaningUntil - System.currentTimeMillis() + 999) / 1000).toInt()
            if (left <= 0) { vm.endCleaning(); break }
            delay(250)
        }
    }
    Box(
        Modifier.fillMaxSize().background(androidx.compose.ui.graphics.Color(0xFF101418))
            .clickable(remember { MutableInteractionSource() }, null) { },
        contentAlignment = Alignment.Center,
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Text(S.Cleaning.t(), color = androidx.compose.ui.graphics.Color.White, fontSize = 40.sp, fontWeight = FontWeight.SemiBold)
            Text(S.CleaningLeft.t(left), color = androidx.compose.ui.graphics.Color(0xFFB8C0C8), fontSize = 24.sp)
        }
    }
}
