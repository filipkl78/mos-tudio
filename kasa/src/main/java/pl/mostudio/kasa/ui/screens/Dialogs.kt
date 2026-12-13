package pl.mostudio.kasa.ui.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import kotlinx.coroutines.delay
import pl.mostudio.kasa.data.Catalog
import pl.mostudio.kasa.data.Product
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.data.formatWeight
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.StaffAction
import pl.mostudio.kasa.ui.theme.SaleRed
import kotlin.math.roundToInt
import kotlin.random.Random

@Composable
private fun KioskDialog(onDismiss: () -> Unit, width: Int = 560, content: @Composable () -> Unit) {
    Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Surface(
            shape = RoundedCornerShape(28.dp),
            color = MaterialTheme.colorScheme.surface,
            modifier = Modifier.width(width.dp),
        ) {
            Column(
                Modifier.padding(28.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) { content() }
        }
    }
}

/** Wszystkie okna nakładane na ekran — w jednym miejscu. */
@Composable
fun KasaDialogs(vm: KasaViewModel) {
    vm.weighingProduct?.let { WeighDialog(it, vm.loyaltyActive, vm::confirmWeight, vm::cancelWeighing) }
    if (vm.showLoyaltyDialog) LoyaltyDialog(onConfirm = vm::activateLoyalty, onDismiss = vm::closeLoyalty)
    vm.pendingStaffAction?.let { StaffPinDialog(it, vm::submitStaffPin, vm::cancelStaff) }
    if (vm.showStaffPanel) StaffPanel(vm)
    if (vm.showBagsDialog) BagsDialog(vm)
}

/** Waga (symulowana): odczyt „ustala się” przez chwilę, można też poprawić o ±50 g. */
@Composable
private fun WeighDialog(product: Product, loyalty: Boolean, onConfirm: (Int) -> Unit, onDismiss: () -> Unit) {
    var grams by remember(product) { mutableIntStateOf(0) }
    var stable by remember(product) { mutableStateOf(false) }
    var weighRound by remember(product) { mutableIntStateOf(0) }

    LaunchedEffect(product, weighRound) {
        stable = false
        grams = 0
        val target = Random.nextInt(250, 1600)
        repeat(12) { step ->
            delay(90)
            grams = (target * (step + 1) / 12.0 + Random.nextInt(-40, 40)).roundToInt().coerceAtLeast(0)
        }
        grams = target
        stable = true
    }
    val pricePerKg = if (loyalty && product.loyaltyPrice != null) product.loyaltyPrice else product.price
    val price = (pricePerKg * grams / 1000.0).roundToInt()

    KioskDialog(onDismiss) {
        Text("${product.emoji} ${product.name}", style = MaterialTheme.typography.headlineSmall)
        Text("Połóż produkt na wadze", color = MaterialTheme.colorScheme.onSurfaceVariant)
        Surface(shape = RoundedCornerShape(18.dp), color = MaterialTheme.colorScheme.secondaryContainer,
            modifier = Modifier.fillMaxWidth()) {
            Column(Modifier.padding(20.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                Text(formatWeight(grams), fontFamily = FontFamily.Monospace, fontSize = 52.sp, fontWeight = FontWeight.Bold)
                Text(
                    if (stable) "${formatPrice(pricePerKg)}/kg  →  ${formatPrice(price)}" else "Ważenie…",
                    style = MaterialTheme.typography.titleLarge,
                )
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            FilledTonalButton(onClick = { grams = (grams - 50).coerceAtLeast(0) }, enabled = stable) { Text("−50 g") }
            FilledTonalButton(onClick = { weighRound++ }) { Text("Zważ ponownie") }
            FilledTonalButton(onClick = { grams += 50 }, enabled = stable) { Text("+50 g") }
        }
        Text("Tryb demo: tablet nie ma wagi, więc odczyt jest symulowany.",
            style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            OutlinedButton(onClick = onDismiss, modifier = Modifier.height(60.dp).weight(1f)) { Text("Anuluj") }
            Button(
                onClick = { onConfirm(grams) },
                enabled = stable && grams > 0,
                modifier = Modifier.height(60.dp).weight(1f),
            ) { Text("Dodaj") }
        }
    }
}

@Composable
private fun LoyaltyDialog(onConfirm: (String) -> Unit, onDismiss: () -> Unit) {
    var phone by remember { mutableStateOf("") }
    KioskDialog(onDismiss, width = 460) {
        Text("💚 Karta stałego klienta", style = MaterialTheme.typography.headlineSmall)
        Text("Wpisz numer telefonu powiązany z kartą", color = MaterialTheme.colorScheme.onSurfaceVariant)
        CodeDisplay(phone.chunked(3).joinToString(" "), placeholder = "numer telefonu")
        NumericKeypad(
            onDigit = { if (phone.length < 9) phone += it },
            onBackspace = { phone = phone.dropLast(1) },
            onClear = { phone = "" },
        )
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            OutlinedButton(onClick = onDismiss, modifier = Modifier.height(60.dp).weight(1f)) { Text("Anuluj") }
            Button(
                onClick = { onConfirm(phone) },
                enabled = phone.length == 9,
                modifier = Modifier.height(60.dp).weight(1f),
            ) { Text("Zatwierdź") }
        }
    }
}

@Composable
private fun StaffPinDialog(action: StaffAction, onSubmit: (String) -> Boolean, onDismiss: () -> Unit) {
    var pin by remember(action) { mutableStateOf("") }
    var error by remember(action) { mutableStateOf(false) }
    val (title, subtitle) = when (action) {
        is StaffAction.RemoveLine -> "Usunięcie produktu" to "Usunąć produkt może tylko obsługa."
        StaffAction.VerifyAge -> "Weryfikacja wieku" to "Obsługa potwierdzi, że masz ukończone 18 lat."
        StaffAction.CancelTransaction -> "Anulowanie zakupów" to "Anulować transakcję może tylko obsługa."
        StaffAction.Help -> "Wezwano obsługę" to "Pracownik zaraz podejdzie."
    }
    KioskDialog(onDismiss, width = 460) {
        Text("🙋 $title", style = MaterialTheme.typography.headlineSmall)
        Text(subtitle, color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center)
        CodeDisplay("●".repeat(pin.length), placeholder = "PIN obsługi")
        if (error) Text("Nieprawidłowy PIN", color = SaleRed)
        NumericKeypad(
            onDigit = {
                if (pin.length < 4) {
                    pin += it
                    error = false
                    if (pin.length == 4 && !onSubmit(pin)) {
                        error = true
                        pin = ""
                    }
                }
            },
            onBackspace = { pin = pin.dropLast(1) },
            onClear = { pin = "" },
        )
        Text("Obsługa może też zatwierdzić w panelu na laptopie.\nTryb demo — PIN: ${Catalog.STAFF_PIN}",
            style = MaterialTheme.typography.bodyMedium, textAlign = TextAlign.Center,
            color = MaterialTheme.colorScheme.onSurfaceVariant)
        TextButton(onClick = onDismiss) { Text("Zamknij") }
    }
}

@Composable
private fun StaffPanel(vm: KasaViewModel) {
    KioskDialog(vm::closeStaffPanel, width = 480) {
        Text("🔧 Panel obsługi", style = MaterialTheme.typography.headlineSmall)
        Text(
            vm.panelAddress?.let { "Panel na laptopie: $it" + if (vm.panelsConnected > 0) " (połączono)" else "" }
                ?: "Panel na laptopie: brak Wi-Fi",
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        if (vm.needsAgeCheck) {
            Button(onClick = vm::staffVerifyAge, modifier = Modifier.fillMaxWidth().height(60.dp)) {
                Text("Potwierdź wiek klienta (18+)")
            }
        }
        Button(
            onClick = vm::staffCancelTransaction,
            colors = ButtonDefaults.buttonColors(containerColor = SaleRed),
            modifier = Modifier.fillMaxWidth().height(60.dp),
        ) { Text("Anuluj całą transakcję") }
        Text(
            "Aby usunąć pojedynczy produkt, dotknij ikony kosza przy pozycji na liście.",
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
        )
        OutlinedButton(onClick = vm::closeStaffPanel, modifier = Modifier.fillMaxWidth().height(56.dp)) {
            Text("Zamknij panel")
        }
    }
}

@Composable
private fun BagsDialog(vm: KasaViewModel) {
    KioskDialog(vm::dismissBags, width = 620) {
        Text("Potrzebujesz torby?", style = MaterialTheme.typography.headlineMedium)
        Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
            Catalog.bags.forEach { bag ->
                val count = vm.lines.firstOrNull { it.product.code == bag.code }?.quantity ?: 0
                Surface(
                    shape = RoundedCornerShape(20.dp),
                    color = MaterialTheme.colorScheme.secondaryContainer,
                    modifier = Modifier.weight(1f),
                ) {
                    Column(Modifier.padding(18.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                        Text(bag.emoji, fontSize = 52.sp)
                        Text(bag.name, style = MaterialTheme.typography.titleMedium)
                        Text(formatPrice(bag.price), color = MaterialTheme.colorScheme.primary, fontWeight = FontWeight.Bold)
                        Button(onClick = { vm.addBag(bag) }, modifier = Modifier.padding(top = 8.dp)) {
                            Text(if (count == 0) "Dodaj" else "Dodaj (masz: $count)")
                        }
                    }
                }
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            OutlinedButton(onClick = vm::closeBagsAndPay, modifier = Modifier.height(64.dp).weight(1f)) {
                Text("Nie, dziękuję")
            }
            Button(onClick = vm::closeBagsAndPay, modifier = Modifier.height(64.dp).weight(1f)) {
                Text("Przejdź do płatności")
            }
        }
    }
}
