package pl.mostudio.kasa.ui.screens

import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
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
import androidx.compose.foundation.layout.widthIn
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import pl.mostudio.kasa.data.PaymentMethod
import pl.mostudio.kasa.data.formatClock
import pl.mostudio.kasa.data.formatNip
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.data.roundUpDonation
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.PaymentState
import pl.mostudio.kasa.ui.i18n.LocalLang
import pl.mostudio.kasa.ui.i18n.S
import pl.mostudio.kasa.ui.i18n.t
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
                .padding(24.dp),
            contentAlignment = Alignment.Center,
        ) {
            when (vm.paymentState) {
                PaymentState.ChooseMethod -> ChooseMethod(vm)
                PaymentState.WaitingForCard -> WaitingForCard(vm)
                PaymentState.EnterBlik -> BlikEntry(vm)
                PaymentState.InsertCash -> CashPad(vm)
                PaymentState.CashChange -> ChangeView(vm)
                PaymentState.Processing -> Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    CircularProgressIndicator(Modifier.size(90.dp), strokeWidth = 8.dp)
                    Text(vm.paymentMessage?.t() ?: "", style = MaterialTheme.typography.headlineSmall,
                        modifier = Modifier.padding(top = 24.dp), textAlign = TextAlign.Center)
                }
                PaymentState.Approved -> Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Text("✅", fontSize = 100.sp)
                    Text(
                        if (vm.paymentMethod == PaymentMethod.Demo) S.ApprovedDemo.t() else S.Approved.t(),
                        style = MaterialTheme.typography.headlineLarge, color = OkGreen, textAlign = TextAlign.Center,
                    )
                }
                PaymentState.Declined -> Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(16.dp),
                ) {
                    Text("❌", fontSize = 100.sp)
                    Text(S.Declined.t(), style = MaterialTheme.typography.headlineSmall, color = SaleRed, textAlign = TextAlign.Center)
                    Button(onClick = vm::retryPayment, modifier = Modifier.height(62.dp).width(320.dp)) { Text(S.TryAgain.t()) }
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
                Text(S.Summary.t(), style = MaterialTheme.typography.headlineSmall)
                Text(S.ItemsAndTime.t(vm.count, formatClock(elapsed)), style = MaterialTheme.typography.bodyLarge)
                if (t.discount > 0) Text(S.YouSave.t(formatPrice(t.discount)), color = SaleRed, style = MaterialTheme.typography.titleMedium)
                if (t.deposits > 0) Text(S.DepositAmount.t(formatPrice(t.deposits)), style = MaterialTheme.typography.titleMedium)
                val paidWith = t.voucherTotal + t.giftCardTotal
                if (paidWith > 0) Text(S.VouchersAmount.t(formatPrice(-paidWith)), color = OkGreen, style = MaterialTheme.typography.titleMedium)
                if (vm.loyaltyActive) Text(S.CardActiveLine.t() + "  ·  +" + S.PointsShort.t(vm.pointsToEarn), style = MaterialTheme.typography.titleMedium)
                vm.buyerNip?.let { Text(S.NipOnReceipt.t(formatNip(it)), style = MaterialTheme.typography.titleMedium) }
                if (vm.settings.demoMode) Text(S.DemoLine.t(), color = Amber, style = MaterialTheme.typography.titleMedium)
                if (vm.settings.kidsMode) Text(S.KidsWallet.t(formatPrice(vm.shop.kids.wallet)), style = MaterialTheme.typography.titleMedium)
                if (t.donation > 0) Text("❤️ +${formatPrice(t.donation)} — ${vm.settings.charityName}", style = MaterialTheme.typography.titleMedium)
                Text(S.ToPay.t(), style = MaterialTheme.typography.titleLarge, modifier = Modifier.padding(top = 16.dp))
                Text(formatPrice(t.toPay), style = MaterialTheme.typography.displayMedium)
                val canGoBack = vm.paymentState in setOf(
                    PaymentState.ChooseMethod, PaymentState.EnterBlik, PaymentState.WaitingForCard, PaymentState.Declined,
                    PaymentState.InsertCash,
                )
                OutlinedButton(
                    onClick = vm::backToShopping,
                    enabled = canGoBack,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(58.dp),
                ) { Text(S.BackToScanning.t()) }
            }
        }
    }
}

@Composable
private fun ChooseMethod(vm: KasaViewModel) {
    val lang = LocalLang.current
    val methods = vm.paymentMethods
    BoxWithConstraints {
        val tile = ((maxWidth - 20.dp * (methods.size - 1)) / methods.size).coerceIn(130.dp, 200.dp)
        Column(
            Modifier.verticalScroll(rememberScrollState()),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(18.dp),
        ) {
            Text(S.ChoosePayment.t(), style = MaterialTheme.typography.headlineLarge, textAlign = TextAlign.Center)
            Row(horizontalArrangement = Arrangement.spacedBy(20.dp)) {
                methods.forEach { m ->
                    Surface(
                        shape = RoundedCornerShape(24.dp),
                        color = if (m == PaymentMethod.Demo) Amber.copy(alpha = 0.25f) else MaterialTheme.colorScheme.surface,
                        shadowElevation = 4.dp,
                        modifier = Modifier
                            .size(width = tile, height = tile * 0.9f)
                            .clickable { vm.choosePayment(m) },
                    ) {
                        Column(
                            Modifier
                                .fillMaxSize()
                                .padding(8.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.Center,
                        ) {
                            Text(m.emoji, fontSize = 52.sp)
                            Text(m.label(lang), style = MaterialTheme.typography.titleLarge, textAlign = TextAlign.Center)
                            if (m == PaymentMethod.Wallet) {
                                Text(formatPrice(vm.shop.kids.wallet), style = MaterialTheme.typography.titleMedium,
                                    color = MaterialTheme.colorScheme.primary)
                            }
                        }
                    }
                }
            }
            vm.paymentNote?.let { Text(it, color = SaleRed, style = MaterialTheme.typography.titleLarge, textAlign = TextAlign.Center) }
            // Zaokrąglenie na cel charytatywny (nie w trybie dla dzieci)
            if (vm.settings.charityEnabled && !vm.settings.kidsMode) {
                val add = if (vm.roundUp) vm.totals.donation else roundUpDonation(vm.totals.beforeDonation)
                Surface(
                    shape = RoundedCornerShape(20.dp),
                    color = if (vm.roundUp) Color(0xFFFCE4EC) else MaterialTheme.colorScheme.surface,
                    border = BorderStroke(2.dp, if (vm.roundUp) Color(0xFFE91E63) else MaterialTheme.colorScheme.outlineVariant),
                    modifier = Modifier
                        .widthIn(max = 640.dp)
                        .fillMaxWidth()
                        .clickable { vm.toggleRoundUp() },
                ) {
                    Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text("❤️", fontSize = 34.sp)
                        Column(
                            Modifier
                                .weight(1f)
                                .padding(horizontal = 14.dp)
                        ) {
                            Text(S.CharityTitle.t(), style = MaterialTheme.typography.titleLarge)
                            Text(
                                if (vm.roundUp) S.CharityOn.t(formatPrice(add), vm.settings.charityName)
                                else S.CharityBody.t(formatPrice(add), vm.settings.charityName),
                                style = MaterialTheme.typography.bodyLarge,
                            )
                        }
                        Text(if (vm.roundUp) "✓" else "+", fontSize = 30.sp, color = Color(0xFFE91E63))
                    }
                }
            }
            // NIP na paragonie
            val nip = vm.buyerNip
            if (nip == null) {
                OutlinedButton(onClick = vm::openNip, modifier = Modifier.height(52.dp)) { Text(S.NipButton.t()) }
            } else {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(S.NipOnReceipt.t(formatNip(nip)), style = MaterialTheme.typography.titleMedium)
                    TextButton(onClick = vm::clearNip) { Text(S.Remove.t()) }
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
            if (vm.paymentMethod == PaymentMethod.Phone) S.TapPhone.t() else S.TapCard.t(),
            style = MaterialTheme.typography.headlineMedium,
            textAlign = TextAlign.Center,
        )
        Text(S.Amount.t(formatPrice(vm.totals.toPay)), style = MaterialTheme.typography.titleLarge)
        Text(S.TerminalSimulated.t(), color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center)
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            OutlinedButton(onClick = vm::retryPayment) { Text(S.ChangeMethod.t()) }
            if (vm.settings.demoMode) TextButton(onClick = vm::simulateDecline) { Text(S.TestDecline.t(), color = SaleRed) }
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
            Text(S.EnterBlik.t(), style = MaterialTheme.typography.headlineMedium)
            CodeDisplay(code.chunked(3).joinToString(" "), placeholder = S.BlikPlaceholder.t(), fontSize = 34)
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
            ) { Text(S.PayAmount.t(formatPrice(vm.totals.toPay))) }
            TextButton(onClick = vm::retryPayment) { Text(S.ChangeMethodShort.t()) }
            if (vm.settings.demoMode) {
                Text(S.BlikDemoHint.t(), color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodyMedium)
            }
        }
    }
}
