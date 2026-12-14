package pl.mostudio.kasa.ui.screens

import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import android.content.Context
import android.content.Intent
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
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import pl.mostudio.kasa.data.ReceiptContent
import pl.mostudio.kasa.data.ReceiptPdf
import pl.mostudio.kasa.data.ReceiptRow
import pl.mostudio.kasa.data.SaleRecord
import pl.mostudio.kasa.data.formatDuration
import androidx.compose.ui.draw.scale
import androidx.compose.runtime.getValue
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.i18n.S
import pl.mostudio.kasa.ui.i18n.t
import pl.mostudio.kasa.ui.theme.OkGreen
import java.io.File

@Composable
fun FinishedScreen(vm: KasaViewModel) {
    val sale = vm.completed ?: return
    val context = LocalContext.current
    val url = vm.receiptUrl(sale)
    Row(
        Modifier
            .fillMaxSize()
            .padding(24.dp),
        horizontalArrangement = Arrangement.spacedBy(28.dp),
    ) {
        Column(
            Modifier
                .weight(1f)
                .fillMaxHeight()
                .verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(12.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text("🎉", fontSize = 60.sp)
            Text(S.Thanks.t(), style = MaterialTheme.typography.headlineLarge, textAlign = TextAlign.Center)
            Text(S.TakeItems.t(), style = MaterialTheme.typography.titleLarge, textAlign = TextAlign.Center)
            if (sale.kids) KidsResult(vm, sale)
            if (sale.change > 0) {
                Text(S.CashChangeTitle.t(formatPrice(sale.change)), style = MaterialTheme.typography.headlineSmall, color = OkGreen)
            }
            if (sale.discount > 0) {
                Text(S.SavedToday.t(formatPrice(sale.discount)), style = MaterialTheme.typography.headlineSmall, color = OkGreen)
            }
            if (sale.loyalty && sale.pointsBalance != null) {
                Text(S.PointsEarned.t(sale.pointsEarned, sale.pointsBalance), style = MaterialTheme.typography.titleLarge)
            }
            if (sale.donation > 0) {
                Text(S.DonationThanks.t(formatPrice(sale.donation), sale.charity), style = MaterialTheme.typography.titleMedium,
                    textAlign = TextAlign.Center)
            }
            Text(S.ShoppingTime.t(formatDuration(sale.durationMs)), color = MaterialTheme.colorScheme.onSurfaceVariant)

            // Ocena zakupów
            Surface(shape = RoundedCornerShape(20.dp), color = MaterialTheme.colorScheme.surface, shadowElevation = 2.dp) {
                Column(Modifier.padding(14.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                    val rating = vm.rating
                    Text(if (rating == null) S.RateTitle.t() else S.RateThanks.t(), style = MaterialTheme.typography.titleLarge)
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.padding(top = 8.dp)) {
                        listOf("😠", "😕", "😐", "🙂", "😍").forEachIndexed { i, face ->
                            val selected = rating == i + 1
                            Box(
                                Modifier
                                    .size(60.dp)
                                    .clip(CircleShape)
                                    .clickable(enabled = rating == null) { vm.rate(i + 1) },
                                contentAlignment = Alignment.Center,
                            ) {
                                Surface(
                                    shape = CircleShape,
                                    color = if (selected) MaterialTheme.colorScheme.primaryContainer else Color.Transparent,
                                    modifier = Modifier.fillMaxSize(),
                                ) {}
                                Text(face, fontSize = if (selected) 40.sp else 34.sp)
                            }
                        }
                    }
                }
            }

            // E-paragon: kod QR do pobrania PDF telefonem (ta sama sieć Wi-Fi) albo udostępnienie
            Surface(shape = RoundedCornerShape(20.dp), color = MaterialTheme.colorScheme.surface, shadowElevation = 2.dp) {
                Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                    if (url != null) QrImage(url, Modifier.size(130.dp))
                    Column(Modifier.width(240.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Text(S.EReceipt.t(), style = MaterialTheme.typography.titleLarge)
                        Text(if (url != null) S.EReceiptScan.t() else S.EReceiptNoWifi.t(), style = MaterialTheme.typography.bodyMedium)
                        OutlinedButton(onClick = { shareReceipt(context, sale, vm.receiptFile(sale)) }) { Text(S.SharePdf.t()) }
                    }
                }
            }

            vm.completedVoucher?.let { v ->
                Surface(shape = RoundedCornerShape(20.dp), color = Color(0xFFE8F5E9)) {
                    Column(Modifier.padding(16.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                        Text(S.RemainderVoucher.t(v.number, formatPrice(v.amount)), style = MaterialTheme.typography.titleMedium)
                        BarcodeImage(v.code, Modifier.width(320.dp).height(90.dp).padding(top = 8.dp))
                        Text(S.RemainderHint.t(), style = MaterialTheme.typography.bodyMedium)
                    }
                }
            }

            Button(onClick = vm::resetAll, modifier = Modifier.width(300.dp).height(64.dp)) { Text(S.Finish.t(), fontSize = 22.sp) }
            Text(S.NewTransactionIn.t(vm.secondsToReset), color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        Box(
            Modifier
                .width(400.dp)
                .fillMaxHeight(),
            contentAlignment = Alignment.TopCenter,
        ) {
            ReceiptView(ReceiptContent.forSale(sale))
        }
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

/** Podgląd paragonu na ekranie — ta sama treść co w PDF. */
@Composable
fun ReceiptView(rows: List<ReceiptRow>) {
    Surface(
        shape = RoundedCornerShape(8.dp),
        color = Color(0xFFFFFEF8),
        shadowElevation = 6.dp,
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(
            Modifier
                .verticalScroll(rememberScrollState())
                .padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(1.dp),
        ) {
            rows.forEach { r ->
                val weight = if (r.bold) FontWeight.Bold else FontWeight.Normal
                val size = if (r.big) 17.sp else 13.sp
                if (r.center) {
                    Text(r.left, fontFamily = FontFamily.Monospace, fontSize = size, fontWeight = weight,
                        textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
                } else {
                    Row(Modifier.fillMaxWidth()) {
                        Text(r.left, fontFamily = FontFamily.Monospace, fontSize = size, fontWeight = weight, modifier = Modifier.weight(1f))
                        if (r.right.isNotEmpty()) Text(r.right, fontFamily = FontFamily.Monospace, fontSize = size, fontWeight = weight)
                    }
                }
            }
        }
    }
}

/** Tryb dla dzieci: naklejka za wykonane zadanie (podskakuje) albo zachęta do kolejnej próby. */
@Composable
private fun KidsResult(vm: KasaViewModel, sale: SaleRecord) {
    val bounce by rememberInfiniteTransition(label = "sticker").animateFloat(
        initialValue = 0.85f, targetValue = 1.15f,
        animationSpec = infiniteRepeatable(tween(500), RepeatMode.Reverse),
        label = "bounce",
    )
    Surface(
        shape = RoundedCornerShape(24.dp),
        color = if (sale.kidsTaskDone) Color(0xFFFFF8E1) else MaterialTheme.colorScheme.surfaceVariant,
    ) {
        Column(Modifier.padding(18.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
            if (sale.kidsTaskDone) {
                Text(S.KidsWellDone.t(), style = MaterialTheme.typography.headlineSmall, color = OkGreen)
                Text(S.KidsNewSticker.t(), style = MaterialTheme.typography.titleMedium)
                Text(sale.sticker, fontSize = 96.sp, modifier = Modifier.scale(bounce))
            } else {
                Text("💪 " + S.KidsTryAgain.t(), style = MaterialTheme.typography.titleLarge, textAlign = TextAlign.Center)
            }
            Text(S.KidsWallet.t(formatPrice(vm.shop.kids.wallet)), style = MaterialTheme.typography.titleMedium)
            OutlinedButton(onClick = vm::openAlbum) { Text(S.KidsAlbum.t(vm.shop.kids.stickers.map { it.emoji }.toSet().size)) }
        }
    }
}
