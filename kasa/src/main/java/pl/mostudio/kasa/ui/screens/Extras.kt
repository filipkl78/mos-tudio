package pl.mostudio.kasa.ui.screens

import android.graphics.BitmapFactory
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.keyframes
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext
import pl.mostudio.kasa.data.Dates
import pl.mostudio.kasa.data.KidsTaskKind
import pl.mostudio.kasa.data.KidsTasks
import pl.mostudio.kasa.data.Opt
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.data.on
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.Screen
import pl.mostudio.kasa.ui.describe
import pl.mostudio.kasa.ui.i18n.LocalLang
import pl.mostudio.kasa.ui.i18n.S
import pl.mostudio.kasa.ui.i18n.t
import pl.mostudio.kasa.ui.icons.Ic
import pl.mostudio.kasa.ui.theme.K
import pl.mostudio.kasa.ui.theme.TABULAR

// ------------------------------------------------------------------ Własny sklep: logo i nazwa

/** Logo sklepu: obrazek wgrany w panelu albo inicjały sklepu (bez emoji). */
@Composable
fun StoreLogo(vm: KasaViewModel, size: Dp) {
    val p = K.p
    val version = vm.logoVersion
    val bitmap by produceState<ImageBitmap?>(null, version) {
        value = if (version == 0) null else withContext(Dispatchers.IO) {
            runCatching { BitmapFactory.decodeFile(vm.shop.logoFile.path)?.asImageBitmap() }.getOrNull()
        }
    }
    val b = bitmap
    if (b != null) {
        Image(b, contentDescription = vm.settings.storeName, contentScale = ContentScale.Crop,
            modifier = Modifier.size(size).clip(RoundedCornerShape(K.radius)))
    } else {
        val initials = vm.settings.storeName.split(' ').filter { it.isNotBlank() }.take(2).joinToString("") { it.first().uppercase() }
        Box(Modifier.size(size).clip(RoundedCornerShape(K.radius)).background(p.onBrand), contentAlignment = Alignment.Center) {
            Text(initials, color = p.brand, fontSize = (size.value * 0.42f).sp, fontWeight = FontWeight.Bold)
        }
    }
}

// ------------------------------------------------------------------ Tryb dla dzieci

@Composable
fun KidsWelcome(vm: KasaViewModel, modifier: Modifier = Modifier) {
    val p = K.p
    val lang = LocalLang.current
    val task = vm.shop.kids.task
    Panel(modifier.fillMaxWidth(), padding = PaddingValues(28.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
            Pictogram("toy", 56.dp, tint = p.brand)
            Text(S.KidsTitle.t(), fontSize = 32.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
            Text(S.KidsWallet.t(formatPrice(vm.shop.kids.wallet)), fontSize = 18.sp, fontWeight = FontWeight.Medium)
        }
        if (task != null) {
            Spacer(Modifier.height(16.dp))
            Panel(color = p.brandSoft, border = p.brandSoft, padding = PaddingValues(18.dp)) {
                Text(S.KidsYourTask.t(), fontSize = 16.sp, color = if (p.highContrast) p.brand else p.brandDark)
                Text(task.describe(lang), fontSize = 24.sp, fontWeight = FontWeight.SemiBold)
            }
        }
        Spacer(Modifier.weight(1f))
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            KButton(S.Start.t(), vm::start, Modifier.weight(1.4f), height = 72.dp, fontSize = 24.sp, icon = Ic.cart)
            KButton(S.KidsNewTask.t(), vm::kidsNewTask, Modifier.weight(1f), kind = BtnKind.Secondary, icon = Ic.refresh, height = 72.dp, fontSize = 16.sp)
            KButton(S.KidsAlbum.t(vm.shop.kids.stickers.map { it.emoji }.toSet().size), vm::openAlbum, Modifier.weight(1f), kind = BtnKind.Secondary,
                icon = Ic.sticker, height = 72.dp, fontSize = 16.sp)
        }
        if (vm.settings.on(Opt.KidsGames)) {
            Spacer(Modifier.height(12.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                KButton(S.GameChange.t(), { vm.openKidsGame(0) }, Modifier.weight(1f), kind = BtnKind.Soft, icon = Ic.coins, height = 56.dp, fontSize = 16.sp)
                KButton(S.GameSum.t(), { vm.openKidsGame(1) }, Modifier.weight(1f), kind = BtnKind.Soft, icon = Ic.calculator, height = 56.dp, fontSize = 16.sp)
                KButton(S.GameCheaper.t(), { vm.openKidsGame(2) }, Modifier.weight(1f), kind = BtnKind.Soft, icon = Ic.scale, height = 56.dp, fontSize = 16.sp)
            }
        }
    }
}

/** Pasek zadania na ekranie zakupów: treść i postęp. */
@Composable
fun KidsTaskBar(vm: KasaViewModel) {
    val task = vm.shop.kids.task ?: return
    val pr = vm.kidsProgress ?: return
    val p = K.p
    val lang = LocalLang.current
    Panel(padding = PaddingValues(horizontal = 16.dp, vertical = 10.dp), border = if (pr.done) p.ok else p.warn,
        color = if (pr.done) p.okSoft else p.warnSoft) {
        Text(task.describe(lang), fontSize = 17.sp, fontWeight = FontWeight.Medium, maxLines = 2, overflow = TextOverflow.Ellipsis)
        Spacer(Modifier.height(6.dp))
        if (pr.done) {
            Text(S.KidsDone.t(), color = p.ok, fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
        } else {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Bar(if (pr.target == 0) 0f else pr.current.toFloat() / pr.target, Modifier.weight(1f), color = p.warn, height = 10.dp)
                Text(if (task.kind == KidsTaskKind.Range) S.KidsProgressAmount.t(formatPrice(pr.current)) else S.KidsProgressItems.t(pr.current, pr.target),
                    fontSize = 16.sp, fontWeight = FontWeight.Medium)
            }
        }
    }
}

@Composable
fun AlbumDialog(vm: KasaViewModel) {
    val p = K.p
    val owned = vm.shop.kids.stickers.groupingBy { it.emoji }.eachCount()
    KDialog(S.KidsAlbumTitle.t(), vm::closeAlbum, width = 760.dp, icon = Ic.sticker, scroll = false) {
        Text(S.KidsCollected.t(owned.size, KidsTasks.STICKERS.size), fontSize = 16.sp, color = p.ink2)
        if (owned.isEmpty()) Text(S.KidsAlbumEmpty.t(), fontSize = 17.sp)
        LazyVerticalGrid(GridCells.Fixed(6), modifier = Modifier.height(400.dp), horizontalArrangement = Arrangement.spacedBy(10.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)) {
            items(KidsTasks.STICKERS) { e ->
                val n = owned[e] ?: 0
                Box(
                    Modifier.size(90.dp).clip(RoundedCornerShape(K.radius)).background(if (n > 0) p.warnSoft else p.field)
                        .border(1.dp, if (n > 0) p.warn else p.line, RoundedCornerShape(K.radius)),
                    contentAlignment = Alignment.Center,
                ) {
                    if (n > 0) Text(e, fontSize = 44.sp) else KIcon(Ic.square, size = 36.dp, tint = p.line)
                    if (n > 1) Text("×$n", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.align(Alignment.BottomEnd).padding(6.dp))
                }
            }
        }
    }
}

// ------------------------------------------------------------------ Kasa ekspresowa

@Composable
fun ExpressBanner(vm: KasaViewModel) {
    val limit = vm.settings.expressLimit
    if (limit <= 0) return
    val p = K.p
    val full = vm.expressCount >= limit
    Panel(padding = PaddingValues(horizontal = 16.dp, vertical = 10.dp), border = if (full) p.sale else p.warn, color = if (full) p.saleSoft else p.warnSoft) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            KIcon(Ic.zap, size = 22.dp, tint = if (full) p.sale else p.warn)
            Text(S.ExpressBanner.t(limit), fontSize = 17.sp, fontWeight = FontWeight.Medium, modifier = Modifier.weight(1f))
            Text("${vm.expressCount} / $limit", fontSize = 20.sp, fontWeight = FontWeight.SemiBold, style = TextStyle(fontFeatureSettings = TABULAR))
        }
    }
}

// ------------------------------------------------------------------ Numerki

@Composable
fun NowServingCard(vm: KasaViewModel, modifier: Modifier = Modifier) {
    if (!vm.settings.queueEnabled) return
    val p = K.p
    val last = vm.shop.queue.lastCalled?.takeIf { vm.shop.queue.day == Dates.dayKey(System.currentTimeMillis()) }
    Panel(modifier, padding = PaddingValues(16.dp)) {
        Text(S.NowServing.t(), fontSize = 15.sp, color = p.ink2)
        Text(last?.let { vm.ticketLabel(it) } ?: "—", fontSize = 40.sp, fontWeight = FontWeight.Bold)
        last?.let {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                KIcon(Ic.arrowRight, size = 18.dp, tint = p.ink2)
                Text("${it.counter}", fontSize = 18.sp, color = p.ink2)
            }
        }
    }
}

@Composable
fun TicketDialog(vm: KasaViewModel) {
    val t = vm.ticket ?: return
    val p = K.p
    KDialog(S.TicketTitle.t(), vm::closeTicket, width = 440.dp, icon = Ic.ticket, actions = {
        KButton("OK", vm::closeTicket, Modifier.weight(1f))
    }) {
        Text(vm.ticketLabel(t), fontSize = 88.sp, fontWeight = FontWeight.Bold, color = p.brand, modifier = Modifier.fillMaxWidth(), textAlign = TextAlign.Center)
        Text(S.TicketAhead.t(vm.shop.queue.ahead(t.number)), fontSize = 20.sp, fontWeight = FontWeight.Medium)
        Text(S.TicketWatch.t(), fontSize = 17.sp, color = p.ink2)
    }
}

/** Wezwanie numerka z panelu: na ekranie startowym duża plansza, w trakcie zakupów tylko pasek u góry. */
@Composable
fun CalledTicketOverlay(vm: KasaViewModel) {
    val t = vm.calledTicket ?: return
    val p = K.p
    val pulse by rememberInfiniteTransition(label = "call").animateFloat(0.97f, 1.03f, infiniteRepeatable(tween(600), RepeatMode.Reverse), label = "s")
    if (vm.screen != Screen.Welcome) {
        Box(Modifier.fillMaxWidth().padding(top = 72.dp), contentAlignment = Alignment.TopCenter) {
            Row(
                Modifier.clip(RoundedCornerShape(K.radius)).background(p.ink).padding(horizontal = 22.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                KIcon(Ic.bell, size = 22.dp, tint = p.panel)
                Text(S.NowServing.t() + ": " + vm.ticketLabel(t) + "  →  " + t.counter, color = p.panel, fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
            }
        }
        return
    }
    Box(
        Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.55f)).clickable(remember { MutableInteractionSource() }, null) {},
        contentAlignment = Alignment.Center,
    ) {
        Column(
            Modifier.scale(pulse).clip(RoundedCornerShape(8.dp)).background(p.brand).padding(horizontal = 64.dp, vertical = 36.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text(S.NowServing.t(), color = p.onBrand, fontSize = 26.sp, fontWeight = FontWeight.Medium)
            Text(vm.ticketLabel(t), color = p.onBrand, fontSize = 120.sp, fontWeight = FontWeight.Bold)
            Text("→  ${t.counter}", color = p.onBrand, fontSize = 40.sp, fontWeight = FontWeight.SemiBold)
        }
    }
}

// ------------------------------------------------------------------ Skanuj i kupuj

@Composable
fun ScanAndGoCard(vm: KasaViewModel, modifier: Modifier = Modifier) {
    val address = vm.panelAddress
    if (!vm.settings.mobileEnabled || address == null) return
    val p = K.p
    Panel(modifier, padding = PaddingValues(14.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            QrImage("$address/m", Modifier.size(104.dp))
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    KIcon(Ic.phone, size = 20.dp, tint = p.brand)
                    Text(S.MobileTitle.t(), fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
                }
                Text(S.MobileHint.t(), fontSize = 14.sp, color = p.ink2)
            }
        }
    }
}

// ------------------------------------------------------------------ Samouczek

@Composable
fun TutorialOverlay(vm: KasaViewModel) {
    val step = vm.tutorialStep ?: return
    val p = K.p
    val last = KasaViewModel.TUTORIAL_STEPS.lastIndex
    LaunchedEffect(step) {
        delay(if (step == last) 15_000 else 8_000)
        if (step == last) vm.closeTutorial() else vm.showTutorialStep(step + 1)
    }
    val (title, body) = KasaViewModel.TUTORIAL_STEPS[step]
    KDialog(S.HowItWorks.t() + "  ·  ${step + 1} / ${last + 1}", { vm.closeTutorial() }, width = 720.dp, icon = Ic.circleHelp, scroll = false, actions = {
        KButton(S.TutBack.t(), { vm.showTutorialStep(step - 1) }, Modifier.weight(1f), kind = BtnKind.Secondary, enabled = step > 0)
        if (step < last) KButton(S.TutNext.t(), { vm.showTutorialStep(step + 1) }, Modifier.weight(1f))
        else KButton(S.TutStart.t(), { vm.closeTutorial(startShopping = true) }, Modifier.weight(1f))
    }) {
        Box(Modifier.fillMaxWidth().height(220.dp).clip(RoundedCornerShape(K.radius)).background(p.field), contentAlignment = Alignment.Center) {
            when (step) {
                0 -> ScanScene()
                1 -> ProduceScene()
                2 -> BagScene()
                3 -> PayScene()
                else -> ReceiptScene()
            }
        }
        Text(title.t(), fontSize = 26.sp, fontWeight = FontWeight.SemiBold)
        Text(body.t(), fontSize = 18.sp, color = p.ink2)
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            (0..last).forEach { i ->
                Box(Modifier.size(width = if (i == step) 24.dp else 10.dp, height = 4.dp).clip(RoundedCornerShape(2.dp))
                    .background(if (i == step) p.brand else p.line))
            }
        }
    }
}

@Composable
private fun SceneIcon(icon: androidx.compose.ui.graphics.vector.ImageVector, size: Dp, modifier: Modifier = Modifier, tint: Color = K.p.ink) =
    KIcon(icon, modifier, size = size, tint = tint)

@Composable
private fun ScanScene() {
    val p = K.p
    val t = rememberInfiniteTransition(label = "scan")
    val x by t.animateFloat(-150f, 30f, infiniteRepeatable(tween(1600, easing = FastOutSlowInEasing), RepeatMode.Restart), label = "x")
    val flash by t.animateFloat(0f, 1f, infiniteRepeatable(keyframes {
        durationMillis = 1600
        0f at 0; 0f at 1150; 1f at 1250; 0f at 1600
    }), label = "flash")
    Box(contentAlignment = Alignment.Center) {
        SceneIcon(Ic.scanLine, 96.dp, Modifier.graphicsLayer { translationX = 120f }, tint = p.ink2)
        Box(Modifier.size(width = 4.dp, height = 140.dp).graphicsLayer { translationX = 40f }.background(p.sale.copy(alpha = 0.25f + 0.75f * flash)))
        Pictogram("milk", 84.dp, tint = p.brand, modifier = Modifier.graphicsLayer { translationX = x * 1.6f })
        KIcon(Ic.checkCircle, Modifier.graphicsLayer { translationY = -130f; alpha = flash }, size = 40.dp, tint = p.ok)
    }
}

@Composable
private fun ProduceScene() {
    val p = K.p
    val t = rememberInfiniteTransition(label = "produce")
    val drop by t.animateFloat(0f, 1f, infiniteRepeatable(tween(2200, easing = LinearEasing), RepeatMode.Restart), label = "d")
    val y = if (drop < 0.4f) -200f + drop / 0.4f * 200f else 0f
    val grams = if (drop < 0.4f) 0 else (482 * ((drop - 0.4f) / 0.3f).coerceAtMost(1f)).toInt()
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Pictogram("apple", 64.dp, tint = p.brand, modifier = Modifier.graphicsLayer { translationY = y })
        SceneIcon(Ic.scale, 72.dp, tint = p.ink2)
        Text("0,%03d kg".format(grams), fontSize = 24.sp, fontWeight = FontWeight.SemiBold, color = Color(0xFFB8F5C8),
            modifier = Modifier.clip(RoundedCornerShape(4.dp)).background(Color(0xFF1C2127)).padding(horizontal = 12.dp, vertical = 2.dp))
    }
}

@Composable
private fun BagScene() {
    val p = K.p
    val t = rememberInfiniteTransition(label = "bag")
    val pr by t.animateFloat(0f, 3f, infiniteRepeatable(tween(3000, easing = LinearEasing), RepeatMode.Restart), label = "p")
    val items = listOf("milk", "bread", "cheese")
    Box(contentAlignment = Alignment.BottomCenter, modifier = Modifier.size(260.dp, 200.dp)) {
        items.forEachIndexed { i, key ->
            val local = (pr - i).coerceIn(0f, 1f)
            Pictogram(key, 48.dp, tint = p.brand, modifier = Modifier.graphicsLayer {
                translationY = -180f + local * 130f
                translationX = (i - 1) * 40f
                alpha = if (pr >= i && local < 1f) 1f else 0f
            })
        }
        Pictogram("reusableBag", 96.dp, tint = p.ink2)
    }
}

@Composable
private fun PayScene() {
    val p = K.p
    val t = rememberInfiniteTransition(label = "pay")
    val pr by t.animateFloat(0f, 1f, infiniteRepeatable(tween(2400, easing = FastOutSlowInEasing), RepeatMode.Restart), label = "p")
    Box(contentAlignment = Alignment.Center, modifier = Modifier.size(320.dp, 200.dp)) {
        SceneIcon(Ic.tablet, 96.dp, Modifier.graphicsLayer { translationX = 70f }, tint = p.ink2)
        SceneIcon(Ic.card, 64.dp, Modifier.graphicsLayer {
            translationX = -150f + (pr.coerceAtMost(0.5f) / 0.5f) * 170f
            rotationZ = -12f
        }, tint = p.brand)
        KIcon(Ic.checkCircle, Modifier.graphicsLayer { translationX = 70f; translationY = -100f; alpha = if (pr > 0.6f) 1f else 0f },
            size = 44.dp, tint = p.ok)
    }
}

@Composable
private fun ReceiptScene() {
    val p = K.p
    val t = rememberInfiniteTransition(label = "receipt")
    val pr by t.animateFloat(0f, 1f, infiniteRepeatable(tween(2400, easing = FastOutSlowInEasing), RepeatMode.Restart), label = "p")
    Row(horizontalArrangement = Arrangement.spacedBy(36.dp), verticalAlignment = Alignment.CenterVertically) {
        Box(contentAlignment = Alignment.TopCenter, modifier = Modifier.size(140.dp, 190.dp)) {
            SceneIcon(Ic.receipt, 84.dp, Modifier.graphicsLayer { translationY = 110f - pr * 100f }, tint = p.ink2)
            Box(Modifier.fillMaxWidth().height(20.dp).clip(RoundedCornerShape(4.dp)).background(p.ink2))
        }
        SceneIcon(Ic.qr, 76.dp, Modifier.alpha(0.4f + 0.6f * pr), tint = p.brand)
    }
}
