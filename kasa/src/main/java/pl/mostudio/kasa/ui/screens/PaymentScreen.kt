package pl.mostudio.kasa.ui.screens

import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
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
import androidx.compose.foundation.shape.RoundedCornerShape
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
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.PaymentState
import pl.mostudio.kasa.ui.theme.OkGreen
import pl.mostudio.kasa.ui.theme.SaleRed

@Composable
fun PaymentScreen(vm: KasaViewModel) {
    Row(Modifier.fillMaxSize()) {
        Box(
            Modifier
                .weight(1.4f)
                .fillMaxHeight()
                .padding(32.dp),
            contentAlignment = Alignment.Center,
        ) {
            when (vm.paymentState) {
                PaymentState.ChooseMethod -> ChooseMethod(vm::choosePayment)
                PaymentState.WaitingForCard -> WaitingForCard(vm)
                PaymentState.EnterBlik -> BlikEntry(vm)
                PaymentState.Processing -> Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    CircularProgressIndicator(Modifier.size(96.dp), strokeWidth = 8.dp)
                    Text(vm.paymentMessage, style = MaterialTheme.typography.headlineSmall,
                        modifier = Modifier.padding(top = 24.dp), textAlign = TextAlign.Center)
                }
                PaymentState.Approved -> Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Text("✅", fontSize = 110.sp)
                    Text("Płatność zaakceptowana", style = MaterialTheme.typography.headlineLarge, color = OkGreen)
                }
                PaymentState.Declined -> Column(horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(16.dp)) {
                    Text("❌", fontSize = 110.sp)
                    Text(vm.paymentMessage, style = MaterialTheme.typography.headlineSmall, color = SaleRed,
                        textAlign = TextAlign.Center)
                    Button(onClick = vm::retryPayment, modifier = Modifier.height(64.dp).width(320.dp)) {
                        Text("Spróbuj ponownie")
                    }
                }
            }
        }

        // Podsumowanie po prawej
        Surface(
            color = MaterialTheme.colorScheme.surface,
            shadowElevation = 8.dp,
            modifier = Modifier
                .weight(1f)
                .fillMaxHeight(),
        ) {
            Column(Modifier.padding(32.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("Podsumowanie", style = MaterialTheme.typography.headlineSmall)
                Text("Produktów: ${vm.count}", style = MaterialTheme.typography.bodyLarge)
                if (vm.totals.discount > 0) {
                    Text("Oszczędzasz: ${formatPrice(vm.totals.discount)}", color = SaleRed,
                        style = MaterialTheme.typography.titleMedium)
                }
                if (vm.loyaltyActive) Text("💚 Karta klienta aktywna", style = MaterialTheme.typography.titleMedium)
                Box(Modifier.weight(1f))
                Text("Do zapłaty", style = MaterialTheme.typography.titleLarge)
                Text(formatPrice(vm.totals.toPay), fontSize = 56.sp, style = MaterialTheme.typography.displayMedium)
                val canGoBack = vm.paymentState in setOf(
                    PaymentState.ChooseMethod, PaymentState.EnterBlik, PaymentState.WaitingForCard, PaymentState.Declined,
                )
                OutlinedButton(
                    onClick = vm::backToShopping,
                    enabled = canGoBack,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(60.dp),
                ) { Text("← Wróć do skanowania") }
            }
        }
    }
}

@Composable
private fun ChooseMethod(onChoose: (PaymentMethod) -> Unit) {
    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(24.dp)) {
        Text("Wybierz formę płatności", style = MaterialTheme.typography.headlineLarge)
        Row(horizontalArrangement = Arrangement.spacedBy(20.dp)) {
            PaymentMethod.entries.forEach { m ->
                Surface(
                    shape = RoundedCornerShape(24.dp),
                    color = MaterialTheme.colorScheme.surface,
                    shadowElevation = 4.dp,
                    modifier = Modifier
                        .size(width = 210.dp, height = 200.dp)
                        .clickable { onChoose(m) },
                ) {
                    Column(
                        Modifier.fillMaxSize(),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.Center,
                    ) {
                        Text(m.emoji, fontSize = 64.sp)
                        Text(m.label, style = MaterialTheme.typography.titleLarge, textAlign = TextAlign.Center)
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
    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(16.dp)) {
        Text(vm.paymentMethod?.emoji ?: "💳", fontSize = 110.sp, modifier = Modifier.scale(pulse))
        Text(
            if (vm.paymentMethod == PaymentMethod.Phone) "Zbliż telefon lub zegarek do terminala"
            else "Zbliż lub włóż kartę do terminala",
            style = MaterialTheme.typography.headlineMedium,
            textAlign = TextAlign.Center,
        )
        Text("Kwota: ${formatPrice(vm.totals.toPay)}", style = MaterialTheme.typography.titleLarge)
        Text("Tryb demo: płatność zostanie zaakceptowana automatycznie za kilka sekund.",
            color = MaterialTheme.colorScheme.onSurfaceVariant)
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            OutlinedButton(onClick = vm::retryPayment) { Text("Zmień metodę płatności") }
            TextButton(onClick = vm::simulateDecline) { Text("Test: odrzuć płatność", color = SaleRed) }
        }
    }
}

@Composable
private fun BlikEntry(vm: KasaViewModel) {
    var code by remember { mutableStateOf("") }
    Column(
        Modifier.width(420.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text("Wpisz kod BLIK", style = MaterialTheme.typography.headlineMedium)
        CodeDisplay(code.chunked(3).joinToString(" "), placeholder = "6 cyfr z aplikacji banku", fontSize = 36)
        NumericKeypad(
            onDigit = { if (code.length < 6) code += it },
            onBackspace = { code = code.dropLast(1) },
            onClear = { code = "" },
        )
        Button(
            onClick = { vm.submitBlik(code) },
            enabled = code.length == 6,
            modifier = Modifier
                .fillMaxWidth()
                .height(64.dp),
        ) { Text("Zapłać ${formatPrice(vm.totals.toPay)}") }
        Row {
            TextButton(onClick = vm::retryPayment) { Text("Zmień metodę") }
        }
        Text("Tryb demo: dowolny kod = sukces, 000000 = odrzucenie.",
            color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodyMedium)
    }
}
