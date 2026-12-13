package pl.mostudio.kasa.ui.screens

import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import pl.mostudio.kasa.data.PaymentMethod
import pl.mostudio.kasa.data.formatClock
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.PaymentState
import pl.mostudio.kasa.ui.theme.Amber
import pl.mostudio.kasa.ui.theme.OkGreen
import pl.mostudio.kasa.ui.theme.SaleRed

@Composable
fun PaymentScreen(vm: KasaViewModel) {
    Row(Modifier.fillMaxSize()) {
        Box(
            Modifier
                .weight(1.4f)
                .fillMaxHeight()
                .padding(28.dp),
            contentAlignment = Alignment.Center,
        ) {
            when (vm.paymentState) {
                PaymentState.ChooseMethod -> ChooseMethod(vm)
                PaymentState.WaitingForCard -> WaitingForCard(vm)
                PaymentState.EnterBlik -> BlikEntry(vm)
                PaymentState.Processing -> Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    CircularProgressIndicator(Modifier.size(90.dp), strokeWidth = 8.dp)
                    Text(vm.paymentMessage, style = MaterialTheme.typography.headlineSmall,
                        modifier = Modifier.padding(top = 24.dp), textAlign = TextAlign.Center)
                }
                PaymentState.Approved -> Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Text("✅", fontSize = 100.sp)
                    Text(
                        if (vm.paymentMethod == PaymentMethod.Demo) "Zatwierdzono bez płatności (demo)" else "Płatność zaakceptowana",
                        style = MaterialTheme.typography.headlineLarge, color = OkGreen, textAlign = TextAlign.Center,
                    )
                }
                PaymentState.Declined -> Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(16.dp),
                ) {
                    Text("❌", fontSize = 100.sp)
                    Text(vm.paymentMessage, style = MaterialTheme.typography.headlineSmall, color = SaleRed, textAlign = TextAlign.Center)
                    Button(onClick = vm::retryPayment, modifier = Modifier.height(62.dp).width(320.dp)) { Text("Spróbuj ponownie") }
                }
            }
        }

        // Podsumowanie po prawej
        val t = vm.totals
        val elapsed = rememberElapsedMs(vm.startedAt)
        Surface(
            color = MaterialTheme.colorScheme.surface,
            shadowElevation = 8.dp,
            modifier = Modifier
                .weight(1f)
                .fillMaxHeight(),
        ) {
            Column(
                Modifier
                    .padding(28.dp)
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text("Podsumowanie", style = MaterialTheme.typography.headlineSmall)
                Text("Produktów: ${vm.count}   ·   ⏱ ${formatClock(elapsed)}", style = MaterialTheme.typography.bodyLarge)
                if (t.discount > 0) Text("Oszczędzasz: ${formatPrice(t.discount)}", color = SaleRed, style = MaterialTheme.typography.titleMedium)
                if (t.deposits > 0) Text("Kaucja za opakowania: ${formatPrice(t.deposits)}", style = MaterialTheme.typography.titleMedium)
                if (t.voucherTotal > 0) Text("Bony kaucyjne: ${formatPrice(-t.voucherTotal)}", color = OkGreen, style = MaterialTheme.typography.titleMedium)
                if (vm.loyaltyActive) Text("💚 Karta klienta aktywna", style = MaterialTheme.typography.titleMedium)
                if (vm.settings.demoMode) Text("🧪 Tryb demonstracyjny", color = Amber, style = MaterialTheme.typography.titleMedium)
                Text("Do zapłaty", style = MaterialTheme.typography.titleLarge, modifier = Modifier.padding(top = 16.dp))
                Text(formatPrice(t.toPay), style = MaterialTheme.typography.displayMedium)
                val canGoBack = vm.paymentState in setOf(
                    PaymentState.ChooseMethod, PaymentState.EnterBlik, PaymentState.WaitingForCard, PaymentState.Declined,
                )
                OutlinedButton(
                    onClick = vm::backToShopping,
                    enabled = canGoBack,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(58.dp),
                ) { Text("← Wróć do skanowania") }
            }
        }
    }
}

@Composable
private fun ChooseMethod(vm: KasaViewModel) {
    val methods = PaymentMethod.entries.filter { it.selectable } +
        if (vm.settings.demoMode) listOf(PaymentMethod.Demo) else emptyList()
    BoxWithConstraints {
        val tile = ((maxWidth - 20.dp * (methods.size - 1)) / methods.size).coerceIn(140.dp, 210.dp)
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(22.dp)) {
            Text("Wybierz formę płatności", style = MaterialTheme.typography.headlineLarge, textAlign = TextAlign.Center)
            Row(horizontalArrangement = Arrangement.spacedBy(20.dp)) {
                methods.forEach { m ->
                    Surface(
                        shape = RoundedCornerShape(24.dp),
                        color = if (m == PaymentMethod.Demo) Amber.copy(alpha = 0.25f) else MaterialTheme.colorScheme.surface,
                        shadowElevation = 4.dp,
                        modifier = Modifier
                            .size(width = tile, height = tile * 0.95f)
                            .clickable { vm.choosePayment(m) },
                    ) {
                        Column(
                            Modifier
                                .fillMaxSize()
                                .padding(8.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.Center,
                        ) {
                            Text(m.emoji, fontSize = 56.sp)
                            Text(m.label, style = MaterialTheme.typography.titleLarge, textAlign = TextAlign.Center)
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun WaitingForCard(vm: KasaViewModel) {
    val pulse by rememberInfiniteTransition(label = "pulse").animateFloat(
        initialValue = 0.9f, targetValue = 1.12f,
        animationSpec = infiniteRepeatable(tween(700), RepeatMode.Reverse), label = "scale",
    )
    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Text(vm.paymentMethod?.emoji ?: "💳", fontSize = 100.sp, modifier = Modifier.scale(pulse))
        Text(
            if (vm.paymentMethod == PaymentMethod.Phone) "Zbliż telefon lub zegarek do terminala"
            else "Zbliż lub włóż kartę do terminala",
            style = MaterialTheme.typography.headlineMedium,
            textAlign = TextAlign.Center,
        )
        Text("Kwota: ${formatPrice(vm.totals.toPay)}", style = MaterialTheme.typography.titleLarge)
        Text(
            "Terminal płatniczy jest symulowany — płatność zostanie zaakceptowana za kilka sekund.",
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
        )
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            OutlinedButton(onClick = vm::retryPayment) { Text("Zmień metodę płatności") }
            if (vm.settings.demoMode) TextButton(onClick = vm::simulateDecline) { Text("Test: odrzuć płatność", color = SaleRed) }
        }
    }
}

@Composable
private fun BlikEntry(vm: KasaViewModel) {
    var code by remember { mutableStateOf("") }
    BoxWithConstraints {
        val keyHeight = keyHeightFor(maxHeight, 250.dp)
        Column(
            Modifier
                .width(400.dp)
                .verticalScroll(rememberScrollState()),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Text("Wpisz kod BLIK", style = MaterialTheme.typography.headlineMedium)
            CodeDisplay(code.chunked(3).joinToString(" "), placeholder = "6 cyfr z aplikacji banku", fontSize = 34)
            NumericKeypad(
                onDigit = { if (code.length < 6) code += it },
                onBackspace = { code = code.dropLast(1) },
                onClear = { code = "" },
                keyHeight = keyHeight,
            )
            Button(
                onClick = { vm.submitBlik(code) },
                enabled = code.length == 6,
                modifier = Modifier
                    .fillMaxWidth()
                    .height(60.dp),
            ) { Text("Zapłać ${formatPrice(vm.totals.toPay)}") }
            TextButton(onClick = vm::retryPayment) { Text("Zmień metodę") }
            if (vm.settings.demoMode) {
                Text("Tryb demo: dowolny kod = sukces, 000000 = odrzucenie.",
                    color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodyMedium)
            }
        }
    }
}
