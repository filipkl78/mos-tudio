package pl.mostudio.kasa.ui.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import pl.mostudio.kasa.data.Catalog
import pl.mostudio.kasa.data.CompletedTransaction
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.theme.OkGreen
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

@Composable
fun FinishedScreen(vm: KasaViewModel) {
    val tx = vm.completed ?: return
    Row(Modifier.fillMaxSize().padding(32.dp), horizontalArrangement = Arrangement.spacedBy(32.dp)) {
        Column(
            Modifier
                .weight(1f)
                .fillMaxHeight(),
            verticalArrangement = Arrangement.spacedBy(16.dp, Alignment.CenterVertically),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text("🎉", fontSize = 96.sp)
            Text("Dziękujemy za zakupy!", style = MaterialTheme.typography.headlineLarge, textAlign = TextAlign.Center)
            Text("Pamiętaj, aby zabrać zakupy i paragon.", style = MaterialTheme.typography.titleLarge,
                textAlign = TextAlign.Center)
            if (tx.totals.discount > 0) {
                Text("Dziś zaoszczędziłeś ${formatPrice(tx.totals.discount)}",
                    style = MaterialTheme.typography.headlineSmall, color = OkGreen)
            }
            Button(onClick = vm::resetAll, modifier = Modifier.width(320.dp).height(72.dp)) {
                Text("Zakończ", fontSize = 22.sp)
            }
            Text("Nowa transakcja za ${vm.secondsToReset} s", color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        Box(Modifier.width(420.dp).fillMaxHeight(), contentAlignment = Alignment.Center) {
            ReceiptView(tx)
        }
    }
}

/** Podgląd paragonu. Celowo oznaczony jako niefiskalny — to aplikacja demonstracyjna. */
@Composable
private fun ReceiptView(tx: CompletedTransaction) {
    val date = SimpleDateFormat("dd.MM.yyyy  HH:mm", Locale.forLanguageTag("pl-PL")).format(Date(tx.timestamp))
    Surface(
        shape = RoundedCornerShape(8.dp),
        color = Color(0xFFFFFEF8),
        shadowElevation = 6.dp,
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(
            Modifier
                .verticalScroll(rememberScrollState())
                .padding(24.dp),
            verticalArrangement = Arrangement.spacedBy(2.dp),
        ) {
            Mono(Catalog.STORE_NAME, center = true, bold = true)
            Mono(Catalog.STORE_ADDRESS, center = true)
            Mono("")
            Mono("WYDRUK NIEFISKALNY", center = true, bold = true)
            Mono("(tryb demonstracyjny)", center = true)
            Mono("")
            Mono("$date   nr ${tx.number}")
            Mono("-".repeat(36))
            tx.lines.forEach { line ->
                Mono(line.product.name)
                Pair2(line.detail(), formatPrice(line.regularTotal) + " " + line.product.vat.letter)
                line.discounts(tx.loyalty).forEach { (label, amount) -> Pair2("  $label", formatPrice(-amount)) }
            }
            Mono("-".repeat(36))
            if (tx.totals.discount > 0) Pair2("Rabaty razem", formatPrice(-tx.totals.discount))
            tx.totals.vatByRate.forEach { (rate, v) ->
                Pair2("PTU ${rate.letter} ${rate.percent}%", formatPrice(v.second))
            }
            Pair2("SUMA PTU", formatPrice(tx.totals.vatByRate.values.sumOf { it.second }))
            Mono("")
            Pair2("SUMA PLN", formatPrice(tx.totals.toPay), bold = true)
            Pair2("Płatność: ${tx.method.label}", formatPrice(tx.totals.toPay))
            if (tx.loyalty) Mono("Karta stałego klienta: TAK")
            Mono("")
            Mono("Dziękujemy, zapraszamy ponownie!", center = true)
        }
    }
}

@Composable
private fun Mono(text: String, center: Boolean = false, bold: Boolean = false) {
    Text(
        text,
        fontFamily = FontFamily.Monospace,
        fontSize = 14.sp,
        fontWeight = if (bold) FontWeight.Bold else FontWeight.Normal,
        textAlign = if (center) TextAlign.Center else TextAlign.Start,
        modifier = Modifier.fillMaxWidth(),
    )
}

@Composable
private fun Pair2(left: String, right: String, bold: Boolean = false) {
    Row(Modifier.fillMaxWidth()) {
        Text(left, fontFamily = FontFamily.Monospace, fontSize = 14.sp, modifier = Modifier.weight(1f),
            fontWeight = if (bold) FontWeight.Bold else FontWeight.Normal)
        Text(right, fontFamily = FontFamily.Monospace, fontSize = 14.sp,
            fontWeight = if (bold) FontWeight.Bold else FontWeight.Normal)
    }
}

