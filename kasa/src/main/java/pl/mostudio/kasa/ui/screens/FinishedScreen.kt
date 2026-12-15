package pl.mostudio.kasa.ui.screens

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.core.content.FileProvider
import android.content.Context
import android.content.Intent
import pl.mostudio.kasa.data.ReceiptContent
import pl.mostudio.kasa.data.ReceiptPdf
import pl.mostudio.kasa.data.ReceiptRow
import pl.mostudio.kasa.data.SaleRecord
import pl.mostudio.kasa.data.formatDuration
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.i18n.S
import pl.mostudio.kasa.ui.i18n.t
import pl.mostudio.kasa.ui.icons.Ic
import pl.mostudio.kasa.ui.theme.K
import pl.mostudio.kasa.ui.theme.PlexMono
import java.io.File

@Composable
fun FinishedScreen(vm: KasaViewModel) {
    val sale = vm.completed ?: return
    val p = K.p
    val context = LocalContext.current
    val url = vm.receiptUrl(sale)
    Column(Modifier.fillMaxSize().background(p.bg)) {
        BrandHeader(vm)
        Row(Modifier.weight(1f).fillMaxWidth().padding(24.dp), horizontalArrangement = Arrangement.spacedBy(24.dp)) {
            Column(Modifier.weight(1f).fillMaxHeight().verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(14.dp)) {
                Panel(padding = PaddingValues(24.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(18.dp)) {
                        Box(Modifier.size(64.dp).clip(CircleShape).background(p.okSoft), contentAlignment = Alignment.Center) {
                            KIcon(Ic.check, size = 36.dp, tint = p.ok)
                        }
                        Column(Modifier.weight(1f)) {
                            Text(S.Thanks.t(), fontSize = 30.sp, fontWeight = FontWeight.SemiBold)
                            Text(S.TakeItems.t(), fontSize = 18.sp, color = p.ink2)
                        }
                    }
                    Spacer(Modifier.height(14.dp))
                    HLine()
                    Spacer(Modifier.height(10.dp))
                    if (sale.change > 0) FinRow(Ic.banknote, S.CashChangeTitle.t(formatPrice(sale.change)), p.ok)
                    if (sale.discount > 0) FinRow(Ic.badgePercent, S.SavedToday.t(formatPrice(sale.discount)), p.ok)
                    if (sale.loyalty && sale.pointsBalance != null) FinRow(Ic.star, S.PointsEarned.t(sale.pointsEarned, sale.pointsBalance))
                    if (sale.donation > 0) FinRow(Ic.heart, S.DonationThanks.t(formatPrice(sale.donation), sale.charity))
                    if (sale.lottery.isNotBlank()) FinRow(Ic.ticket, S.LotteryTicket.t(sale.lottery))
                    FinRow(Ic.timer, S.ShoppingTime.t(formatDuration(sale.durationMs)), p.ink2)
                }
                if (sale.kids) KidsResult(vm, sale)
                vm.completedMilestone?.let { c ->
                    Panel(padding = PaddingValues(18.dp), border = p.ok) {
                        Text(S.MilestoneTitle.t(sale.number), fontSize = 21.sp, fontWeight = FontWeight.SemiBold, color = p.ok)
                        Text(S.MilestoneBody.t(c.percent), fontSize = 16.sp, modifier = Modifier.padding(top = 4.dp))
                        BarcodeImage(c.code, Modifier.fillMaxWidth().height(80.dp).padding(top = 8.dp))
                    }
                }
                val recipes = vm.recipesFor(sale.items.map { it.name })
                if (recipes.isNotEmpty()) {
                    Panel(padding = PaddingValues(18.dp)) {
                        Text(S.RecipeIdea.t(), fontSize = 15.sp, color = p.ink2)
                        recipes.forEach { (r, missing) ->
                            Text(if (missing == null) S.RecipeHave.t(r.emoji, r.name) else S.RecipeMissing.t(r.emoji, r.name, missing + "…"),
                                fontSize = 19.sp, fontWeight = FontWeight.Medium, modifier = Modifier.padding(top = 6.dp))
                        }
                    }
                }
                vm.completedChangeVoucher?.let { v ->
                    Panel(padding = PaddingValues(18.dp)) {
                        Text(S.ChangeVoucherTitle.t(formatPrice(v.amount)), fontSize = 19.sp, fontWeight = FontWeight.SemiBold)
                        BarcodeImage(v.code, Modifier.fillMaxWidth().height(80.dp).padding(top = 8.dp))
                        Text(S.RemainderHint.t(), fontSize = 14.sp, color = p.ink2)
                    }
                }
                if (vm.completedGiftCards.isNotEmpty()) {
                    Panel(padding = PaddingValues(18.dp)) {
                        Text(S.GiftCardsBought.t(), fontSize = 19.sp, fontWeight = FontWeight.SemiBold)
                        vm.completedGiftCards.forEach { g ->
                            Text(S.GiftCardRow.t(g.number) + " · " + formatPrice(g.initial), fontSize = 16.sp, modifier = Modifier.padding(top = 8.dp))
                            BarcodeImage(g.code, Modifier.fillMaxWidth().height(80.dp))
                        }
                    }
                }
                if (sale.scratchPrize.isNotBlank()) ScratchCard(vm, sale)
                RatingPanel(vm)
                if (sale.receiptChoice != "none") {
                    Panel(padding = PaddingValues(18.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                            if (url != null) QrImage(url, Modifier.size(128.dp))
                            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                Text(S.EReceipt.t(), fontSize = 19.sp, fontWeight = FontWeight.SemiBold)
                                Text(if (url != null) S.EReceiptScan.t() else S.EReceiptNoWifi.t(), fontSize = 15.sp, color = p.ink2)
                                KButton(S.SharePdf.t(), { shareReceipt(context, sale, vm.receiptFile(sale)) }, kind = BtnKind.Secondary,
                                    icon = Ic.share, height = 48.dp, fontSize = 15.sp)
                            }
                        }
                    }
                }
                vm.completedVoucher?.let { v ->
                    Panel(padding = PaddingValues(18.dp)) {
                        Text(S.RemainderVoucher.t(v.number, formatPrice(v.amount)), fontSize = 17.sp, fontWeight = FontWeight.Medium)
                        BarcodeImage(v.code, Modifier.fillMaxWidth().height(80.dp).padding(top = 8.dp))
                        Text(S.RemainderHint.t(), fontSize = 14.sp, color = p.ink2)
                    }
                }
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                    KButton(S.Finish.t(), vm::resetAll, Modifier.width(280.dp), height = 64.dp, fontSize = 20.sp)
                    Text(S.NewTransactionIn.t(vm.secondsToReset), color = p.ink2, fontSize = 16.sp)
                }
            }
            Box(Modifier.width(400.dp).fillMaxHeight(), contentAlignment = Alignment.TopCenter) {
                if (sale.receiptChoice == "none") {
                    Panel(Modifier.fillMaxWidth(), padding = PaddingValues(24.dp)) {
                        KIcon(Ic.leaf, size = 36.dp, tint = p.ok)
                        Spacer(Modifier.height(10.dp))
                        Text(S.NoReceiptThanks.t(), fontSize = 18.sp)
                    }
                } else {
                    ReceiptView(ReceiptContent.forSale(sale))
                }
            }
        }
    }
}

@Composable
private fun FinRow(icon: ImageVector, text: String, color: Color = K.p.ink) {
    Row(Modifier.padding(vertical = 4.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        KIcon(icon, size = 22.dp, tint = if (color == K.p.ink) K.p.ink2 else color)
        Text(text, fontSize = 18.sp, color = color)
    }
}

@Composable
private fun RatingPanel(vm: KasaViewModel) {
    val p = K.p
    val rating = vm.rating
    Panel(padding = PaddingValues(18.dp)) {
        Text(if (rating == null) S.RateTitle.t() else S.RateThanks.t(), fontSize = 19.sp, fontWeight = FontWeight.SemiBold)
        Spacer(Modifier.height(10.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            listOf(Ic.angry, Ic.frown, Ic.meh, Ic.smile, Ic.laugh).forEachIndexed { i, icon ->
                val selected = rating == i + 1
                Box(
                    Modifier.size(64.dp).clip(RoundedCornerShape(K.radius)).background(if (selected) p.brandSoft else p.field)
                        .border(1.dp, if (selected) p.brand else p.line, RoundedCornerShape(K.radius))
                        .clickable(enabled = rating == null) { vm.rate(i + 1) },
                    contentAlignment = Alignment.Center,
                ) { KIcon(icon, size = 34.dp, tint = if (selected) p.brand else p.ink2) }
            }
        }
    }
}

/** Zdrapka: srebrne pole znika pod palcem, pod spodem nagroda (kupon na następne zakupy). */
@Composable
private fun ScratchCard(vm: KasaViewModel, sale: SaleRecord) {
    val p = K.p
    val scratches = remember(sale.number) { mutableStateListOf<Offset>() }
    Panel(padding = PaddingValues(18.dp)) {
        Text(S.ScratchTitle.t(), fontSize = 19.sp, fontWeight = FontWeight.SemiBold)
        Text(S.ScratchHint.t(), fontSize = 14.sp, color = p.ink2)
        Spacer(Modifier.height(10.dp))
        Box(Modifier.fillMaxWidth().height(150.dp).clip(RoundedCornerShape(K.radius)).border(1.dp, p.line, RoundedCornerShape(K.radius))) {
            Column(Modifier.fillMaxSize().background(p.panel).padding(12.dp), horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center) {
                Text(if (sale.scratchCode != null) S.ScratchWin.t(sale.scratchPrize) else sale.scratchPrize, fontSize = 18.sp,
                    fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center)
                sale.scratchCode?.let { code ->
                    BarcodeImage(code, Modifier.fillMaxWidth().height(56.dp).padding(top = 6.dp))
                    Text(S.ScratchCode.t(), fontSize = 13.sp, color = p.ink2, textAlign = TextAlign.Center)
                }
            }
            if (!vm.scratched) {
                Canvas(
                    Modifier.fillMaxSize().pointerInput(sale.number) {
                        detectDragGestures(onDragStart = { scratches.add(it) }) { change, _ ->
                            scratches.add(change.position)
                            if (scratches.size > 60) vm.scratch()
                        }
                    }.graphicsLayer(compositingStrategy = CompositingStrategy.Offscreen),
                ) {
                    drawRect(Color(0xFFB9BEC5))
                    scratches.forEach { drawCircle(Color.Black, radius = 26.dp.toPx(), center = it, blendMode = BlendMode.Clear) }
                }
            }
        }
        if (!vm.scratched) KButton(S.ScratchTitle.t() + " — " + S.Confirm.t(), vm::scratch, kind = BtnKind.Ghost, height = 40.dp, fontSize = 14.sp)
    }
}

fun shareReceipt(context: Context, sale: SaleRecord, file: File) {
    runCatching {
        if (!file.exists()) ReceiptPdf.write(ReceiptContent.forSale(sale), file, barcode = "P${sale.number}")
        val uri = FileProvider.getUriForFile(context, context.packageName + ".files", file)
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "application/pdf"
            putExtra(Intent.EXTRA_STREAM, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        context.startActivity(Intent.createChooser(intent, "E-paragon"))
    }
}

/** Udostępnienie dowolnego PDF z katalogu paragonów (np. raport dobowy). */
fun sharePdf(context: Context, file: File, title: String) {
    runCatching {
        val uri = FileProvider.getUriForFile(context, context.packageName + ".files", file)
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "application/pdf"
            putExtra(Intent.EXTRA_STREAM, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        context.startActivity(Intent.createChooser(intent, title))
    }
}

/** Podgląd paragonu na ekranie — ta sama treść co w PDF (krój jak z drukarki paragonów). */
@Composable
fun ReceiptView(rows: List<ReceiptRow>) {
    val paper = Color(0xFFFFFDF7)
    val ink = Color(0xFF22252A)
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(2.dp)).background(paper).border(1.dp, Color(0xFFE4E1D8))
            .verticalScroll(rememberScrollState()).padding(horizontal = 20.dp, vertical = 22.dp),
        verticalArrangement = Arrangement.spacedBy(1.dp),
    ) {
        rows.forEach { r ->
            val weight = if (r.bold) FontWeight.SemiBold else FontWeight.Normal
            val size = if (r.big) 17.sp else 13.sp
            if (r.center) {
                Text(r.left, fontFamily = PlexMono, fontSize = size, fontWeight = weight, color = ink, textAlign = TextAlign.Center,
                    modifier = Modifier.fillMaxWidth())
            } else {
                Row(Modifier.fillMaxWidth()) {
                    Text(r.left, fontFamily = PlexMono, fontSize = size, fontWeight = weight, color = ink, modifier = Modifier.weight(1f))
                    if (r.right.isNotEmpty()) Text(r.right, fontFamily = PlexMono, fontSize = size, fontWeight = weight, color = ink)
                }
            }
        }
    }
}

/** Tryb dla dzieci: naklejka za wykonane zadanie (podskakuje) albo zachęta do kolejnej próby. */
@Composable
private fun KidsResult(vm: KasaViewModel, sale: SaleRecord) {
    val p = K.p
    val bounce by rememberInfiniteTransition(label = "sticker").animateFloat(
        initialValue = 0.9f, targetValue = 1.1f,
        animationSpec = infiniteRepeatable(tween(500), RepeatMode.Reverse),
        label = "bounce",
    )
    Panel(padding = PaddingValues(18.dp), border = if (sale.kidsTaskDone) p.ok else p.line) {
        if (sale.kidsTaskDone) {
            Text(S.KidsWellDone.t(), fontSize = 22.sp, fontWeight = FontWeight.SemiBold, color = p.ok)
            Text(S.KidsNewSticker.t(), fontSize = 16.sp)
            Text(sale.sticker, fontSize = 80.sp, modifier = Modifier.scale(bounce))
        } else {
            Text(S.KidsTryAgain.t(), fontSize = 19.sp)
        }
        Text(S.KidsWallet.t(formatPrice(vm.shop.kids.wallet)), fontSize = 16.sp, color = p.ink2)
        Spacer(Modifier.height(8.dp))
        Text(S.KidsJoke.t(), fontSize = 14.sp, color = p.ink2)
        Text(pl.mostudio.kasa.data.KidsJokes.forReceipt(sale.number), fontSize = 18.sp, fontWeight = FontWeight.Medium)
        Spacer(Modifier.height(8.dp))
        KButton(S.KidsAlbum.t(vm.shop.kids.stickers.map { it.emoji }.toSet().size), vm::openAlbum, kind = BtnKind.Secondary, icon = Ic.sticker,
            height = 48.dp, fontSize = 15.sp)
    }
}
