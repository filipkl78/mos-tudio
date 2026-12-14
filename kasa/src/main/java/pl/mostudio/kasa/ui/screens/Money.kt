package pl.mostudio.kasa.ui.screens

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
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
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import pl.mostudio.kasa.data.Denomination
import pl.mostudio.kasa.data.cashTotal
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.i18n.S
import pl.mostudio.kasa.ui.i18n.t
import pl.mostudio.kasa.ui.theme.OkGreen
import pl.mostudio.kasa.ui.theme.SaleRed

/** Kolory banknotów na niby (tylko kolor i nominał — bez wzorów prawdziwych banknotów). */
private fun noteColor(d: Denomination): Color = when (d) {
    Denomination.N10 -> Color(0xFF8D6E63)
    Denomination.N20 -> Color(0xFF7E57C2)
    Denomination.N50 -> Color(0xFF1E88E5)
    Denomination.N100 -> Color(0xFF43A047)
    Denomination.N200 -> Color(0xFFF9A825)
    else -> Color(0xFF6D4C41)
}

private val Copper = Color(0xFFC77B30)
private val Silver = Color(0xFFB0BEC5)
private val Gold = Color(0xFFE0B83A)

@Composable
fun Banknote(d: Denomination, modifier: Modifier = Modifier, onClick: (() -> Unit)? = null) {
    val base = noteColor(d)
    val ink = if (d == Denomination.N200) Color(0xFF3E2723) else Color.White
    Box(
        modifier
            .aspectRatio(2f)
            .clip(RoundedCornerShape(10.dp))
            .background(Brush.linearGradient(listOf(base, base.copy(alpha = 0.75f), base)))
            .border(2.dp, Color.White.copy(alpha = 0.6f), RoundedCornerShape(10.dp))
            .alpha(if (d.accepted) 1f else 0.45f)
            .let { if (onClick != null) it.clickable(onClick = onClick) else it }
            .padding(8.dp),
    ) {
        Text(d.label, color = ink, fontWeight = FontWeight.Black, fontSize = 26.sp, modifier = Modifier.align(Alignment.Center))
        Text(S.PretendMoney.t(), color = ink.copy(alpha = 0.8f), fontSize = 11.sp, fontWeight = FontWeight.Bold,
            modifier = Modifier.align(Alignment.TopStart))
        Box(
            Modifier
                .align(Alignment.CenterEnd)
                .size(26.dp)
                .clip(CircleShape)
                .border(2.dp, ink.copy(alpha = 0.5f), CircleShape)
        )
    }
}

@Composable
fun Coin(d: Denomination, size: Dp, onClick: (() -> Unit)? = null) {
    val (inner, ring) = when (d) {
        Denomination.C5 -> Gold to Silver
        Denomination.C2 -> Silver to Gold
        Denomination.C1, Denomination.C50, Denomination.C20, Denomination.C10 -> Silver to Silver
        else -> Copper to Copper
    }
    Box(
        Modifier
            .size(size)
            .clip(CircleShape)
            .background(ring)
            .let { if (onClick != null) it.clickable(onClick = onClick) else it }
            .padding(size * 0.1f)
            .clip(CircleShape)
            .background(Brush.radialGradient(listOf(inner.copy(alpha = 0.7f), inner))),
        contentAlignment = Alignment.Center,
    ) {
        Text(d.label.replace(" ", "\n"), fontWeight = FontWeight.Black, fontSize = (size.value * 0.22f).sp,
            lineHeight = (size.value * 0.22f).sp, textAlign = TextAlign.Center, color = Color(0xFF263238))
    }
}

private val NOTES = listOf(
    listOf(Denomination.N10, Denomination.N20, Denomination.N50),
    listOf(Denomination.N100, Denomination.N200, Denomination.N500),
)
private val COINS = listOf(
    listOf(Denomination.C5, Denomination.C2, Denomination.C1, Denomination.C50, Denomination.C20),
    listOf(Denomination.C10, Denomination.C5g, Denomination.C2g, Denomination.C1g),
)

/** Wrzucanie gotówki na niby: banknoty i monety do dotknięcia. */
@Composable
fun CashPad(vm: KasaViewModel) {
    val toPay = vm.totals.toPay
    val given = vm.cashInserted.cashTotal()
    Column(
        Modifier
            .widthIn(max = 760.dp)
            .verticalScroll(rememberScrollState()),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text(S.CashTitle.t(), style = MaterialTheme.typography.headlineLarge)
        Text(S.CashHint.t(), style = MaterialTheme.typography.bodyLarge, textAlign = TextAlign.Center,
            color = MaterialTheme.colorScheme.onSurfaceVariant)
        Row(horizontalArrangement = Arrangement.spacedBy(28.dp)) {
            Text(S.CashInserted.t(formatPrice(given)), style = MaterialTheme.typography.headlineSmall, color = OkGreen)
            Text(S.CashLeft.t(formatPrice((toPay - given).coerceAtLeast(0))), style = MaterialTheme.typography.headlineSmall)
        }
        vm.paymentNote?.let { Text(it, color = SaleRed, style = MaterialTheme.typography.titleMedium, textAlign = TextAlign.Center) }
        NOTES.forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp), modifier = Modifier.fillMaxWidth()) {
                row.forEach { d -> Banknote(d, Modifier.weight(1f)) { vm.insertCash(d) } }
            }
        }
        COINS.forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
                row.forEach { d -> Coin(d, if (d.value >= 100) 78.dp else 66.dp) { vm.insertCash(d) } }
            }
        }
        OutlinedButton(onClick = vm::cancelCash, modifier = Modifier.height(54.dp)) { Text(S.CashCancel.t()) }
    }
}

/** Reszta: banknoty i monety „wypadają” z kasy. */
@Composable
fun ChangeView(vm: KasaViewModel) {
    val change = vm.cashChange
    val amount = change.cashTotal()
    Column(
        Modifier.verticalScroll(rememberScrollState()),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(18.dp),
    ) {
        Text(if (amount > 0) "🪙" else "✅", fontSize = 80.sp)
        Text(
            if (amount > 0) S.CashChangeTitle.t(formatPrice(amount)) else S.CashExact.t(),
            style = MaterialTheme.typography.headlineLarge, color = OkGreen, textAlign = TextAlign.Center,
        )
        val pieces = change.entries.sortedByDescending { it.key.value }
        pieces.chunked(4).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(16.dp), verticalAlignment = Alignment.CenterVertically) {
                row.forEachIndexed { i, (d, n) ->
                    val drop = remember(d) { Animatable(-120f) }
                    LaunchedEffect(d) { drop.animateTo(0f, spring(dampingRatio = Spring.DampingRatioMediumBouncy, stiffness = Spring.StiffnessLow)) }
                    Column(
                        horizontalAlignment = Alignment.CenterHorizontally,
                        modifier = Modifier.graphicsLayer { translationY = drop.value * (1 + i * 0.3f) },
                    ) {
                        if (d.isNote) Banknote(d, Modifier.widthIn(max = 150.dp).fillMaxWidth()) else Coin(d, 70.dp)
                        Text("× $n", style = MaterialTheme.typography.titleLarge)
                    }
                }
            }
        }
        Surface(shape = RoundedCornerShape(16.dp), border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant)) {
            Text(S.CashInserted.t(formatPrice(vm.cashInserted.cashTotal())) + "   ·   " + S.ToPay.t() + " " + formatPrice(vm.totals.toPay),
                modifier = Modifier.padding(horizontal = 16.dp, vertical = 10.dp), style = MaterialTheme.typography.titleMedium)
        }
        Button(onClick = vm::takeChange, modifier = Modifier.height(62.dp).widthIn(min = 320.dp)) { Text(S.CashTookChange.t()) }
    }
}
