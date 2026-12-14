package pl.mostudio.kasa.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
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
import pl.mostudio.kasa.data.DefaultCatalog
import pl.mostudio.kasa.data.Product
import pl.mostudio.kasa.data.Voucher
import pl.mostudio.kasa.data.formatNip
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.data.formatWeight
import pl.mostudio.kasa.data.isValidNip
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.Screen
import pl.mostudio.kasa.ui.StaffAction
import pl.mostudio.kasa.ui.i18n.S
import pl.mostudio.kasa.ui.i18n.t
import pl.mostudio.kasa.ui.theme.OkGreen
import pl.mostudio.kasa.ui.theme.SaleRed
import kotlin.math.roundToInt
import kotlin.random.Random

@Composable
private fun KioskDialog(onDismiss: () -> Unit, width: Int = 560, content: @Composable () -> Unit) {
    val onActivity = LocalUserActivity.current
    Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Surface(
            shape = RoundedCornerShape(28.dp),
            color = MaterialTheme.colorScheme.surface,
            modifier = Modifier
                .width(width.dp)
                .trackActivity(onActivity),
        ) {
            Column(
                Modifier
                    .verticalScroll(rememberScrollState())
                    .padding(24.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) { content() }
        }
    }
}

/** Wszystkie okna nakładane na ekran — w jednym miejscu. */
@Composable
fun KasaDialogs(vm: KasaViewModel) {
    val blocked = vm.locked || vm.settings.outOfOrder
    if (!blocked) {
        vm.weighingProduct?.let { WeighDialog(it, vm.loyaltyActive, vm::confirmWeight, vm::cancelWeighing) }
        if (vm.showLoyaltyDialog) LoyaltyDialog(onConfirm = vm::activateLoyalty, onDismiss = vm::closeLoyalty)
        if (vm.showCharityInfo && vm.screen == pl.mostudio.kasa.ui.Screen.Shopping) CharityInfoDialog(vm.settings.charityName, vm::closeCharityInfo)
        if (vm.showBagsDialog) BagsDialog(vm)
        vm.issuedVoucher?.let { IssuedVoucherDialog(it, vm::useIssuedVoucherNow, vm::keepIssuedVoucher) }
        if (vm.showNipDialog) NipDialog(onSave = vm::setNip, onDismiss = vm::closeNip)
        if (vm.showStaffPanel) StaffPanel(vm)
        vm.stillHereSeconds?.let { StillHereDialog(it, vm::activity) }
        vm.inventoryWeighing?.let { p ->
            AmountDialog(
                title = "${p.emoji} ${p.name}",
                subtitle = "Ile kilogramów? Wpisz w gramach (np. 1250 = 1,250 kg).",
                weighed = true,
                initial = vm.inventoryCounts[p.code],
                onConfirm = vm::confirmInventoryWeight,
                onDismiss = vm::cancelInventoryWeight,
            )
        }
    }
    vm.pendingStaffAction?.let { StaffPinDialog(it, vm.shop.employees.usesDefaultPin, vm::submitStaffPin, vm::cancelStaff) }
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
        ProductVisual(product, size = 72.dp, emojiSize = 48.sp)
        Text(product.name, style = MaterialTheme.typography.headlineSmall)
        Text(S.PutOnScale.t(), color = MaterialTheme.colorScheme.onSurfaceVariant)
        Surface(shape = RoundedCornerShape(18.dp), color = MaterialTheme.colorScheme.secondaryContainer, modifier = Modifier.fillMaxWidth()) {
            Column(Modifier.padding(18.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                Text(formatWeight(grams), fontFamily = FontFamily.Monospace, fontSize = 48.sp, fontWeight = FontWeight.Bold)
                Text(
                    if (stable) "${formatPrice(pricePerKg)}/kg  →  ${formatPrice(price)}" else S.Weighing.t(),
                    style = MaterialTheme.typography.titleLarge,
                )
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            FilledTonalButton(onClick = { grams = (grams - 50).coerceAtLeast(0) }, enabled = stable) { Text("−50 g") }
            FilledTonalButton(onClick = { weighRound++ }) { Text(S.WeighAgain.t()) }
            FilledTonalButton(onClick = { grams += 50 }, enabled = stable) { Text("+50 g") }
        }
        Text(S.ScaleSimulated.t(), style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            OutlinedButton(onClick = onDismiss, modifier = Modifier.height(58.dp).weight(1f)) { Text(S.Cancel.t()) }
            Button(onClick = { onConfirm(grams) }, enabled = stable && grams > 0, modifier = Modifier.height(58.dp).weight(1f)) {
                Text(S.Add.t())
            }
        }
    }
}

/** Numery kierunkowe na liście jak na kasie w sklepie (Polska pierwsza). */
private val PHONE_PREFIXES = listOf(
    "🇵🇱" to "+48", "🇺🇦" to "+380", "🇩🇪" to "+49", "🇬🇧" to "+44", "🇨🇿" to "+420", "🇸🇰" to "+421", "🇱🇹" to "+370",
)

/** Karta klienta: „Zeskanuj kartę lub wybierz prefix z listy i wpisz numer telefonu”. */
@Composable
private fun LoyaltyDialog(onConfirm: (String) -> Unit, onDismiss: () -> Unit) {
    var prefix by remember { mutableStateOf("+48") }
    var phone by remember { mutableStateOf("") }
    val poland = prefix == "+48"
    val maxDigits = if (poland) 9 else 12
    val valid = if (poland) phone.length == 9 else phone.length in 6..12
    KioskDialog(onDismiss, width = 660) {
        Text(S.LoyaltyPrefixTitle.t(), style = MaterialTheme.typography.titleLarge, textAlign = TextAlign.Center)
        Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
            Column(
                Modifier
                    .width(160.dp)
                    .height(320.dp)
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                PHONE_PREFIXES.forEach { (flag, p) ->
                    val selected = p == prefix
                    Surface(
                        shape = RoundedCornerShape(10.dp),
                        color = if (selected) MaterialTheme.colorScheme.primaryContainer else MaterialTheme.colorScheme.surfaceVariant,
                        border = if (selected) BorderStroke(2.dp, MaterialTheme.colorScheme.primary) else null,
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable {
                                prefix = p
                                if (p == "+48" && phone.length > 9) phone = phone.take(9)
                            },
                    ) {
                        Row(Modifier.padding(horizontal = 12.dp, vertical = 10.dp), verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            Text(flag, fontSize = 24.sp)
                            Text(p, style = MaterialTheme.typography.titleLarge)
                        }
                    }
                }
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                CodeDisplay(
                    if (phone.isEmpty()) "" else "$prefix ${phone.chunked(3).joinToString(" ")}",
                    placeholder = if (poland) S.PhonePlaceholder.t() else S.PhoneAny.t(),
                    fontSize = 26,
                )
                NumericKeypad(
                    onDigit = { if (phone.length < maxDigits) phone += it },
                    onBackspace = { phone = phone.dropLast(1) },
                    onClear = { phone = "" },
                    keyHeight = 52.dp,
                )
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            OutlinedButton(onClick = onDismiss, modifier = Modifier.height(58.dp).weight(1f)) { Text("‹ " + S.ScoBack.t()) }
            Button(onClick = { onConfirm(if (poland) phone else prefix + phone) }, enabled = valid, modifier = Modifier.height(58.dp).weight(1f)) {
                Text("OK", fontSize = 22.sp)
            }
        }
    }
}

/** Zachęta na początku zakupów: można wesprzeć cel charytatywny (zaokrąglenie przy płatności). */
@Composable
private fun CharityInfoDialog(name: String, onOk: () -> Unit) {
    KioskDialog(onOk, width = 520) {
        Text("❤️", fontSize = 56.sp)
        Text(S.CharityInfo.t(name), style = MaterialTheme.typography.titleLarge, textAlign = TextAlign.Center)
        Button(onClick = onOk, modifier = Modifier.fillMaxWidth().height(60.dp)) { Text("OK", fontSize = 22.sp) }
    }
}

@Composable
private fun NipDialog(onSave: (String) -> Boolean, onDismiss: () -> Unit) {
    var nip by remember { mutableStateOf("") }
    KioskDialog(onDismiss, width = 440) {
        Text(S.NipTitle.t(), style = MaterialTheme.typography.headlineSmall)
        Text(S.NipBody.t(), color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center)
        CodeDisplay(if (nip.isEmpty()) "" else formatNip(nip).takeIf { nip.length == 10 } ?: nip, placeholder = S.NipPlaceholder.t())
        if (nip.length == 10 && !isValidNip(nip)) Text(S.NoticeNipInvalid.t(), color = SaleRed)
        NumericKeypad(
            onDigit = { if (nip.length < 10) nip += it },
            onBackspace = { nip = nip.dropLast(1) },
            onClear = { nip = "" },
            keyHeight = 56.dp,
        )
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            OutlinedButton(onClick = onDismiss, modifier = Modifier.height(58.dp).weight(1f)) { Text(S.Cancel.t()) }
            Button(onClick = { onSave(nip) }, enabled = nip.length == 10 && isValidNip(nip), modifier = Modifier.height(58.dp).weight(1f)) {
                Text(S.Save.t())
            }
        }
    }
}

@Composable
private fun StillHereDialog(secondsLeft: Int, onContinue: () -> Unit) {
    KioskDialog(onContinue, width = 520) {
        Text("⏳", fontSize = 64.sp)
        Text(S.StillHereTitle.t(), style = MaterialTheme.typography.headlineMedium)
        Text(S.StillHereBody.t(secondsLeft), style = MaterialTheme.typography.titleLarge, color = SaleRed)
        Button(onClick = onContinue, modifier = Modifier.fillMaxWidth().height(70.dp)) {
            Text(S.StillHereYes.t(), fontSize = 22.sp)
        }
    }
}

@Composable
private fun StaffPinDialog(action: StaffAction, showDefaultPin: Boolean, onSubmit: (String) -> Boolean, onDismiss: () -> Unit) {
    var pin by remember(action) { mutableStateOf("") }
    var error by remember(action) { mutableStateOf(false) }
    val (title, subtitle) = when (action) {
        is StaffAction.RemoveLine -> S.StaffRemoveTitle to S.StaffRemoveBody
        StaffAction.VerifyAge -> S.StaffAgeTitle to S.StaffAgeBody
        StaffAction.CancelTransaction -> S.StaffCancelTitle to S.StaffCancelBody
        StaffAction.Help -> S.StaffHelpTitle to S.StaffHelpBody
        StaffAction.Unlock -> S.StaffUnlockTitle to S.StaffUnlockBody
        StaffAction.EndOutOfOrder -> S.StaffOutTitle to S.StaffOutBody
    }
    KioskDialog(onDismiss, width = 440) {
        Text("🙋 ${title.t()}", style = MaterialTheme.typography.headlineSmall)
        Text(subtitle.t(), color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center)
        CodeDisplay("●".repeat(pin.length), placeholder = S.PinPlaceholder.t())
        if (error) Text(S.PinWrong.t(), color = SaleRed)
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
            keyHeight = 56.dp,
        )
        Text(
            S.PinHintPanel.t() +
                if (showDefaultPin) "\nDomyślny PIN kierownika: ${DefaultCatalog.DEFAULT_PIN} (zmień go w panelu → Pracownicy)" else "",
            style = MaterialTheme.typography.bodyMedium,
            textAlign = TextAlign.Center,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        TextButton(onClick = onDismiss) { Text(S.Close.t()) }
    }
}

/** Panel obsługi na kasie — po wpisaniu PIN-u przy „Wezwij obsługę” (dla pracownika, po polsku). */
@Composable
private fun StaffPanel(vm: KasaViewModel) {
    val who = vm.staffEmployee ?: return
    val s = vm.settings
    KioskDialog(vm::closeStaffPanel, width = 520) {
        Text("🔧 Panel obsługi", style = MaterialTheme.typography.headlineSmall)
        Text("Zalogowano: ${who.name} (${who.role.label}) · ${s.kioskName}", color = MaterialTheme.colorScheme.onSurfaceVariant)
        if (vm.needsAgeCheck) {
            Button(onClick = vm::staffVerifyAge, modifier = Modifier.fillMaxWidth().height(56.dp)) {
                Text("🔞 Potwierdź wiek klienta")
            }
        }
        SettingSwitch("🧪 Tryb demonstracyjny", "Zakupy bez płatności, nie liczą się do utargu", s.demoMode) { vm.setDemoMode(it, who, "kasa") }
        SettingSwitch("🔊 Komunikaty głosowe", "Kasa mówi, co robić na kolejnych etapach", s.voiceEnabled) { vm.setVoice(it, who, "kasa") }
        SettingSwitch("🧸 Tryb dla dzieci", "Zadania zakupowe, portfel z kieszonkowym i naklejki", s.kidsMode) { vm.setKidsMode(it, who, "kasa") }
        SettingSwitch("🧑‍💼 Kasa pracownika", "Kasjer obsługuje klienta: tabela pozycji, klawiatura, karta i gotówka", s.kioskMode == "cashier") {
            vm.closeStaffPanel()
            vm.setKioskMode(it, who, "kasa")
        }
        if (s.kidsMode) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("👛 Portfel: ${formatPrice(vm.shop.kids.wallet)}", style = MaterialTheme.typography.titleMedium, modifier = Modifier.weight(1f))
                OutlinedButton(onClick = { vm.kidsAddMoney(1000, who, "kasa") }) { Text("+10 zł") }
                OutlinedButton(onClick = { vm.kidsSetWallet(5000, who, "kasa") }) { Text("Ustaw 50 zł") }
            }
        }
        HorizontalDivider()
        OutlinedButton(
            onClick = { vm.startTeaching(who) },
            enabled = vm.lines.isEmpty() && vm.screen != Screen.Payment,
            modifier = Modifier.fillMaxWidth().height(54.dp),
        ) { Text("🍎 Naucz kasę rozpoznawać owoce i warzywa") }
        OutlinedButton(
            onClick = vm::startInventory,
            enabled = vm.lines.isEmpty() && vm.screen != Screen.Payment,
            modifier = Modifier.fillMaxWidth().height(54.dp),
        ) { Text("📋 Inwentaryzacja (liczenie towaru)") }
        OutlinedButton(
            onClick = { vm.setOutOfOrder(true, who, "kasa") },
            modifier = Modifier.fillMaxWidth().height(54.dp),
        ) { Text("🚧 Włącz tryb awarii (kasa nieczynna)") }
        Button(
            onClick = vm::staffCancelTransaction,
            enabled = vm.lines.isNotEmpty(),
            colors = ButtonDefaults.buttonColors(containerColor = SaleRed),
            modifier = Modifier.fillMaxWidth().height(54.dp),
        ) { Text("Anuluj całą transakcję") }
        Text(
            vm.panelAddress?.let { "💻 Panel na laptopie: $it" + if (vm.panelsConnected > 0) "  (połączono)" else "" }
                ?: "💻 Panel na laptopie: tablet nie ma Wi-Fi",
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
        )
        Text("Aby usunąć pojedynczy produkt, dotknij kosza przy pozycji.",
            color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center, style = MaterialTheme.typography.bodyMedium)
        OutlinedButton(onClick = vm::closeStaffPanel, modifier = Modifier.fillMaxWidth().height(52.dp)) { Text("Zamknij panel") }
    }
}

@Composable
private fun SettingSwitch(title: String, subtitle: String, checked: Boolean, onChange: (Boolean) -> Unit) {
    Row(Modifier.fillMaxWidth().heightIn(min = 56.dp), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
            Text(title, style = MaterialTheme.typography.titleMedium)
            Text(subtitle, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        Switch(checked = checked, onCheckedChange = onChange)
    }
}

@Composable
private fun BagsDialog(vm: KasaViewModel) {
    val bags = vm.shop.products.all.filter { it.isBag }
    KioskDialog(vm::dismissBags, width = 620) {
        Text(S.BagsTitle.t(), style = MaterialTheme.typography.headlineMedium)
        Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
            bags.forEach { bag ->
                val count = vm.lines.firstOrNull { it.product.code == bag.code && !it.isSpecial }?.quantity ?: 0
                Surface(
                    shape = RoundedCornerShape(20.dp),
                    color = MaterialTheme.colorScheme.secondaryContainer,
                    modifier = Modifier.weight(1f),
                ) {
                    Column(Modifier.padding(16.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                        ProductVisual(bag, size = 64.dp, emojiSize = 48.sp)
                        Text(bag.name, style = MaterialTheme.typography.titleMedium, textAlign = TextAlign.Center)
                        Text(formatPrice(bag.price), color = MaterialTheme.colorScheme.primary, fontWeight = FontWeight.Bold)
                        Button(onClick = { vm.addBag(bag) }, modifier = Modifier.padding(top = 8.dp)) {
                            Text(if (count == 0) S.Add.t() else S.AddBagHave.t(count))
                        }
                    }
                }
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            OutlinedButton(onClick = vm::closeBagsAndPay, modifier = Modifier.height(60.dp).weight(1f)) { Text(S.NoThanks.t()) }
            Button(onClick = vm::closeBagsAndPay, modifier = Modifier.height(60.dp).weight(1f)) { Text(S.GoToPayment.t()) }
        }
    }
}

/** Bon kaucyjny z kodem kreskowym — klient robi zdjęcie i skanuje je przy kolejnych zakupach. */
@Composable
private fun IssuedVoucherDialog(voucher: Voucher, onUseNow: () -> Unit, onKeep: () -> Unit) {
    KioskDialog(onKeep, width = 600) {
        Text(S.VoucherTitle.t(voucher.number), style = MaterialTheme.typography.headlineSmall)
        Text(S.VoucherContainers.t(voucher.containers), color = MaterialTheme.colorScheme.onSurfaceVariant)
        Text(formatPrice(voucher.amount), fontSize = 44.sp, fontWeight = FontWeight.Bold, color = OkGreen)
        BarcodeImage(voucher.code, Modifier.fillMaxWidth().height(130.dp))
        Text(voucher.code, fontFamily = FontFamily.Monospace, fontSize = 20.sp)
        Text(S.VoucherPhotoHint.t(), textAlign = TextAlign.Center)
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            OutlinedButton(onClick = onKeep, modifier = Modifier.height(60.dp).weight(1f)) { Text(S.VoucherKeep.t()) }
            Button(
                onClick = onUseNow,
                colors = ButtonDefaults.buttonColors(containerColor = OkGreen),
                modifier = Modifier.height(60.dp).weight(1f),
            ) { Text(S.VoucherUseNow.t()) }
        }
    }
}

/** Wpisanie ilości (sztuki albo kilogramy w gramach) — inwentaryzacja. */
@Composable
fun AmountDialog(
    title: String,
    subtitle: String,
    weighed: Boolean,
    initial: Double?,
    onConfirm: (Double) -> Unit,
    onDismiss: () -> Unit,
) {
    var typed by remember(title) { mutableStateOf("") }
    val value: Double? = typed.toLongOrNull()?.let { if (weighed) it / 1000.0 else it.toDouble() }
    KioskDialog(onDismiss, width = 440) {
        Text(title, style = MaterialTheme.typography.headlineSmall, textAlign = TextAlign.Center)
        Text(subtitle, color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center)
        if (initial != null) Text("Teraz policzone: " + if (weighed) formatWeight((initial * 1000).roundToInt()) else "${initial.roundToInt()} szt.")
        CodeDisplay(
            when {
                typed.isEmpty() -> ""
                weighed -> formatWeight(typed.toIntOrNull() ?: 0)
                else -> "$typed szt."
            },
            placeholder = if (weighed) "gramy" else "sztuki",
        )
        NumericKeypad(
            onDigit = { if (typed.length < 7) typed += it },
            onBackspace = { typed = typed.dropLast(1) },
            onClear = { typed = "" },
            keyHeight = 54.dp,
        )
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            OutlinedButton(onClick = onDismiss, modifier = Modifier.height(56.dp).weight(1f)) { Text("Anuluj") }
            Button(onClick = { value?.let(onConfirm) }, enabled = value != null, modifier = Modifier.height(56.dp).weight(1f)) {
                Text("Zapisz")
            }
        }
    }
}
