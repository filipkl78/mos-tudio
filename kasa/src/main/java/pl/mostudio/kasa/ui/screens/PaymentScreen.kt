package pl.mostudio.kasa.ui.screens

import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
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
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import pl.mostudio.kasa.data.CashierMath
import pl.mostudio.kasa.data.Opt
import pl.mostudio.kasa.data.PaymentMethod
import pl.mostudio.kasa.data.formatClock
import pl.mostudio.kasa.data.formatNip
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.data.on
import pl.mostudio.kasa.data.roundUpDonation
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.PaymentState
import pl.mostudio.kasa.ui.i18n.LocalLang
import pl.mostudio.kasa.ui.i18n.S
import pl.mostudio.kasa.ui.i18n.t
import pl.mostudio.kasa.ui.icons.Ic
import pl.mostudio.kasa.ui.theme.K
import pl.mostudio.kasa.ui.theme.TABULAR

@Composable
fun PaymentScreen(vm: KasaViewModel) {
    val p = K.p
    Column(Modifier.fillMaxSize().background(p.bg)) {
        ScoHeader(vm)
        Row(Modifier.weight(1f).fillMaxWidth()) {
            Box(Modifier.weight(1.4f).fillMaxHeight().padding(28.dp), contentAlignment = Alignment.Center) {
                when (vm.paymentState) {
                    PaymentState.ChooseMethod -> ChooseMethod(vm)
                    PaymentState.SplitAmount -> SplitAmount(vm)
                    PaymentState.WaitingForCard -> WaitingForCard(vm)
                    PaymentState.EnterPin -> PinEntry(vm)
                    PaymentState.WaitingForQr -> QrPayment(vm)
                    PaymentState.EnterBlik -> BlikEntry(vm)
                    PaymentState.InsertCash -> CashPad(vm)
                    PaymentState.CashChange -> ChangeView(vm)
                    PaymentState.Processing -> Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        CircularProgressIndicator(Modifier.size(84.dp), color = p.brand, strokeWidth = 6.dp)
                        Text(vm.paymentMessage?.t() ?: "", fontSize = 24.sp, fontWeight = FontWeight.Medium,
                            modifier = Modifier.padding(top = 24.dp), textAlign = TextAlign.Center)
                    }
                    PaymentState.Approved -> ResultMark(ok = true,
                        text = if (vm.paymentMethod == PaymentMethod.Demo) S.ApprovedDemo.t() else S.Approved.t())
                    PaymentState.Declined -> Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(20.dp)) {
                        ResultMark(ok = false, text = S.Declined.t())
                        KButton(S.TryAgain.t(), vm::retryPayment, Modifier.width(320.dp), icon = Ic.refresh)
                    }
                }
            }
            PaymentSummary(vm, Modifier.weight(1f).fillMaxHeight())
        }
    }
    if (vm.showReceiptPreview) {
        KDialog(S.ReceiptPreview.t(), vm::closeReceiptPreview, width = 480.dp, icon = Ic.receiptText) {
            ReceiptView(vm.previewRows())
        }
    }
}

@Composable
private fun ResultMark(ok: Boolean, text: String) {
    val p = K.p
    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(20.dp)) {
        Box(Modifier.size(120.dp).clip(CircleShape).background(if (ok) p.okSoft else p.saleSoft), contentAlignment = Alignment.Center) {
            KIcon(if (ok) Ic.check else Ic.close, size = 64.dp, tint = if (ok) p.ok else p.sale)
        }
        Text(text, fontSize = 28.sp, fontWeight = FontWeight.SemiBold, color = if (ok) p.ok else p.sale, textAlign = TextAlign.Center)
    }
}

@Composable
private fun PaymentSummary(vm: KasaViewModel, modifier: Modifier) {
    val p = K.p
    val t = vm.totals
    val elapsed = rememberElapsedMs(vm.startedAt)
    Column(modifier.background(p.panel).border(width = 1.dp, color = p.line).padding(28.dp).verticalScroll(rememberScrollState()),
        verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text(S.Summary.t(), fontSize = 22.sp, fontWeight = FontWeight.SemiBold)
        Text(S.ItemsAndTime.t(vm.count, formatClock(elapsed)), fontSize = 17.sp, color = p.ink2)
        HLine()
        if (t.discount > 0) SummaryRow(S.ScoDiscount.t(), formatPrice(-t.discount), p.sale)
        if (t.deposits > 0) SummaryRow(S.DepositsLine.t(), formatPrice(t.deposits))
        val paidWith = t.voucherTotal + t.giftCardTotal
        if (paidWith > 0) SummaryRow(S.VouchersLine.t(), formatPrice(-paidWith), p.ok)
        if (t.donation > 0) SummaryRow(vm.settings.charityName, "+" + formatPrice(t.donation))
        if (vm.loyaltyActive) SummaryRow(S.CardActiveLine.t(), "+" + S.PointsShort.t(vm.pointsToEarn))
        vm.buyerNip?.let { SummaryRow("NIP", formatNip(it)) }
        if (vm.settings.kidsMode) SummaryRow(S.MethodWallet.t(), formatPrice(vm.shop.kids.wallet))
        if (vm.paidParts.isNotEmpty()) {
            SectionLabel(S.SplitParts.t(), Modifier.padding(top = 6.dp))
            vm.paidParts.forEach { SummaryRow(it.label, formatPrice(it.value), p.ok) }
        }
        Spacer(Modifier.height(8.dp))
        Text(if (vm.paidParts.isEmpty()) S.ToPay.t() else S.RemainingToPay.t(), fontSize = 20.sp, color = p.ink2)
        Money(if (vm.paidParts.isEmpty()) t.toPay else vm.remainingToPay, size = 48.sp, weight = FontWeight.SemiBold)
        vm.eurText(if (vm.paidParts.isEmpty()) t.toPay else vm.remainingToPay)?.let { Text(it, fontSize = 18.sp, color = p.ink2) }
        Spacer(Modifier.height(8.dp))
        KButton(S.ReceiptPreview.t(), vm::openReceiptPreview, Modifier.fillMaxWidth(), kind = BtnKind.Secondary, icon = Ic.receiptText, height = 52.dp)
        val canGoBack = vm.paidParts.isEmpty() && vm.paymentState in setOf(PaymentState.ChooseMethod, PaymentState.EnterBlik,
            PaymentState.WaitingForCard, PaymentState.Declined, PaymentState.InsertCash, PaymentState.SplitAmount, PaymentState.WaitingForQr)
        KButton(S.BackToScanning.t(), vm::backToShopping, Modifier.fillMaxWidth(), kind = BtnKind.Secondary, icon = Ic.back,
            enabled = canGoBack, height = 52.dp)
    }
}

@Composable
private fun SummaryRow(label: String, value: String, color: androidx.compose.ui.graphics.Color = K.p.ink) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text(label, fontSize = 17.sp, color = K.p.ink2, modifier = Modifier.weight(1f))
        Text(value, fontSize = 17.sp, fontWeight = FontWeight.Medium, color = color, style = TextStyle(fontFeatureSettings = TABULAR))
    }
}

private fun methodIcon(m: PaymentMethod): ImageVector = when (m) {
    PaymentMethod.Card -> Ic.card
    PaymentMethod.Blik -> Ic.hash
    PaymentMethod.Phone -> Ic.phone
    PaymentMethod.Cash -> Ic.banknote
    PaymentMethod.Wallet -> Ic.wallet
    PaymentMethod.Demo -> Ic.flag
    PaymentMethod.Qr -> Ic.qr
    PaymentMethod.VoucherOnly -> Ic.ticket
}

@Composable
private fun ChooseMethod(vm: KasaViewModel) {
    val p = K.p
    val lang = LocalLang.current
    val methods = vm.paymentMethods
    Column(Modifier.widthIn(max = 760.dp).verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(16.dp)) {
        Text(S.ChoosePayment.t(), fontSize = 30.sp, fontWeight = FontWeight.SemiBold)
        vm.partAmount?.let { NoticeStrip(S.SplitNow.t(formatPrice(it)), NoticeKind.Info) }
        vm.paymentNote?.let { if (vm.partAmount == null) NoticeStrip(it, NoticeKind.Warn) }
        methods.chunked(3).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                row.forEach { m ->
                    Column(
                        Modifier.weight(1f).height(132.dp).clip(RoundedCornerShape(K.radius)).background(p.panel)
                            .border(1.dp, p.lineStrong, RoundedCornerShape(K.radius)).clickable { vm.choosePayment(m) }.padding(16.dp),
                        verticalArrangement = Arrangement.SpaceBetween,
                    ) {
                        KIcon(methodIcon(m), size = 36.dp, tint = if (p.highContrast) p.brand else p.brandDark)
                        Column {
                            Text(m.label(lang), fontSize = 19.sp, fontWeight = FontWeight.SemiBold)
                            if (m == PaymentMethod.Wallet) Text(formatPrice(vm.shop.kids.wallet), fontSize = 15.sp, color = p.ink2)
                        }
                    }
                }
                repeat(3 - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
        if (vm.settings.on(Opt.SplitPayment) && vm.partAmount == null && !vm.settings.kidsMode) {
            KButton(S.SplitPay.t(), vm::openSplit, kind = BtnKind.Secondary, icon = Ic.sigma, height = 52.dp)
        }
        if (vm.settings.on(Opt.ReceiptChoice)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(S.ReceiptChoiceTitle.t() + ":", fontSize = 17.sp, color = p.ink2, modifier = Modifier.padding(end = 6.dp))
                listOf("print" to S.ReceiptPrint, "email" to S.ReceiptEmail, "none" to S.ReceiptNone).forEach { (key, label) ->
                    val on = vm.receiptChoice == key
                    Text(label.t(), fontSize = 16.sp, fontWeight = if (on) FontWeight.SemiBold else FontWeight.Normal,
                        color = if (on) p.onBrand else p.ink,
                        modifier = Modifier.clip(RoundedCornerShape(K.radius)).background(if (on) p.brand else p.panel)
                            .border(1.dp, if (on) p.brand else p.lineStrong, RoundedCornerShape(K.radius))
                            .clickable { vm.chooseReceipt(key) }.padding(horizontal = 16.dp, vertical = 10.dp))
                }
            }
        }
        if (vm.settings.charityEnabled && !vm.settings.kidsMode && vm.paidParts.isEmpty()) {
            val add = if (vm.roundUp) vm.totals.donation else roundUpDonation(vm.totals.beforeDonation)
            Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(K.radius)).background(if (vm.roundUp) p.brandSoft else p.panel)
                    .border(1.dp, if (vm.roundUp) p.brand else p.lineStrong, RoundedCornerShape(K.radius)).clickable { vm.toggleRoundUp() }.padding(16.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                KIcon(Ic.heart, size = 28.dp, tint = p.sale)
                Column(Modifier.weight(1f)) {
                    Text(S.CharityTitle.t(), fontSize = 18.sp, fontWeight = FontWeight.SemiBold)
                    Text(if (vm.roundUp) S.CharityOn.t(formatPrice(add), vm.settings.charityName) else S.CharityBody.t(formatPrice(add), vm.settings.charityName),
                        fontSize = 15.sp, color = p.ink2)
                }
                KIcon(if (vm.roundUp) Ic.squareCheck else Ic.square, size = 28.dp, tint = if (vm.roundUp) p.brand else p.ink3)
            }
        }
        val nip = vm.buyerNip
        if (nip == null) {
            KButton(S.NipButton.t(), vm::openNip, kind = BtnKind.Ghost, icon = Ic.building, height = 48.dp, fontSize = 16.sp)
        } else {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(S.NipOnReceipt.t(formatNip(nip)), fontSize = 17.sp)
                KButton(S.Remove.t(), vm::clearNip, kind = BtnKind.Ghost, height = 44.dp, fontSize = 15.sp)
            }
        }
    }
}

/** Płatność dzielona: kwota tej części. */
@Composable
private fun SplitAmount(vm: KasaViewModel) {
    var text by remember { mutableStateOf("") }
    val amount = CashierMath.parseCash(text)
    Column(Modifier.width(420.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text(S.SplitTitle.t(), fontSize = 28.sp, fontWeight = FontWeight.SemiBold)
        Text(S.RemainingToPay.t() + ": " + formatPrice(vm.remainingToPay), fontSize = 18.sp, color = K.p.ink2)
        vm.paymentNote?.let { NoticeStrip(it, NoticeKind.Warn) }
        Display(if (text.isEmpty()) "" else "$text zł", "0,00 zł")
        Keypad(
            onDigit = { c ->
                val ok = when {
                    c == ',' -> text.isNotEmpty() && !text.contains(',')
                    text.contains(',') -> text.substringAfter(',').length < 2
                    else -> text.length < 6
                }
                if (ok) text += c
            },
            onBackspace = { text = text.dropLast(1) }, onClear = { text = "" }, comma = true,
        )
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            KButton(S.SplitHalf.t(), { vm.choosePartAmount((vm.remainingToPay + 1) / 2) }, Modifier.weight(1f), kind = BtnKind.Secondary)
        }
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            KButton(S.Cancel.t(), { vm.choosePartAmount(null) }, Modifier.weight(1f), kind = BtnKind.Secondary)
            KButton(S.Confirm.t(), { vm.choosePartAmount(amount) }, Modifier.weight(1f), enabled = amount != null)
        }
    }
}

@Composable
private fun WaitingForCard(vm: KasaViewModel) {
    val p = K.p
    val pulse by rememberInfiniteTransition(label = "pulse").animateFloat(0.92f, 1.06f, infiniteRepeatable(tween(800), RepeatMode.Reverse), label = "s")
    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(16.dp)) {
        Box(Modifier.size(150.dp).scale(pulse).clip(RoundedCornerShape(16.dp)).background(p.brandSoft), contentAlignment = Alignment.Center) {
            KIcon(if (vm.paymentMethod == PaymentMethod.Phone) Ic.phone else Ic.card, size = 84.dp, tint = if (p.highContrast) p.brand else p.brandDark)
        }
        Text(if (vm.paymentMethod == PaymentMethod.Phone) S.TapPhone.t() else S.TapCard.t(), fontSize = 28.sp, fontWeight = FontWeight.SemiBold,
            textAlign = TextAlign.Center)
        Text(S.Amount.t(formatPrice(vm.currentDue)), fontSize = 22.sp)
        Text(S.TerminalSimulated.t(), color = p.ink2, textAlign = TextAlign.Center, fontSize = 16.sp)
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            KButton(S.ChangeMethod.t(), vm::retryPayment, kind = BtnKind.Secondary, height = 52.dp)
            if (vm.settings.demoMode) KButton(S.TestDecline.t(), vm::simulateDecline, kind = BtnKind.Danger, height = 52.dp)
        }
    }
}

/** PIN na terminalu (kwota powyżej limitu zbliżeniowego). */
@Composable
private fun PinEntry(vm: KasaViewModel) {
    var pin by remember { mutableStateOf("") }
    Column(Modifier.width(420.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text(S.EnterPinTitle.t(), fontSize = 28.sp, fontWeight = FontWeight.SemiBold)
        Text(S.Amount.t(formatPrice(vm.currentDue)), fontSize = 20.sp)
        vm.paymentNote?.let { NoticeStrip(it, NoticeKind.Error) }
        Display("●".repeat(pin.length), "PIN")
        Keypad(onDigit = { if (pin.length < 4) pin += it }, onBackspace = { pin = pin.dropLast(1) }, onClear = { pin = "" })
        KButton("OK", { vm.submitPin(pin); pin = "" }, Modifier.fillMaxWidth(), kind = BtnKind.Pay, enabled = pin.length == 4)
        Text(S.EnterPinHint.t(), fontSize = 14.sp, color = K.p.ink2, textAlign = TextAlign.Center)
        KButton(S.ChangeMethodShort.t(), vm::retryPayment, kind = BtnKind.Ghost, height = 44.dp, fontSize = 15.sp)
    }
}

/** Płatność kodem QR: klient skanuje kod telefonem i potwierdza na stronie kasy. */
@Composable
private fun QrPayment(vm: KasaViewModel) {
    val p = K.p
    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Text(S.QrTitle.t(), fontSize = 28.sp, fontWeight = FontWeight.SemiBold)
        val url = vm.qrPaymentUrl
        Panel(padding = PaddingValues(16.dp)) {
            if (url != null) QrImage(url, Modifier.size(260.dp)) else Text(S.EReceiptNoWifi.t())
        }
        Text(S.Amount.t(formatPrice(vm.currentDue)), fontSize = 22.sp)
        Text(S.QrHint.t(), fontSize = 16.sp, color = p.ink2, textAlign = TextAlign.Center)
        KButton(S.ChangeMethod.t(), vm::retryPayment, kind = BtnKind.Secondary, height = 52.dp)
    }
}

@Composable
private fun BlikEntry(vm: KasaViewModel) {
    var code by remember { mutableStateOf("") }
    BoxWithConstraints {
        val keyHeight = ((maxHeight - 290.dp) / 4).coerceIn(44.dp, 64.dp)
        Column(Modifier.width(420.dp).verticalScroll(rememberScrollState()), horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Text(S.EnterBlik.t(), fontSize = 28.sp, fontWeight = FontWeight.SemiBold)
            Display(code.chunked(3).joinToString(" "), S.BlikPlaceholder.t(), size = 32.sp)
            Keypad(onDigit = { if (code.length < 6) code += it }, onBackspace = { code = code.dropLast(1) }, onClear = { code = "" }, keyHeight = keyHeight)
            KButton(S.PayAmount.t(formatPrice(vm.currentDue)), { vm.submitBlik(code) }, Modifier.fillMaxWidth(), kind = BtnKind.Pay, enabled = code.length == 6)
            KButton(S.ChangeMethodShort.t(), vm::retryPayment, kind = BtnKind.Ghost, height = 44.dp, fontSize = 15.sp)
            if (vm.settings.demoMode) Text(S.BlikDemoHint.t(), color = K.p.ink2, fontSize = 14.sp)
        }
    }
}
