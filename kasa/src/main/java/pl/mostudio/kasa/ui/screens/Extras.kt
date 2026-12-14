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
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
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
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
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
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext
import pl.mostudio.kasa.data.KidsTaskKind
import pl.mostudio.kasa.data.KidsTasks
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.describe
import pl.mostudio.kasa.ui.i18n.LocalLang
import pl.mostudio.kasa.ui.i18n.S
import pl.mostudio.kasa.ui.i18n.t
import pl.mostudio.kasa.ui.theme.Amber
import pl.mostudio.kasa.ui.theme.OkGreen

// ------------------------------------------------------------------ Własny sklep: logo i nazwa

/** Logo sklepu: zdjęcie wgrane w panelu albo emoji. */
@Composable
fun StoreLogo(vm: KasaViewModel, size: Dp) {
    val version = vm.logoVersion
    val bitmap by produceState<ImageBitmap?>(null, version) {
        value = if (version == 0) null else withContext(Dispatchers.IO) {
            runCatching { BitmapFactory.decodeFile(vm.shop.logoFile.path)?.asImageBitmap() }.getOrNull()
        }
    }
    val b = bitmap
    if (b != null) {
        Image(b, contentDescription = vm.settings.storeName, contentScale = ContentScale.Crop,
            modifier = Modifier.size(size).clip(RoundedCornerShape(size / 5)))
    } else {
        Text(vm.settings.storeLogo, fontSize = (size.value * 0.75f).sp)
    }
}

@Composable
fun StoreBadge(vm: KasaViewModel, color: Color, style: TextStyle) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        StoreLogo(vm, 34.dp)
        Text(vm.settings.storeName, color = color, style = style, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

// ------------------------------------------------------------------ Tryb dla dzieci

@Composable
fun KidsWelcome(vm: KasaViewModel) {
    val lang = LocalLang.current
    val task = vm.shop.kids.task
    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text("🧸", fontSize = 70.sp)
        Text(S.KidsTitle.t(), style = MaterialTheme.typography.displayMedium, color = Color.White, textAlign = TextAlign.Center)
        if (task != null) {
            Surface(shape = RoundedCornerShape(24.dp), color = Color.White, modifier = Modifier.widthIn(max = 560.dp)) {
                Column(Modifier.padding(20.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text("🎯 " + S.KidsYourTask.t(), style = MaterialTheme.typography.titleLarge, color = MaterialTheme.colorScheme.primary)
                    Text(task.describe(lang), style = MaterialTheme.typography.headlineSmall, textAlign = TextAlign.Center)
                    TextButton(onClick = vm::kidsNewTask) { Text(S.KidsNewTask.t()) }
                }
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(S.KidsWallet.t(formatPrice(vm.shop.kids.wallet)), color = Color.White, style = MaterialTheme.typography.titleLarge,
                modifier = Modifier
                    .background(Color.White.copy(alpha = 0.18f), RoundedCornerShape(50))
                    .padding(horizontal = 16.dp, vertical = 8.dp))
            OutlinedButton(onClick = vm::openAlbum, border = BorderStroke(2.dp, Color.White),
                colors = ButtonDefaults.outlinedButtonColors(contentColor = Color.White)) {
                Text(S.KidsAlbum.t(vm.shop.kids.stickers.map { it.emoji }.toSet().size))
            }
        }
    }
}

/** Pasek zadania na ekranie zakupów: treść i postęp. */
@Composable
fun KidsTaskBar(vm: KasaViewModel) {
    val task = vm.shop.kids.task ?: return
    val p = vm.kidsProgress ?: return
    val lang = LocalLang.current
    Surface(
        shape = RoundedCornerShape(16.dp),
        color = if (p.done) OkGreen.copy(alpha = 0.15f) else Amber.copy(alpha = 0.18f),
        border = BorderStroke(2.dp, if (p.done) OkGreen else Amber),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(Modifier.padding(horizontal = 14.dp, vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text("🎯 " + task.describe(lang), style = MaterialTheme.typography.titleMedium, maxLines = 2, overflow = TextOverflow.Ellipsis)
            if (p.done) {
                Text(S.KidsDone.t(), color = OkGreen, style = MaterialTheme.typography.titleMedium)
            } else {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    LinearProgressIndicator(
                        progress = { if (p.target == 0) 0f else (p.current.toFloat() / p.target).coerceIn(0f, 1f) },
                        modifier = Modifier.weight(1f).height(10.dp).clip(RoundedCornerShape(5.dp)),
                    )
                    Text(
                        if (task.kind == KidsTaskKind.Range) S.KidsProgressAmount.t(formatPrice(p.current))
                        else S.KidsProgressItems.t(p.current, p.target),
                        style = MaterialTheme.typography.titleMedium,
                    )
                }
            }
        }
    }
}

@Composable
fun AlbumDialog(vm: KasaViewModel) {
    val owned = vm.shop.kids.stickers.groupingBy { it.emoji }.eachCount()
    Dialog(onDismissRequest = vm::closeAlbum, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Surface(shape = RoundedCornerShape(28.dp), modifier = Modifier.widthIn(max = 760.dp).padding(24.dp)) {
            Column(Modifier.padding(24.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("📒 " + S.KidsAlbumTitle.t(), style = MaterialTheme.typography.headlineMedium)
                Text(S.KidsCollected.t(owned.size, KidsTasks.STICKERS.size), style = MaterialTheme.typography.titleMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant)
                if (owned.isEmpty()) Text(S.KidsAlbumEmpty.t(), textAlign = TextAlign.Center, style = MaterialTheme.typography.titleMedium)
                LazyVerticalGrid(GridCells.Fixed(6), modifier = Modifier.height(380.dp), horizontalArrangement = Arrangement.spacedBy(10.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    items(KidsTasks.STICKERS) { e ->
                        val n = owned[e] ?: 0
                        Surface(shape = RoundedCornerShape(16.dp), color = if (n > 0) Color(0xFFFFF8E1) else MaterialTheme.colorScheme.surfaceVariant,
                            border = BorderStroke(2.dp, if (n > 0) Amber else Color.Transparent)) {
                            Box(Modifier.size(90.dp), contentAlignment = Alignment.Center) {
                                Text(if (n > 0) e else "❔", fontSize = 44.sp, modifier = Modifier.alpha(if (n > 0) 1f else 0.35f))
                                if (n > 1) Text("×$n", style = MaterialTheme.typography.labelLarge, modifier = Modifier.align(Alignment.BottomEnd).padding(6.dp))
                            }
                        }
                    }
                }
                Button(onClick = vm::closeAlbum, modifier = Modifier.height(54.dp).width(240.dp)) { Text(S.TutClose.t()) }
            }
        }
    }
}

// ------------------------------------------------------------------ Kasa ekspresowa

@Composable
fun ExpressBanner(vm: KasaViewModel) {
    val limit = vm.settings.expressLimit
    if (limit <= 0) return
    val full = vm.expressCount >= limit
    Row(
        Modifier
            .fillMaxWidth()
            .background(if (full) Color(0xFFFFCDD2) else Color(0xFFFFF3C4), RoundedCornerShape(12.dp))
            .padding(horizontal = 14.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(S.ExpressBanner.t(limit), style = MaterialTheme.typography.titleMedium, modifier = Modifier.weight(1f))
        Text("${vm.expressCount} / $limit", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Black)
    }
}

// ------------------------------------------------------------------ Numerki

@Composable
fun NowServingCard(vm: KasaViewModel, modifier: Modifier = Modifier) {
    if (!vm.settings.queueEnabled) return
    val last = vm.shop.queue.lastCalled?.takeIf { vm.shop.queue.day == pl.mostudio.kasa.data.Dates.dayKey(System.currentTimeMillis()) }
    Surface(shape = RoundedCornerShape(20.dp), color = Color.White.copy(alpha = 0.15f), modifier = modifier) {
        Column(Modifier.padding(14.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(S.NowServing.t(), color = Color.White, style = MaterialTheme.typography.titleMedium)
            Text(last?.let { vm.ticketLabel(it) } ?: "—", color = Color.White, fontSize = 40.sp, fontWeight = FontWeight.Black)
            last?.let { Text("➜ ${it.counter}", color = Color.White.copy(alpha = 0.85f), style = MaterialTheme.typography.titleMedium) }
        }
    }
}

@Composable
fun TicketDialog(vm: KasaViewModel) {
    val t = vm.ticket ?: return
    Dialog(onDismissRequest = vm::closeTicket) {
        Surface(shape = RoundedCornerShape(28.dp), color = Color.White) {
            Column(Modifier.padding(32.dp).width(380.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("🎫 " + S.TicketTitle.t(), style = MaterialTheme.typography.headlineSmall)
                Text(vm.ticketLabel(t), fontSize = 86.sp, fontWeight = FontWeight.Black, color = MaterialTheme.colorScheme.primary)
                Text(S.TicketAhead.t(vm.shop.queue.ahead(t.number)), style = MaterialTheme.typography.titleLarge)
                Text(S.TicketWatch.t(), textAlign = TextAlign.Center, style = MaterialTheme.typography.bodyLarge)
                Button(onClick = vm::closeTicket, modifier = Modifier.fillMaxWidth().height(56.dp)) { Text("OK") }
            }
        }
    }
}

/** Duży napis, gdy obsługa wzywa numerek z panelu. */
@Composable
fun CalledTicketOverlay(vm: KasaViewModel) {
    val t = vm.calledTicket ?: return
    val pulse by rememberInfiniteTransition(label = "call").animateFloat(
        0.94f, 1.06f, infiniteRepeatable(tween(600), RepeatMode.Reverse), label = "s")
    if (vm.screen != pl.mostudio.kasa.ui.Screen.Welcome) {
        // W trakcie zakupów nie zasłaniamy ekranu klientowi — tylko pasek u góry
        Box(Modifier.fillMaxWidth().padding(top = 8.dp), contentAlignment = Alignment.TopCenter) {
            Text(
                "🔔 " + S.NowServing.t() + ": " + vm.ticketLabel(t) + "  ➜ " + t.counter,
                color = Color.White, style = MaterialTheme.typography.titleLarge,
                modifier = Modifier
                    .background(MaterialTheme.colorScheme.primary, RoundedCornerShape(50))
                    .padding(horizontal = 22.dp, vertical = 8.dp),
            )
        }
        return
    }
    Box(
        Modifier
            .fillMaxSize()
            .background(Color.Black.copy(alpha = 0.55f))
            .clickable(remember { MutableInteractionSource() }, null) {},
        contentAlignment = Alignment.Center,
    ) {
        Surface(shape = RoundedCornerShape(32.dp), color = MaterialTheme.colorScheme.primary, modifier = Modifier.scale(pulse)) {
            Column(Modifier.padding(horizontal = 56.dp, vertical = 32.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                Text("🔔 " + S.NowServing.t(), color = Color.White, style = MaterialTheme.typography.headlineSmall)
                Text(vm.ticketLabel(t), color = Color.White, fontSize = 120.sp, fontWeight = FontWeight.Black)
                Text("➜  ${t.counter}", color = Color.White, fontSize = 40.sp, fontWeight = FontWeight.Bold)
            }
        }
    }
}

// ------------------------------------------------------------------ Skanuj i kupuj

@Composable
fun ScanAndGoCard(vm: KasaViewModel, modifier: Modifier = Modifier) {
    val address = vm.panelAddress
    if (!vm.settings.mobileEnabled || address == null) return
    Surface(shape = RoundedCornerShape(20.dp), color = Color.White, modifier = modifier) {
        Row(Modifier.padding(12.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            QrImage("$address/m", Modifier.size(108.dp))
            Column(Modifier.weight(1f)) {
                Text(S.MobileTitle.t(), style = MaterialTheme.typography.titleMedium)
                Text(S.MobileHint.t(), style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
    }
}

// ------------------------------------------------------------------ Samouczek

@Composable
fun TutorialOverlay(vm: KasaViewModel) {
    val step = vm.tutorialStep ?: return
    val last = KasaViewModel.TUTORIAL_STEPS.lastIndex
    LaunchedEffect(step) {
        delay(if (step == last) 15_000 else 8_000)
        if (step == last) vm.closeTutorial() else vm.showTutorialStep(step + 1)
    }
    val (title, body) = KasaViewModel.TUTORIAL_STEPS[step]
    Box(
        Modifier
            .fillMaxSize()
            .background(Color.Black.copy(alpha = 0.6f))
            .clickable(remember { MutableInteractionSource() }, null) {},
        contentAlignment = Alignment.Center,
    ) {
        Surface(shape = RoundedCornerShape(32.dp), color = Color.White, modifier = Modifier.widthIn(max = 720.dp).padding(24.dp)) {
            Column(Modifier.padding(28.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(14.dp)) {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Text("${step + 1} / ${last + 1}", style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    Spacer(Modifier.weight(1f))
                    TextButton(onClick = { vm.closeTutorial() }) { Text("✕ " + S.TutClose.t()) }
                }
                Box(
                    Modifier
                        .fillMaxWidth()
                        .height(230.dp)
                        .background(MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.5f), RoundedCornerShape(24.dp)),
                    contentAlignment = Alignment.Center,
                ) {
                    when (step) {
                        0 -> ScanScene()
                        1 -> ProduceScene()
                        2 -> BagScene()
                        3 -> PayScene()
                        else -> ReceiptScene()
                    }
                }
                Text(title.t(), style = MaterialTheme.typography.headlineMedium, textAlign = TextAlign.Center)
                Text(body.t(), style = MaterialTheme.typography.titleMedium, textAlign = TextAlign.Center,
                    color = MaterialTheme.colorScheme.onSurfaceVariant)
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    (0..last).forEach { i ->
                        Box(Modifier.size(if (i == step) 14.dp else 10.dp).background(
                            if (i == step) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outlineVariant, CircleShape))
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    OutlinedButton(onClick = { vm.showTutorialStep(step - 1) }, enabled = step > 0, modifier = Modifier.height(56.dp).width(180.dp)) {
                        Text(S.TutBack.t())
                    }
                    if (step < last) {
                        Button(onClick = { vm.showTutorialStep(step + 1) }, modifier = Modifier.height(56.dp).width(220.dp)) { Text(S.TutNext.t()) }
                    } else {
                        Button(onClick = { vm.closeTutorial(startShopping = true) }, modifier = Modifier.height(56.dp).width(260.dp)) { Text(S.TutStart.t()) }
                    }
                }
            }
        }
    }
}

@Composable
private fun ScanScene() {
    val t = rememberInfiniteTransition(label = "scan")
    val x by t.animateFloat(-150f, 30f, infiniteRepeatable(tween(1600, easing = FastOutSlowInEasing), RepeatMode.Restart), label = "x")
    val flash by t.animateFloat(0f, 1f, infiniteRepeatable(keyframes {
        durationMillis = 1600
        0f at 0; 0f at 1150; 1f at 1250; 0f at 1600
    }), label = "flash")
    Box(contentAlignment = Alignment.Center) {
        Text("📷", fontSize = 90.sp, modifier = Modifier.graphicsLayer { translationX = 110f })
        Box(Modifier.size(width = 8.dp, height = 140.dp).graphicsLayer { translationX = 40f }.background(Color.Red.copy(alpha = 0.25f + 0.75f * flash)))
        Text("🥛", fontSize = 80.sp, modifier = Modifier.graphicsLayer { translationX = x * 1.6f })
        Text("BIP!", fontSize = 30.sp, fontWeight = FontWeight.Black, color = OkGreen,
            modifier = Modifier.graphicsLayer { translationY = -150f; alpha = flash; scaleX = 0.8f + flash * 0.4f; scaleY = scaleX })
    }
}

@Composable
private fun ProduceScene() {
    val t = rememberInfiniteTransition(label = "produce")
    val drop by t.animateFloat(0f, 1f, infiniteRepeatable(tween(2200, easing = LinearEasing), RepeatMode.Restart), label = "d")
    val y = if (drop < 0.4f) -220f + drop / 0.4f * 220f else 0f
    val grams = if (drop < 0.4f) 0 else (482 * ((drop - 0.4f) / 0.3f).coerceAtMost(1f)).toInt()
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Text("🍎", fontSize = 70.sp, modifier = Modifier.graphicsLayer { translationY = y })
        Text("⚖️", fontSize = 80.sp)
        Text("0,%03d kg".format(grams), fontSize = 28.sp, fontWeight = FontWeight.Bold,
            modifier = Modifier.background(Color(0xFF263238), RoundedCornerShape(8.dp)).padding(horizontal = 12.dp, vertical = 2.dp),
            color = Color(0xFF76FF03))
    }
}

@Composable
private fun BagScene() {
    val t = rememberInfiniteTransition(label = "bag")
    val p by t.animateFloat(0f, 3f, infiniteRepeatable(tween(3000, easing = LinearEasing), RepeatMode.Restart), label = "p")
    val items = listOf("🥛", "🍞", "🧀")
    Box(contentAlignment = Alignment.BottomCenter, modifier = Modifier.size(260.dp, 220.dp)) {
        items.forEachIndexed { i, e ->
            val local = (p - i).coerceIn(0f, 1f)
            Text(e, fontSize = 54.sp, modifier = Modifier.graphicsLayer {
                translationY = -200f + local * 150f
                translationX = (i - 1) * 40f
                alpha = if (p >= i && local < 1f) 1f else 0f
            })
        }
        Text("🛍️", fontSize = 96.sp)
    }
}

@Composable
private fun PayScene() {
    val t = rememberInfiniteTransition(label = "pay")
    val p by t.animateFloat(0f, 1f, infiniteRepeatable(tween(2400, easing = FastOutSlowInEasing), RepeatMode.Restart), label = "p")
    Box(contentAlignment = Alignment.Center, modifier = Modifier.size(320.dp, 220.dp)) {
        Text("📟", fontSize = 96.sp, modifier = Modifier.graphicsLayer { translationX = 70f })
        Text("💳", fontSize = 64.sp, modifier = Modifier.graphicsLayer {
            translationX = -150f + (p.coerceAtMost(0.5f) / 0.5f) * 180f
            rotationZ = -12f
        })
        Text("✅", fontSize = 54.sp, modifier = Modifier.graphicsLayer {
            translationX = 70f; translationY = -110f; alpha = if (p > 0.6f) 1f else 0f
        })
    }
}

@Composable
private fun ReceiptScene() {
    val t = rememberInfiniteTransition(label = "receipt")
    val p by t.animateFloat(0f, 1f, infiniteRepeatable(tween(2400, easing = FastOutSlowInEasing), RepeatMode.Restart), label = "p")
    Row(horizontalArrangement = Arrangement.spacedBy(30.dp), verticalAlignment = Alignment.CenterVertically) {
        Box(contentAlignment = Alignment.TopCenter, modifier = Modifier.size(140.dp, 200.dp)) {
            Text("🧾", fontSize = 90.sp, modifier = Modifier.graphicsLayer { translationY = 120f - p * 110f })
            Box(Modifier.fillMaxWidth().height(24.dp).background(Color(0xFF455A64), RoundedCornerShape(6.dp)))
        }
        Text("📱", fontSize = 80.sp, modifier = Modifier.rotate(-8f + p * 16f))
    }
}
