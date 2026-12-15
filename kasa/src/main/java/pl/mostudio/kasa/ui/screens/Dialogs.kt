package pl.mostudio.kasa.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import pl.mostudio.kasa.data.Allergen
import pl.mostudio.kasa.data.DefaultCatalog
import pl.mostudio.kasa.data.Denomination
import pl.mostudio.kasa.data.Opt
import pl.mostudio.kasa.data.num
import pl.mostudio.kasa.data.Product
import pl.mostudio.kasa.data.Voucher
import pl.mostudio.kasa.data.cashTotal
import pl.mostudio.kasa.data.formatAmount
import pl.mostudio.kasa.data.formatNip
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.data.formatWeight
import pl.mostudio.kasa.data.isValidNip
import pl.mostudio.kasa.data.on
import pl.mostudio.kasa.ui.CheckMode
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.KidsGame
import pl.mostudio.kasa.ui.Screen
import pl.mostudio.kasa.ui.StaffAction
import pl.mostudio.kasa.ui.i18n.S
import pl.mostudio.kasa.ui.i18n.t
import pl.mostudio.kasa.ui.icons.Ic
import pl.mostudio.kasa.ui.theme.K
import pl.mostudio.kasa.ui.theme.PlexMono
import pl.mostudio.kasa.ui.theme.TABULAR
import kotlin.math.roundToInt
import kotlin.random.Random

/** Wszystkie okna nakładane na ekran — w jednym miejscu. */
@Composable
fun KasaDialogs(vm: KasaViewModel) {
    val blocked = vm.locked || vm.settings.outOfOrder
    if (!blocked) {
        vm.weighingProduct?.let { WeighDialog(vm, it, vm.loyaltyActive, vm::confirmWeight, vm::cancelWeighing) }
        if (vm.showLoyaltyDialog) LoyaltyDialog(onConfirm = vm::activateLoyalty, onDismiss = vm::closeLoyalty)
        if (vm.showCharityInfo && vm.screen == Screen.Shopping) CharityInfoDialog(vm.settings.charityName, vm::closeCharityInfo)
        if (vm.showBagsDialog) BagsDialog(vm)
        vm.issuedVoucher?.let { IssuedVoucherDialog(it, vm::useIssuedVoucherNow, vm::keepIssuedVoucher) }
        if (vm.showNipDialog) NipDialog(onSave = vm::setNip, onDismiss = vm::closeNip)
        if (vm.showStaffPanel) StaffPanel(vm)
        vm.stillHereSeconds?.let { StillHereDialog(it, vm::activity) }
        vm.inventoryWeighing?.let { p ->
            AmountDialog(
                title = p.name,
                subtitle = "Ile kilogramów? Wpisz w gramach (np. 1250 = 1,250 kg).",
                weighed = true,
                initial = vm.inventoryCounts[p.code],
                onConfirm = vm::confirmInventoryWeight,
                onDismiss = vm::cancelInventoryWeight,
            )
        }
        if (vm.showAccessibility) AccessibilityDialog(vm)
        vm.checkMode?.let { CheckDialog(vm, it) }
        vm.infoProduct?.let { ProductInfoDialog(vm, it) }
        if (vm.showAllergens) AllergensDialog(vm)
        vm.allergenAlert?.let { (p, hit) -> AllergenAlertDialog(vm, p, hit) }
        if (vm.showBudget) BudgetDialog(vm)
        vm.doubleScan?.let { DoubleScanDialog(vm, it) }
        if (vm.showPromoCode) PromoCodeDialog(vm)
        if (vm.showGiftSale) GiftSaleDialog(vm)
        vm.kidsGame?.let { KidsGameDialog(vm, it) }
    }
    vm.pendingStaffAction?.let { StaffPinDialog(it, vm.shop.employees.usesDefaultPin, vm::submitStaffPin, vm::cancelStaff) }
}

// ------------------------------------------------------------------ Waga

/** Waga (symulowana): odczyt „ustala się” przez chwilę, można też poprawić o ±50 g. */
@Composable
private fun WeighDialog(vm: KasaViewModel, product: Product, loyalty: Boolean, onConfirm: (Int) -> Unit, onDismiss: () -> Unit) {
    val p = K.p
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
    val shown = vm.shownProduct(product)
    val pricePerKg = if (loyalty && shown.loyaltyPrice != null) shown.loyaltyPrice else shown.price
    val price = (pricePerKg * grams / 1000.0).roundToInt()
    KDialog(product.name, onDismiss, width = 560.dp, icon = Ic.scale, actions = {
        KButton(S.Cancel.t(), onDismiss, Modifier.weight(1f), kind = BtnKind.Secondary)
        KButton(S.Add.t(), { onConfirm(grams) }, Modifier.weight(1f), enabled = stable && grams > 0)
    }) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
            ProductPicture(product, 72.dp)
            Text(S.PutOnScale.t(), fontSize = 18.sp, color = p.ink2, modifier = Modifier.weight(1f))
        }
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(K.radius)).background(Color(0xFF1C2127)).padding(18.dp),
            horizontalAlignment = Alignment.CenterHorizontally) {
            Text(formatWeight(grams), fontFamily = PlexMono, fontSize = 48.sp, fontWeight = FontWeight.SemiBold, color = Color(0xFFB8F5C8))
            Text(if (stable) "${formatPrice(pricePerKg)}/kg  →  ${formatPrice(price)}" else S.Weighing.t(), fontSize = 20.sp, color = Color(0xFFE6E8EB))
        }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            KButton("−50 g", { grams = (grams - 50).coerceAtLeast(0) }, Modifier.weight(1f), kind = BtnKind.Secondary, enabled = stable, height = 48.dp)
            KButton(S.WeighAgain.t(), { weighRound++ }, Modifier.weight(1.4f), kind = BtnKind.Secondary, icon = Ic.refresh, height = 48.dp)
            KButton("+50 g", { grams += 50 }, Modifier.weight(1f), kind = BtnKind.Secondary, enabled = stable, height = 48.dp)
        }
        Text(S.ScaleSimulated.t(), fontSize = 14.sp, color = p.ink2)
    }
}

// ------------------------------------------------------------------ Karta klienta

/** Numery kierunkowe na liście jak na kasie w sklepie (Polska pierwsza). */
private val PHONE_PREFIXES = listOf("PL" to "+48", "UA" to "+380", "DE" to "+49", "GB" to "+44", "CZ" to "+420", "SK" to "+421", "LT" to "+370")

/** Karta klienta: „Zeskanuj kartę lub wybierz prefix z listy i wpisz numer telefonu”. */
@Composable
private fun LoyaltyDialog(onConfirm: (String) -> Unit, onDismiss: () -> Unit) {
    val p = K.p
    var prefix by remember { mutableStateOf("+48") }
    var phone by remember { mutableStateOf("") }
    val poland = prefix == "+48"
    val maxDigits = if (poland) 9 else 12
    val valid = if (poland) phone.length == 9 else phone.length in 6..12
    KDialog(S.ScoCard.t(), onDismiss, width = 700.dp, icon = Ic.loyalty, actions = {
        KButton(S.ScoBack.t(), onDismiss, Modifier.weight(1f), kind = BtnKind.Secondary, icon = Ic.back)
        KButton("OK", { onConfirm(if (poland) phone else prefix + phone) }, Modifier.weight(1f), enabled = valid)
    }) {
        Text(S.LoyaltyPrefixTitle.t(), fontSize = 18.sp)
        Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
            Column(Modifier.width(150.dp).heightIn(max = 330.dp).verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                PHONE_PREFIXES.forEach { (country, code) ->
                    val selected = code == prefix
                    Row(
                        Modifier.fillMaxWidth().clip(RoundedCornerShape(K.radius)).background(if (selected) p.brandSoft else p.field)
                            .border(1.dp, if (selected) p.brand else p.line, RoundedCornerShape(K.radius))
                            .clickable { prefix = code; if (code == "+48" && phone.length > 9) phone = phone.take(9) }
                            .padding(horizontal = 12.dp, vertical = 10.dp),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        Text(country, fontSize = 15.sp, color = p.ink2, modifier = Modifier.width(28.dp))
                        Text(code, fontSize = 19.sp, fontWeight = FontWeight.Medium)
                    }
                }
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Display(if (phone.isEmpty()) "" else "$prefix ${phone.chunked(3).joinToString(" ")}", if (poland) S.PhonePlaceholder.t() else S.PhoneAny.t(),
                    size = 24.sp)
                Keypad(onDigit = { if (phone.length < maxDigits) phone += it }, onBackspace = { phone = phone.dropLast(1) }, onClear = { phone = "" },
                    keyHeight = 52.dp)
            }
        }
    }
}

/** Zachęta na początku zakupów: można wesprzeć cel charytatywny (zaokrąglenie przy płatności). */
@Composable
private fun CharityInfoDialog(name: String, onOk: () -> Unit) {
    KDialog(S.CharityTitle.t(), onOk, width = 520.dp, icon = Ic.heart, actions = { KButton("OK", onOk, Modifier.weight(1f)) }) {
        Text(S.CharityInfo.t(name), fontSize = 19.sp)
    }
}

@Composable
private fun NipDialog(onSave: (String) -> Boolean, onDismiss: () -> Unit) {
    var nip by remember { mutableStateOf("") }
    KDialog(S.NipTitle.t(), onDismiss, width = 460.dp, icon = Ic.building, actions = {
        KButton(S.Cancel.t(), onDismiss, Modifier.weight(1f), kind = BtnKind.Secondary)
        KButton(S.Save.t(), { onSave(nip) }, Modifier.weight(1f), enabled = nip.length == 10 && isValidNip(nip))
    }) {
        Text(S.NipBody.t(), fontSize = 16.sp, color = K.p.ink2)
        Display(if (nip.isEmpty()) "" else formatNip(nip).takeIf { nip.length == 10 } ?: nip, S.NipPlaceholder.t())
        if (nip.length == 10 && !isValidNip(nip)) NoticeStrip(S.NoticeNipInvalid.t(), NoticeKind.Error)
        Keypad(onDigit = { if (nip.length < 10) nip += it }, onBackspace = { nip = nip.dropLast(1) }, onClear = { nip = "" }, keyHeight = 54.dp)
    }
}

@Composable
private fun StillHereDialog(secondsLeft: Int, onContinue: () -> Unit) {
    KDialog(S.StillHereTitle.t(), null, width = 520.dp, icon = Ic.hourglass, actions = {
        KButton(S.StillHereYes.t(), onContinue, Modifier.weight(1f), height = 64.dp)
    }) {
        Text(S.StillHereBody.t(secondsLeft), fontSize = 22.sp, color = K.p.sale, fontWeight = FontWeight.Medium)
    }
}

// ------------------------------------------------------------------ Obsługa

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
    KDialog(title.t(), onDismiss, width = 460.dp, icon = Ic.help) {
        Text(subtitle.t(), fontSize = 17.sp, color = K.p.ink2)
        Display("●".repeat(pin.length), S.PinPlaceholder.t())
        if (error) NoticeStrip(S.PinWrong.t(), NoticeKind.Error)
        Keypad(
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
            keyHeight = 54.dp,
        )
        Text(S.PinHintPanel.t() + if (showDefaultPin) "\nDomyślny PIN kierownika: ${DefaultCatalog.DEFAULT_PIN} (zmień go w panelu → Pracownicy)" else "",
            fontSize = 14.sp, color = K.p.ink2)
    }
}

/** Panel obsługi na kasie — po wpisaniu PIN-u przy „Pomoc” (dla pracownika, po polsku). */
@Composable
private fun StaffPanel(vm: KasaViewModel) {
    val who = vm.staffEmployee ?: return
    val s = vm.settings
    val p = K.p
    KDialog("Panel obsługi", vm::closeStaffPanel, width = 620.dp, icon = Ic.settings, actions = {
        KButton("Zamknij panel", vm::closeStaffPanel, Modifier.weight(1f), kind = BtnKind.Secondary)
    }) {
        Text("Zalogowano: ${who.name} (${who.role.label}) · ${s.kioskName}", fontSize = 15.sp, color = p.ink2)
        if (vm.needsAgeCheck) KButton("Potwierdź wiek klienta (18+)", vm::staffVerifyAge, Modifier.fillMaxWidth(), icon = Ic.badgeCheck)
        if (vm.closedNow) KButton("Otwórz kasę mimo godzin otwarcia (do końca dnia)", vm::staffOpenOutsideHours, Modifier.fillMaxWidth(), icon = Ic.unlock)
        KButton("Czyszczenie ekranu (dotyk wyłączony na ${s.num(Opt.CleaningSeconds)} s)", { vm.startCleaning(who.name) }, Modifier.fillMaxWidth(),
            kind = BtnKind.Secondary, icon = Ic.eraser)
        SettingSwitch(Ic.flag, "Tryb demonstracyjny", "Zakupy bez płatności, nie liczą się do utargu", s.demoMode) { vm.setDemoMode(it, who, "kasa") }
        SettingSwitch(Ic.volume, "Komunikaty głosowe", "Kasa mówi, co robić na kolejnych etapach", s.voiceEnabled) { vm.setVoice(it, who, "kasa") }
        SettingSwitch(Ic.baby, "Tryb dla dzieci", "Zadania zakupowe, portfel z kieszonkowym, naklejki i gry", s.kidsMode) { vm.setKidsMode(it, who, "kasa") }
        SettingSwitch(Ic.users, "Kasa pracownika", "Kasjer obsługuje klienta: tabela pozycji, klawiatura, karta i gotówka", s.kioskMode == "cashier") {
            vm.closeStaffPanel()
            vm.setKioskMode(it, who, "kasa")
        }
        SettingSwitch(Ic.pin, "Przypnij aplikację", "Klient nie wyjdzie z kasy przyciskiem „wstecz” ani „ekran główny”", s.on(Opt.PinScreen)) { on ->
            vm.updateSettings(who, if (on) "Przypięto aplikację kasy" else "Odpięto aplikację kasy") {
                it.copy(opts = it.opts + (Opt.PinScreen.key to on))
            }
        }
        if (s.kidsMode) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("Portfel: ${formatPrice(vm.shop.kids.wallet)}", fontSize = 17.sp, modifier = Modifier.weight(1f))
                KButton("+10 zł", { vm.kidsAddMoney(1000, who, "kasa") }, kind = BtnKind.Secondary, height = 44.dp, fontSize = 15.sp)
                KButton("Ustaw 50 zł", { vm.kidsSetWallet(5000, who, "kasa") }, kind = BtnKind.Secondary, height = 44.dp, fontSize = 15.sp)
            }
        }
        HLine()
        val idle = vm.lines.isEmpty() && vm.screen != Screen.Payment
        KButton("Naucz kasę rozpoznawać owoce i warzywa", { vm.startTeaching(who) }, Modifier.fillMaxWidth(), kind = BtnKind.Secondary,
            icon = Ic.camera, enabled = idle, center = false)
        KButton("Inwentaryzacja (liczenie towaru)", vm::startInventory, Modifier.fillMaxWidth(), kind = BtnKind.Secondary, icon = Ic.clipboard,
            enabled = idle, center = false)
        KButton("Włącz tryb awarii (kasa nieczynna)", { vm.setOutOfOrder(true, who, "kasa") }, Modifier.fillMaxWidth(), kind = BtnKind.Secondary,
            icon = Ic.construction, center = false)
        KButton("Anuluj całą transakcję", vm::staffCancelTransaction, Modifier.fillMaxWidth(), kind = BtnKind.Danger, icon = Ic.xCircle,
            enabled = vm.lines.isNotEmpty(), center = false)
        Text(vm.panelAddress?.let { "Panel na laptopie: $it" + if (vm.panelsConnected > 0) " (połączono)" else "" } ?: "Panel na laptopie: tablet nie ma Wi-Fi",
            fontSize = 14.sp, color = p.ink2)
    }
}

@Composable
private fun SettingSwitch(icon: ImageVector, title: String, subtitle: String, checked: Boolean, onChange: (Boolean) -> Unit) {
    val p = K.p
    Row(Modifier.fillMaxWidth().heightIn(min = 56.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        KIcon(icon, size = 24.dp, tint = p.ink2)
        Column(Modifier.weight(1f)) {
            Text(title, fontSize = 17.sp, fontWeight = FontWeight.Medium)
            Text(subtitle, fontSize = 14.sp, color = p.ink2)
        }
        Switch(checked = checked, onCheckedChange = onChange,
            colors = SwitchDefaults.colors(checkedTrackColor = p.brand, checkedThumbColor = p.onBrand))
    }
}

@Composable
private fun BagsDialog(vm: KasaViewModel) {
    val bags = vm.shop.products.all.filter { it.isBag && !it.withdrawn }
    val p = K.p
    KDialog(S.BagsTitle.t(), vm::dismissBags, width = 640.dp, icon = Ic.bag, actions = {
        KButton(S.NoThanks.t(), vm::closeBagsAndPay, Modifier.weight(1f), kind = BtnKind.Secondary)
        KButton(S.GoToPayment.t(), vm::closeBagsAndPay, Modifier.weight(1f), kind = BtnKind.Pay)
    }) {
        val bagPoints = vm.settings.num(Opt.OwnBagPoints)
        if (bagPoints > 0) {
            KButton(if (vm.loyaltyActive) S.OwnBag.t(bagPoints) else S.OwnBagNoCard.t(), vm::useOwnBag, Modifier.fillMaxWidth(),
                kind = BtnKind.Secondary, icon = Ic.recycle, height = 52.dp)
            Spacer(Modifier.height(12.dp))
        }
        Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
            bags.forEach { bag ->
                val count = vm.lines.firstOrNull { it.product.code == bag.code && !it.isSpecial }?.quantity ?: 0
                Panel(Modifier.weight(1f), padding = PaddingValues(16.dp)) {
                    ProductPicture(bag, 64.dp)
                    Spacer(Modifier.height(8.dp))
                    Text(bag.name, fontSize = 17.sp, fontWeight = FontWeight.Medium)
                    Money(bag.price, size = 17.sp, color = p.ink2)
                    Spacer(Modifier.height(10.dp))
                    KButton(if (count == 0) S.Add.t() else S.AddBagHave.t(count), { vm.addBag(bag) }, Modifier.fillMaxWidth(), icon = Ic.plus, height = 48.dp,
                        fontSize = 16.sp)
                }
            }
        }
    }
}

/** Bon kaucyjny z kodem kreskowym — klient robi zdjęcie i skanuje je przy kolejnych zakupach. */
@Composable
private fun IssuedVoucherDialog(voucher: Voucher, onUseNow: () -> Unit, onKeep: () -> Unit) {
    KDialog(S.VoucherTitle.t(voucher.number), onKeep, width = 600.dp, icon = Ic.ticket, actions = {
        KButton(S.VoucherKeep.t(), onKeep, Modifier.weight(1f), kind = BtnKind.Secondary)
        KButton(S.VoucherUseNow.t(), onUseNow, Modifier.weight(1f), kind = BtnKind.Pay)
    }) {
        Text(S.VoucherContainers.t(voucher.containers), fontSize = 16.sp, color = K.p.ink2)
        Money(voucher.amount, size = 44.sp, weight = FontWeight.SemiBold, color = K.p.ok)
        BarcodeImage(voucher.code, Modifier.fillMaxWidth().height(120.dp))
        Text(voucher.code, fontFamily = PlexMono, fontSize = 18.sp)
        Text(S.VoucherPhotoHint.t(), fontSize = 15.sp)
    }
}

/** Wpisanie ilości (sztuki albo kilogramy w gramach) — inwentaryzacja. */
@Composable
fun AmountDialog(title: String, subtitle: String, weighed: Boolean, initial: Double?, onConfirm: (Double) -> Unit, onDismiss: () -> Unit) {
    var typed by remember(title) { mutableStateOf("") }
    val value: Double? = typed.toLongOrNull()?.let { if (weighed) it / 1000.0 else it.toDouble() }
    KDialog(title, onDismiss, width = 460.dp, icon = Ic.scale, actions = {
        KButton("Anuluj", onDismiss, Modifier.weight(1f), kind = BtnKind.Secondary)
        KButton("Zapisz", { value?.let(onConfirm) }, Modifier.weight(1f), enabled = value != null)
    }) {
        Text(subtitle, fontSize = 16.sp, color = K.p.ink2)
        if (initial != null) Text("Teraz policzone: " + if (weighed) formatWeight((initial * 1000).roundToInt()) else "${initial.roundToInt()} szt.")
        Display(when {
            typed.isEmpty() -> ""
            weighed -> formatWeight(typed.toIntOrNull() ?: 0)
            else -> "$typed szt."
        }, if (weighed) "gramy" else "sztuki")
        Keypad(onDigit = { if (typed.length < 7) typed += it }, onBackspace = { typed = typed.dropLast(1) }, onClear = { typed = "" }, keyHeight = 52.dp)
    }
}

// ------------------------------------------------------------------ Nowe okienka klienta

@Composable
private fun AccessibilityDialog(vm: KasaViewModel) {
    KDialog(S.A11yTitle.t(), vm::closeAccessibility, width = 620.dp, icon = Ic.accessibility, actions = {
        KButton(S.Close.t(), vm::closeAccessibility, Modifier.weight(1f))
    }) {
        A11yRow(Ic.textSize, S.A11yLargeText.t(), vm.largeText, vm::toggleLargeText)
        A11yRow(Ic.contrast, S.A11yContrast.t(), vm.highContrast, vm::toggleHighContrast)
        A11yRow(Ic.moveDown, S.A11yLow.t(), vm.lowMode, vm::toggleLowMode)
        A11yRow(Ic.volume, S.A11ySlowVoice.t(), vm.slowVoice, vm::toggleSlowVoice)
        KButton(S.A11yRepeat.t(), vm::repeatSpeech, Modifier.fillMaxWidth(), kind = BtnKind.Secondary, icon = Ic.rotate)
        Text(S.A11yHint.t(), fontSize = 15.sp, color = K.p.ink2)
    }
}

@Composable
private fun A11yRow(icon: ImageVector, label: String, on: Boolean, onClick: () -> Unit) {
    val p = K.p
    Row(
        Modifier.fillMaxWidth().height(64.dp).clip(RoundedCornerShape(K.radius)).background(if (on) p.brandSoft else p.panel)
            .border(1.dp, if (on) p.brand else p.lineStrong, RoundedCornerShape(K.radius)).clickable(onClick = onClick).padding(horizontal = 18.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        KIcon(icon, size = 28.dp, tint = if (on) p.brand else p.ink2)
        Text(label, fontSize = 19.sp, fontWeight = FontWeight.Medium, modifier = Modifier.weight(1f))
        KIcon(if (on) Ic.squareCheck else Ic.square, size = 28.dp, tint = if (on) p.brand else p.ink3)
    }
}

/** „Sprawdź cenę” albo „Saldo karty podarunkowej”: kamera, klawiatura i wynik. */
@Composable
private fun CheckDialog(vm: KasaViewModel, mode: CheckMode) {
    val p = K.p
    var typed by remember(mode) { mutableStateOf("") }
    KDialog(if (mode == CheckMode.Price) S.PriceCheck.t() else S.GiftCheck.t(), vm::closeCheck, width = 900.dp,
        icon = if (mode == CheckMode.Price) Ic.tag else Ic.gift, scroll = false) {
        Row(horizontalArrangement = Arrangement.spacedBy(20.dp)) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text(if (mode == CheckMode.Price) S.PriceCheckHint.t() else S.GiftCheckHint.t(), fontSize = 16.sp, color = p.ink2)
                CameraBox(onCode = vm::onCameraCode, hint = S.CameraHint.t(), useFrontCamera = vm.useFrontCamera,
                    onToggleCamera = { vm.useFrontCamera = !vm.useFrontCamera }, modifier = Modifier.fillMaxWidth().height(260.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                    Display(typed, S.OrTypeCode.t(), Modifier.weight(1f), height = 52.dp, size = 22.sp)
                    KButton("OK", { vm.checkCode(typed); typed = "" }, enabled = typed.length >= 4, height = 52.dp)
                }
                Keypad(onDigit = { if (typed.length < 14) typed += it }, onBackspace = { typed = typed.dropLast(1) }, onClear = { typed = "" }, keyHeight = 44.dp)
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                vm.checkMissing?.let { NoticeStrip(S.PriceCheckUnknown.t(it), NoticeKind.Error) }
                if (mode == CheckMode.Price) vm.checkProduct?.let { ProductFacts(vm, it) }
                if (mode == CheckMode.GiftCard) vm.checkGiftCard?.let { g ->
                    Panel(padding = PaddingValues(20.dp)) {
                        Text(S.GiftCardRow.t(g.number), fontSize = 18.sp, color = p.ink2)
                        Text(S.GiftBalance.t(formatPrice(g.balance)), fontSize = 34.sp, fontWeight = FontWeight.SemiBold)
                        Text(S.GiftInitial.t(formatPrice(g.initial)), fontSize = 16.sp, color = p.ink2)
                        g.lastUsedAt?.let { Text(S.GiftLastUsed.t(pl.mostudio.kasa.data.Dates.dateTime(it)), fontSize = 16.sp, color = p.ink2) }
                    }
                }
                if (mode == CheckMode.GiftCard && vm.settings.on(Opt.GiftCardSales) && vm.screen == Screen.Shopping) {
                    KButton(S.GiftSale.t(), { vm.closeCheck(); vm.openGiftSale() }, Modifier.fillMaxWidth(), kind = BtnKind.Secondary, icon = Ic.gift)
                }
            }
        }
    }
}

/** Najważniejsze informacje o produkcie: cena, cena za kg/l, promocja, alergeny, miejsce w sklepie. */
@Composable
private fun ProductFacts(vm: KasaViewModel, product: Product) {
    val p = K.p
    Panel(padding = PaddingValues(18.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            ProductPicture(product, 72.dp)
            Column(Modifier.weight(1f)) {
                Text(product.name, fontSize = 21.sp, fontWeight = FontWeight.SemiBold)
                Text(S.CodeLabel.t(product.code), fontSize = 14.sp, color = p.ink3)
            }
        }
        Spacer(Modifier.height(12.dp))
        Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Text(formatPrice(product.price) + unitLabel(product.isWeighed), fontSize = 32.sp, fontWeight = FontWeight.SemiBold,
                style = TextStyle(fontFeatureSettings = TABULAR))
            product.loyaltyPrice?.let {
                Text(formatPrice(it) + " " + S.WithCard.t(), fontSize = 18.sp, color = p.sale, fontWeight = FontWeight.Medium)
            }
        }
        vm.unitPriceText(product)?.takeIf { !product.isWeighed }?.let { Text(it, fontSize = 16.sp, color = p.ink2) }
        if (product.promo != null) Tag(product.promo.label, modifier = Modifier.padding(top = 6.dp))
        ProductBadge(product, Modifier.padding(top = 6.dp))
        val running = vm.shop.promotions.all.filter { it.isRunning(System.currentTimeMillis()) && it.appliesTo(product) }
        running.forEach { Tag(it.name + " (" + it.describe + ")", modifier = Modifier.padding(top = 6.dp)) }
        Spacer(Modifier.height(10.dp))
        HLine()
        Spacer(Modifier.height(10.dp))
        FactRow(Ic.shield, S.Allergens.t(), if (product.allergens.isEmpty()) S.NoAllergens.t() else product.allergens.joinToString(", ") { vm.allergenName(it) },
            warn = product.allergens.any { it in vm.myAllergens })
        if (product.location.isNotBlank()) FactRow(Ic.mapPin, S.Location.t(), product.location)
        if (product.category.isNotBlank()) FactRow(Ic.layers, S.Category.t(), product.category)
        FactRow(Ic.boxes, if (product.stock > 0) S.InStock.t(formatAmount(product.stock, product.isWeighed)) else S.OutOfStock.t(), "")
        FactRow(Ic.percent, S.VatRate.t(), if (product.vat == pl.mostudio.kasa.data.Vat.Z) "—" else "${product.vat.letter} ${product.vat.percent}%")
        if (product.deposit > 0) FactRow(Ic.recycle, S.DepositsLine.t(), "+" + formatPrice(product.deposit))
        if (product.ageRestricted) FactRow(Ic.badgeCheck, S.AgeOnly.t(), "18+")
        vm.cheaperAlternative(product)?.let { alt ->
            FactRow(Ic.tag, S.CheaperAlt.t(), alt.name + " · " + (vm.unitPriceText(alt) ?: formatPrice(alt.price)))
        }
    }
}

@Composable
private fun FactRow(icon: ImageVector, label: String, value: String, warn: Boolean = false) {
    val p = K.p
    Row(Modifier.fillMaxWidth().padding(vertical = 4.dp), verticalAlignment = Alignment.Top, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        KIcon(icon, size = 20.dp, tint = if (warn) p.warn else p.ink2)
        Text(label, fontSize = 16.sp, color = p.ink2, modifier = Modifier.width(150.dp))
        Text(value, fontSize = 16.sp, fontWeight = FontWeight.Medium, color = if (warn) p.warn else p.ink, modifier = Modifier.weight(1f))
    }
}

@Composable
private fun ProductInfoDialog(vm: KasaViewModel, product: Product) {
    KDialog(S.ProductInfo.t(), vm::closeProductInfo, width = 600.dp, icon = Ic.info, actions = {
        KButton(S.Close.t(), vm::closeProductInfo, Modifier.weight(1f), kind = BtnKind.Secondary)
        if (!product.withdrawn) KButton(S.ReportPrice.t(), { vm.reportShelfPrice(product) }, Modifier.weight(1f), kind = BtnKind.Ghost, icon = Ic.tag)
        if (vm.screen == Screen.Shopping && !product.withdrawn) {
            KButton(S.Add.t(), { vm.closeProductInfo(); vm.selectProduct(product) }, Modifier.weight(1f), icon = Ic.plus)
        }
    }) {
        ProductFacts(vm, vm.shownProduct(product))
    }
}

@Composable
private fun AllergensDialog(vm: KasaViewModel) {
    KDialog(S.MyAllergens.t(), vm::closeAllergens, width = 760.dp, icon = Ic.shield, actions = {
        KButton(S.Save.t(), vm::closeAllergens, Modifier.weight(1f))
    }) {
        Text(S.MyAllergensHint.t(), fontSize = 16.sp, color = K.p.ink2)
        Allergen.entries.chunked(3).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                row.forEach { a ->
                    val on = a in vm.myAllergens
                    KButton(vm.allergenName(a), { vm.toggleAllergen(a) }, Modifier.weight(1f), kind = if (on) BtnKind.Primary else BtnKind.Secondary,
                        icon = if (on) Ic.check else null, height = 52.dp, fontSize = 16.sp)
                }
                repeat(3 - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

@Composable
private fun AllergenAlertDialog(vm: KasaViewModel, product: Product, hit: Set<Allergen>) {
    KDialog(S.AllergenAlertTitle.t(), null, width = 560.dp, icon = Ic.alert, actions = {
        KButton(S.AllergenRemove.t(), { vm.answerAllergen(keep = false) }, Modifier.weight(1f), kind = BtnKind.Danger)
        KButton(S.AllergenKeep.t(), { vm.answerAllergen(keep = true) }, Modifier.weight(1f), kind = BtnKind.Secondary)
    }) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            ProductPicture(product, 64.dp)
            Text(S.AllergenAlertBody.t(product.name, hit.joinToString(", ") { vm.allergenName(it) }), fontSize = 20.sp, fontWeight = FontWeight.Medium,
                modifier = Modifier.weight(1f))
        }
    }
}

@Composable
private fun BudgetDialog(vm: KasaViewModel) {
    var text by remember { mutableStateOf("") }
    KDialog(S.BudgetTitle.t(), vm::closeBudget, width = 520.dp, icon = Ic.wallet, actions = {
        KButton(S.BudgetClear.t(), { vm.applyBudget(null) }, Modifier.weight(1f), kind = BtnKind.Secondary)
        KButton(S.Save.t(), { vm.applyBudget(text.toIntOrNull()?.times(100)) }, Modifier.weight(1f), enabled = (text.toIntOrNull() ?: 0) > 0)
    }) {
        Text(S.BudgetHint.t(), fontSize = 16.sp, color = K.p.ink2)
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            listOf(20, 50, 100, 200).forEach { zl -> KButton("$zl zł", { vm.applyBudget(zl * 100) }, Modifier.weight(1f), kind = BtnKind.Secondary, height = 52.dp) }
        }
        Display(if (text.isEmpty()) "" else "$text zł", "0 zł")
        Keypad(onDigit = { if (text.length < 4) text += it }, onBackspace = { text = text.dropLast(1) }, onClear = { text = "" }, keyHeight = 50.dp)
    }
}

@Composable
private fun DoubleScanDialog(vm: KasaViewModel, product: Product) {
    KDialog(S.DoubleScanTitle.t(), null, width = 560.dp, icon = Ic.copy, actions = {
        KButton(S.DoubleScanNo.t(), { vm.answerDoubleScan(two = false) }, Modifier.weight(1f), kind = BtnKind.Secondary)
        KButton(S.DoubleScanYes.t(), { vm.answerDoubleScan(two = true) }, Modifier.weight(1f))
    }) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            ProductPicture(product, 64.dp)
            Text(S.DoubleScanBody.t(product.name), fontSize = 20.sp, fontWeight = FontWeight.Medium, modifier = Modifier.weight(1f))
        }
    }
}

@Composable
private fun PromoCodeDialog(vm: KasaViewModel) {
    var text by remember { mutableStateOf("") }
    KDialog(S.PromoCodeTitle.t(), vm::closePromoCode, width = 520.dp, icon = Ic.ticketPercent, actions = {
        KButton(S.Cancel.t(), vm::closePromoCode, Modifier.weight(1f), kind = BtnKind.Secondary)
        KButton(S.Activate.t(), { vm.applyPromoCode(text) }, Modifier.weight(1f), enabled = text.trim().length >= 3)
    }) {
        KTextField(text, { text = it.uppercase().filter { c -> c.isLetterOrDigit() }.take(16) }, "LATO10", icon = Ic.hash, capitalize = true)
        vm.notice?.takeIf { it.isError }?.let { NoticeStrip(it.text, NoticeKind.Error) }
    }
}

@Composable
private fun GiftSaleDialog(vm: KasaViewModel) {
    KDialog(S.GiftSale.t(), vm::closeGiftSale, width = 620.dp, icon = Ic.gift) {
        Text(S.GiftSaleHint.t(), fontSize = 16.sp, color = K.p.ink2)
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            KasaViewModel.GIFT_AMOUNTS.forEach { a ->
                KButton(formatPrice(a), { vm.buyGiftCard(a) }, Modifier.weight(1f), kind = BtnKind.Secondary, height = 72.dp, fontSize = 20.sp)
            }
        }
    }
}

/** Urodziny na karcie klienta: dzień i miesiąc. */
@Composable
fun BirthdayDialog(vm: KasaViewModel, onDismiss: () -> Unit) {
    val saved = vm.customer?.birthday
    var month by remember { mutableIntStateOf(saved?.take(2)?.toIntOrNull() ?: 1) }
    var day by remember { mutableIntStateOf(saved?.takeLast(2)?.toIntOrNull() ?: 1) }
    val months = listOf("sty", "lut", "mar", "kwi", "maj", "cze", "lip", "sie", "wrz", "paź", "lis", "gru")
    KDialog(S.Birthday.t(), onDismiss, width = 640.dp, icon = Ic.cake, actions = {
        KButton(S.Cancel.t(), onDismiss, Modifier.weight(1f), kind = BtnKind.Secondary)
        KButton(S.Save.t(), { vm.setBirthday(month, day); onDismiss() }, Modifier.weight(1f))
    }) {
        Text(S.BirthdayHint.t(), fontSize = 16.sp, color = K.p.ink2)
        SectionLabel(S.Month.t())
        months.chunked(6).forEachIndexed { r, row ->
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                row.forEachIndexed { i, m ->
                    val n = r * 6 + i + 1
                    KButton(m, { month = n }, Modifier.weight(1f), kind = if (month == n) BtnKind.Primary else BtnKind.Secondary, height = 46.dp, fontSize = 15.sp)
                }
            }
        }
        SectionLabel(S.Day.t())
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            KButton("", { day = (day - 1).coerceAtLeast(1) }, kind = BtnKind.Secondary, icon = Ic.minus, height = 52.dp)
            Text("$day", fontSize = 32.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.width(60.dp), textAlign = TextAlign.Center)
            KButton("", { day = (day + 1).coerceAtMost(31) }, kind = BtnKind.Secondary, icon = Ic.plus, height = 52.dp)
        }
    }
}

// ------------------------------------------------------------------ Gry dla dzieci

@Composable
private fun KidsGameDialog(vm: KasaViewModel, game: KidsGame) {
    val p = K.p
    val title = when (game) {
        is KidsGame.ChangeGame -> S.GameChange.t()
        is KidsGame.SumGame -> S.GameSum.t()
        is KidsGame.CheaperGame -> S.GameCheaper.t()
    }
    val ok = when (game) {
        is KidsGame.ChangeGame -> game.ok
        is KidsGame.SumGame -> game.ok
        is KidsGame.CheaperGame -> game.ok
    }
    KDialog(title, vm::closeKidsGame, width = 860.dp, icon = Ic.gamepad, actions = {
        Text(S.GameScore.t(vm.kidsGameScore), fontSize = 16.sp, color = p.ink2, modifier = Modifier.weight(1f).padding(top = 14.dp))
        if (game !is KidsGame.CheaperGame) KButton(S.GameCheck.t(), vm::gameCheck, kind = BtnKind.Primary, enabled = ok != true)
        KButton(S.GameNext.t(), vm::nextKidsGame, kind = BtnKind.Secondary, icon = Ic.next)
    }) {
        when (game) {
            is KidsGame.ChangeGame -> {
                val q = game.q
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                    Pictogram(pl.mostudio.kasa.ui.icons.Pictograms.keyFor(q.productKey, q.productName), 64.dp, tint = p.brand)
                    Text(S.GameChangeQuestion.t(q.productName, formatPrice(q.price), formatPrice(q.paid)), fontSize = 22.sp, fontWeight = FontWeight.Medium,
                        modifier = Modifier.weight(1f))
                }
                Text(S.GameYourChange.t(formatPrice(game.picked.cashTotal())), fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                    listOf(Denomination.N10, Denomination.N20).forEach { d -> Banknote(d, Modifier.width(150.dp)) { vm.gamePickCoin(d) } }
                    listOf(Denomination.C5, Denomination.C2, Denomination.C1).forEach { d -> Coin(d, 70.dp) { vm.gamePickCoin(d) } }
                    KButton("C", vm::gameClear, kind = BtnKind.Secondary, height = 56.dp)
                }
            }
            is KidsGame.SumGame -> {
                Text(S.GameSumQuestion.t(), fontSize = 22.sp, fontWeight = FontWeight.Medium)
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    game.q.items.forEach { (name, key, price) ->
                        Panel(Modifier.weight(1f), padding = PaddingValues(14.dp)) {
                            Pictogram(pl.mostudio.kasa.ui.icons.Pictograms.keyFor(key, name), 48.dp, tint = p.brand)
                            Text(name, fontSize = 16.sp, maxLines = 2)
                            Text(formatPrice(price), fontSize = 22.sp, fontWeight = FontWeight.SemiBold)
                        }
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(16.dp), verticalAlignment = Alignment.Top) {
                    Display(if (game.input.isEmpty()) "" else game.input + " zł", "? zł", Modifier.width(220.dp))
                    Keypad(onDigit = vm::gameType, onBackspace = vm::gameClear, onClear = vm::gameClear, keyHeight = 44.dp, modifier = Modifier.weight(1f))
                }
            }
            is KidsGame.CheaperGame -> {
                Text(S.GameCheaperQuestion.t(game.q.name), fontSize = 22.sp, fontWeight = FontWeight.Medium)
                Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                    listOf(game.q.a, game.q.b).forEachIndexed { i, pack ->
                        val chosen = game.picked == i
                        Column(
                            Modifier.weight(1f).clip(RoundedCornerShape(K.radius)).background(if (chosen) p.brandSoft else p.panel)
                                .border(1.dp, if (chosen) p.brand else p.lineStrong, RoundedCornerShape(K.radius)).clickable { vm.gameChoose(i) }.padding(18.dp),
                            verticalArrangement = Arrangement.spacedBy(6.dp),
                        ) {
                            Pictogram(game.q.key, 56.dp, tint = p.brand)
                            Text("${game.q.name} ${pack.label}", fontSize = 20.sp, fontWeight = FontWeight.Medium)
                            Text(formatPrice(pack.price), fontSize = 28.sp, fontWeight = FontWeight.SemiBold)
                            if (game.ok == true) Text(S.GameUnitPrice.t(formatPrice((pack.perUnit).roundToInt()), pack.unit), fontSize = 16.sp, color = p.ink2)
                        }
                    }
                }
            }
        }
        when (ok) {
            true -> NoticeStrip(S.GameRight.t(), NoticeKind.Ok)
            false -> NoticeStrip(S.GameWrong.t(), NoticeKind.Warn)
            null -> Unit
        }
    }
}
