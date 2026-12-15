package pl.mostudio.kasa.ui.screens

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
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import pl.mostudio.kasa.data.Coupon
import pl.mostudio.kasa.data.CustomerStore
import pl.mostudio.kasa.data.DefaultCatalog
import pl.mostudio.kasa.data.Grosze
import pl.mostudio.kasa.data.Line
import pl.mostudio.kasa.data.Loyalty
import pl.mostudio.kasa.data.Opt
import pl.mostudio.kasa.data.Product
import pl.mostudio.kasa.data.Reward
import pl.mostudio.kasa.data.bundleLabel
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.data.on
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.ShopTab
import pl.mostudio.kasa.ui.StaffAction
import pl.mostudio.kasa.ui.i18n.Lang
import pl.mostudio.kasa.ui.i18n.LocalLang
import pl.mostudio.kasa.ui.i18n.S
import pl.mostudio.kasa.ui.i18n.t
import pl.mostudio.kasa.ui.icons.Ic
import pl.mostudio.kasa.ui.theme.K
import pl.mostudio.kasa.ui.theme.TABULAR

@Composable
fun ShoppingScreen(vm: KasaViewModel) {
    val p = K.p
    val cancel = {
        if (vm.lines.isEmpty() && vm.containers.isEmpty()) vm.resetAll()
        else vm.requestStaff(StaffAction.CancelTransaction)
    }
    Column(Modifier.fillMaxSize().background(p.bg)) {
        ScoHeader(vm)
        Row(Modifier.weight(1f).fillMaxWidth()) {
            Column(
                Modifier.weight(1.45f).fillMaxHeight().padding(start = 20.dp, top = 16.dp, end = 16.dp, bottom = 16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                ExpressBanner(vm)
                if (vm.settings.kidsMode) KidsTaskBar(vm)
                NoticeBar(vm)
                vm.closingIn?.let { NoticeStrip(S.ClosingSoon.t(it), NoticeKind.Warn) }
                vm.hint?.let { h ->
                    NoticeStrip(h, NoticeKind.Info) {
                        KButton(S.Close.t(), vm::dismissHint, kind = BtnKind.Ghost, height = 40.dp, fontSize = 14.sp)
                    }
                }
                if (vm.needsAgeCheck) {
                    NoticeStrip(S.AgeBanner.t(), NoticeKind.Warn) {
                        KButton(S.CallStaffShort.t(), { vm.requestStaff(StaffAction.VerifyAge) }, height = 44.dp, fontSize = 15.sp)
                    }
                }
                Panel(Modifier.weight(1f).fillMaxWidth(), padding = PaddingValues(18.dp)) {
                    when (vm.tab) {
                        ShopTab.Scan -> ScanHome(vm)
                        ShopTab.NoCode -> PickerPanel(vm)
                        ShopTab.Search -> SearchPanel(vm)
                        ShopTab.MyCard -> MyCardPanel(vm)
                        ShopTab.Deposit -> DepositPanel(vm)
                    }
                }
                ScoSearchBar(vm)
            }
            ReceiptPanel(vm, Modifier.weight(1f).fillMaxHeight())
        }
        BottomBar(vm, welcome = false, onCancel = cancel)
    }
}

/** Trzy flagi do wyboru języka (np. na ekranie awarii). */
@Composable
fun LanguageSwitch(vm: KasaViewModel) {
    val p = K.p
    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        Lang.entries.forEach { l ->
            Box(
                Modifier.clip(RoundedCornerShape(K.radius)).background(if (vm.lang == l) p.brandSoft else Color.Transparent)
                    .border(1.dp, if (vm.lang == l) p.brand else p.line, RoundedCornerShape(K.radius))
                    .clickable { vm.selectLanguage(l) }.padding(8.dp),
            ) { Flag(l, width = 32.dp) }
        }
    }
}

@Composable
private fun NoticeBar(vm: KasaViewModel) {
    val notice = vm.notice ?: return
    LaunchedEffect(notice) {
        delay(4000)
        vm.clearNotice(notice)
    }
    NoticeStrip(notice.text, if (notice.isError) NoticeKind.Error else NoticeKind.Ok)
}

// ------------------------------------------------------------------ Szukaj

@Composable
private fun SearchPanel(vm: KasaViewModel) {
    val p = K.p
    val lang = LocalLang.current
    val all = vm.shop.products.all
    var query by rememberSaveable { mutableStateOf("") }
    val results = remember(query, all) {
        val q = query.trim()
        val list = all.filter { !it.isBag && !it.withdrawn }
        if (q.isEmpty()) list.sortedBy { it.name }
        else list.filter { it.name.contains(q, ignoreCase = true) || it.code.startsWith(q) || it.category.contains(q, ignoreCase = true) }
    }
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        KTextField(query, { query = it }, S.SearchPlaceholder.t(), icon = Ic.search)
        val code = query.trim()
        if (code.length >= 4 && code.all { it.isDigit() }) {
            KButton(S.ScoAddCode.t(code), { if (vm.enterCode(code)) query = "" }, Modifier.fillMaxWidth(), icon = Ic.plus)
        }
        LazyColumn(verticalArrangement = Arrangement.spacedBy(0.dp)) {
            items(results, key = { it.code }) { pr ->
                val shown = vm.shownProduct(pr)
                Row(
                    Modifier.fillMaxWidth().clickable { vm.selectProduct(pr) }.padding(vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(14.dp),
                ) {
                    ProductPicture(pr, 48.dp)
                    Column(Modifier.weight(1f)) {
                        Text(pr.name, fontSize = 18.sp, fontWeight = FontWeight.Medium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text(listOfNotNull(S.CodeLabel.t(pr.code), pr.location.takeIf { it.isNotBlank() }).joinToString(" · "),
                            fontSize = 14.sp, color = p.ink3, maxLines = 1)
                        ProductBadge(pr, Modifier.padding(top = 2.dp))
                    }
                    Column(horizontalAlignment = Alignment.End) {
                        Text(formatPrice(shown.price) + unitLabel(pr.isWeighed, lang), fontSize = 18.sp, fontWeight = FontWeight.SemiBold,
                            style = TextStyle(fontFeatureSettings = TABULAR))
                        vm.unitPriceText(pr)?.takeIf { !pr.isWeighed }?.let { Text(it, fontSize = 13.sp, color = p.ink3) }
                    }
                    Box(Modifier.size(44.dp).clip(RoundedCornerShape(K.radius)).clickable { vm.showProductInfo(pr) }, contentAlignment = Alignment.Center) {
                        KIcon(Ic.info, size = 22.dp, tint = p.ink2)
                    }
                }
                HLine()
            }
        }
    }
}

/** Pole tekstowe w stylu kasy. */
@Composable
fun KTextField(value: String, onChange: (String) -> Unit, placeholder: String, icon: ImageVector? = null, modifier: Modifier = Modifier,
               capitalize: Boolean = false) {
    val p = K.p
    OutlinedTextField(
        value = value,
        onValueChange = onChange,
        singleLine = true,
        placeholder = { Text(placeholder, fontSize = 18.sp) },
        leadingIcon = icon?.let { { KIcon(it, size = 22.dp, tint = p.ink2) } },
        textStyle = TextStyle(fontSize = 20.sp, color = p.ink),
        shape = RoundedCornerShape(K.radius),
        keyboardOptions = KeyboardOptions(capitalization = if (capitalize) KeyboardCapitalization.Characters else KeyboardCapitalization.None),
        colors = OutlinedTextFieldDefaults.colors(focusedBorderColor = p.brand, unfocusedBorderColor = p.lineStrong,
            focusedContainerColor = p.panel, unfocusedContainerColor = p.panel),
        modifier = modifier.fillMaxWidth(),
    )
}

// ------------------------------------------------------------------ Moja karta

@Composable
private fun MyCardPanel(vm: KasaViewModel) {
    val p = K.p
    if (!vm.loyaltyActive) {
        var phone by rememberSaveable { mutableStateOf("") }
        Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(24.dp)) {
            Column(Modifier.weight(1f).fillMaxHeight().verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(14.dp)) {
                LoyaltyCardGraphic(vm, phone = null, points = null)
                Text(S.CardAdd.t(), fontSize = 22.sp, fontWeight = FontWeight.SemiBold)
                Benefit(Ic.tag, S.Benefit1.t())
                Benefit(Ic.star, S.Benefit2.t(vm.settings.pointsPerZloty))
                Benefit(Ic.ticketPercent, S.Benefit3.t())
                Benefit(Ic.phone, S.Benefit4.t(CustomerStore.WELCOME_BONUS))
            }
            BoxWithConstraints(Modifier.width(300.dp).fillMaxHeight()) {
                val keyHeight = ((maxHeight - 250.dp) / 4).coerceIn(44.dp, 62.dp)
                Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text(S.PhoneNumber.t(), fontSize = 18.sp, fontWeight = FontWeight.Medium)
                    Display(phone.chunked(3).joinToString(" "), S.PhonePlaceholder.t())
                    Keypad(onDigit = { if (phone.length < 9) phone += it }, onBackspace = { phone = phone.dropLast(1) }, onClear = { phone = "" },
                        keyHeight = keyHeight)
                    KButton(S.AddCard.t(), { vm.activateLoyalty(phone); phone = "" }, Modifier.fillMaxWidth(), enabled = phone.length == 9)
                    KButton("+380 · +49 · +44 …", vm::openLoyalty, Modifier.fillMaxWidth(), kind = BtnKind.Ghost, icon = Ic.globe, height = 48.dp,
                        fontSize = 16.sp)
                }
            }
        }
        return
    }
    val lang = LocalLang.current
    Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(24.dp)) {
        Column(Modifier.weight(1f).fillMaxHeight().verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            LoyaltyCardGraphic(vm, phone = vm.loyaltyPhone, points = vm.availablePoints)
            if (vm.birthdayToday) NoticeStrip(S.BirthdayToday.t(), NoticeKind.Ok)
            Panel(padding = PaddingValues(16.dp)) {
                Text(S.Savings.t(), fontSize = 16.sp, color = p.ink2)
                Money(vm.totals.discount, size = 30.sp, weight = FontWeight.SemiBold, color = p.ok)
                if (vm.pointsToEarn > 0) Text(S.PointsWillEarn.t(vm.pointsToEarn), fontSize = 16.sp)
                if (vm.reservedPoints > 0) Text(S.PointsReserved.t(vm.reservedPoints), fontSize = 14.sp, color = p.ink2)
                vm.customerTier?.let { tier ->
                    Spacer(Modifier.height(6.dp))
                    Text(S.TierLabel.t(tier.label) + " · " + S.TierMultiplier.t(tier.multiplier.toString().removeSuffix(".0").replace('.', ',')),
                        fontSize = 15.sp, color = p.ink2)
                }
                if (vm.doublePointsToday) Text(S.DoublePoints.t(), fontSize = 15.sp, color = p.ok, fontWeight = FontWeight.Medium)
            }
            StampsCard(vm)
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                KButton(S.PromoCode.t(), vm::openPromoCode, Modifier.weight(1f), kind = BtnKind.Secondary, icon = Ic.ticketPercent, height = 52.dp, fontSize = 15.sp)
                KButton(S.Birthday.t(), { showBirthday.value = true }, Modifier.weight(1f), kind = BtnKind.Secondary, icon = Ic.cake, height = 52.dp, fontSize = 15.sp)
            }
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                if (vm.settings.on(Opt.AllergenWarnings)) {
                    KButton(S.MyAllergens.t() + if (vm.myAllergens.isNotEmpty()) " (${vm.myAllergens.size})" else "", vm::openAllergens, Modifier.weight(1f),
                        kind = BtnKind.Secondary, icon = Ic.shield, height = 52.dp, fontSize = 15.sp)
                }
                if (vm.settings.on(Opt.Budget)) {
                    KButton(vm.budget?.let { S.BudgetSet.t(formatPrice(it)) } ?: S.Budget.t(), vm::openBudget, Modifier.weight(1f),
                        kind = BtnKind.Secondary, icon = Ic.wallet, height = 52.dp, fontSize = 15.sp)
                }
            }
            vm.nextReward?.let { (name, missing) ->
                Text(S.NextReward.t(name, missing),
                    fontSize = 15.sp, color = p.ink2)
            }
            if (vm.customerSavedYear > 0) NoticeStrip(S.MySavedYear.t(formatPrice(vm.customerSavedYear)), NoticeKind.Ok)
            if (vm.customerFavorites.isNotEmpty()) {
                SectionLabel(S.MyFavorites.t())
                vm.customerFavorites.chunked(2).forEach { row ->
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        row.forEach { fav ->
                            KButton(fav.name, { vm.selectProduct(fav) }, Modifier.weight(1f), kind = BtnKind.Secondary, icon = Ic.plus, height = 48.dp,
                                fontSize = 14.sp)
                        }
                        if (row.size == 1) Spacer(Modifier.weight(1f))
                    }
                }
            }
            if (vm.customerHistory.isNotEmpty()) {
                SectionLabel(S.MyHistory.t())
                vm.customerHistory.forEach { sale ->
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        Column(Modifier.weight(1f)) {
                            Text(pl.mostudio.kasa.data.Dates.dayKey(sale.timestamp) + " · nr " + sale.number, fontSize = 15.sp, fontWeight = FontWeight.Medium)
                            Text(sale.items.take(3).joinToString(", ") { it.name } + if (sale.items.size > 3) " …" else "", fontSize = 13.sp,
                                color = p.ink2, maxLines = 1)
                        }
                        Money(sale.toPay, size = 16.sp)
                        KButton(S.AddAgain.t(), { vm.addAgain(sale) }, kind = BtnKind.Ghost, icon = Ic.rotate, height = 40.dp, fontSize = 13.sp)
                    }
                }
            }
            Text(S.CouponScanHint.t(), fontSize = 14.sp, color = p.ink2)
        }
        LazyColumn(Modifier.weight(1.15f).fillMaxHeight(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            if (vm.namedCoupons.isNotEmpty()) {
                item { SectionLabel(S.NamedCoupons.t()) }
                items(vm.namedCoupons, key = { "n" + it.code }) { ic ->
                    val c = ic.toCoupon()
                    val index = vm.coupons.indexOfFirst { it.code == c.code }
                    CouponRow(c, couponConditions(c, lang) + (ic.validTo?.let { " · do $it" } ?: ""), index >= 0,
                        if (index >= 0) vm.totals.coupons.getOrNull(index)?.value else null, { vm.applyCoupon(c) }, { vm.removeCoupon(c) })
                }
            }
            item { SectionLabel(S.RewardsTitle.t()) }
            items(DefaultCatalog.rewards, key = { "r" + it.id }) { r ->
                RewardRow(r, vm.rewards.any { it.id == r.id }, vm.availablePoints >= r.points, { vm.redeemReward(r) }, { vm.removeReward(r) })
            }
            item { SectionLabel(S.CouponsTitle.t(), Modifier.padding(top = 8.dp)) }
            items(DefaultCatalog.coupons, key = { "c" + it.code }) { c ->
                val index = vm.coupons.indexOfFirst { it.code == c.code }
                CouponRow(c, couponConditions(c, lang), index >= 0, if (index >= 0) vm.totals.coupons.getOrNull(index)?.value else null,
                    { vm.applyCoupon(c) }, { vm.removeCoupon(c) })
            }
        }
    }
    if (showBirthday.value) BirthdayDialog(vm) { showBirthday.value = false }
}

private val showBirthday = mutableStateOf(false)

@Composable
private fun StampsCard(vm: KasaViewModel) {
    val n = vm.stampsEvery
    if (n <= 0) return
    val p = K.p
    val have = vm.stampsNow
    Panel(padding = PaddingValues(16.dp)) {
        Text(S.Stamps.t(minOf(have, n), n), fontSize = 18.sp, fontWeight = FontWeight.SemiBold)
        Text(S.StampsHint.t(n, vm.stampsCategory), fontSize = 14.sp, color = p.ink2)
        Spacer(Modifier.height(10.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            repeat(n) { i ->
                Box(
                    Modifier.weight(1f).aspectRatio(1f).clip(RoundedCornerShape(50)).background(if (i < have) p.brand else p.field)
                        .border(1.dp, if (i < have) p.brand else p.line, RoundedCornerShape(50)),
                    contentAlignment = Alignment.Center,
                ) { if (i < have) KIcon(Ic.check, size = 14.dp, tint = p.onBrand) }
            }
        }
        if (have >= n) {
            Spacer(Modifier.height(10.dp))
            KButton(S.StampsRedeem.t(), vm::redeemStamps, Modifier.fillMaxWidth(), enabled = !vm.stampRewardTaken, icon = Ic.gift, height = 48.dp)
        }
    }
}

/** Karta klienta — płaski prostokąt w kolorze sklepu (jak plastikowa karta). */
@Composable
private fun LoyaltyCardGraphic(vm: KasaViewModel, phone: String?, points: Int?) {
    val p = K.p
    Column(
        Modifier.widthIn(max = 420.dp).fillMaxWidth().aspectRatio(1.7f).clip(RoundedCornerShape(10.dp)).background(p.brand).padding(20.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(vm.settings.storeName, color = p.onBrand, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
            KIcon(Ic.loyalty, size = 26.dp, tint = p.onBrand)
        }
        Text(S.CardTitle.t(), color = p.onBrand.copy(alpha = 0.8f), fontSize = 13.sp)
        Spacer(Modifier.weight(1f))
        Text(if (phone == null) "••• ••• •••" else "••• ••• ${phone.takeLast(3)}", color = p.onBrand, fontSize = 24.sp,
            style = TextStyle(fontFeatureSettings = TABULAR, letterSpacing = 2.sp))
        Row(verticalAlignment = Alignment.Bottom) {
            Text(if (phone == null) S.CardInactive.t() else S.CardActive.t(), color = p.onBrand.copy(alpha = 0.85f), fontSize = 15.sp,
                modifier = Modifier.weight(1f))
            if (points != null) Text(S.PointsShort.t(points), color = p.onBrand, fontSize = 22.sp, fontWeight = FontWeight.SemiBold)
        }
    }
}

@Composable
private fun Benefit(icon: ImageVector, text: String) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        KIcon(icon, size = 22.dp, tint = K.p.brand)
        Text(text, fontSize = 17.sp)
    }
}

@Composable
private fun RewardRow(reward: Reward, taken: Boolean, affordable: Boolean, onRedeem: () -> Unit, onRemove: () -> Unit) {
    val p = K.p
    Panel(padding = PaddingValues(12.dp), border = if (taken) p.brand else p.line, color = if (taken) p.brandSoft else p.panel) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            KIcon(if (reward.productCode != null) Ic.gift else Ic.badgePercent, size = 26.dp, tint = p.brand)
            Column(Modifier.weight(1f)) {
                Text(reward.name, fontSize = 17.sp, fontWeight = FontWeight.Medium)
                Text(S.PointsShort.t(reward.points), fontSize = 14.sp, color = p.ink2)
            }
            if (taken) KButton(S.Remove.t(), onRemove, kind = BtnKind.Ghost, height = 44.dp, fontSize = 15.sp)
            else KButton(S.Redeem.t(), onRedeem, enabled = affordable, height = 44.dp, fontSize = 15.sp)
        }
    }
}

@Composable
private fun CouponRow(coupon: Coupon, conditions: String, active: Boolean, value: Grosze?, onActivate: () -> Unit, onRemove: () -> Unit) {
    val p = K.p
    Panel(padding = PaddingValues(12.dp), border = if (active) p.brand else p.line, color = if (active) p.brandSoft else p.panel) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            KIcon(Ic.ticketPercent, size = 26.dp, tint = p.sale)
            Column(Modifier.weight(1f)) {
                Text(coupon.name, fontSize = 17.sp, fontWeight = FontWeight.Medium)
                Text(conditions, fontSize = 14.sp, color = p.ink2)
                if (active && value == 0) Text(S.CouponConditionNotMet.t(), fontSize = 14.sp, color = p.sale)
                if (active && value != null && value > 0) Text(S.CouponApplied.t(formatPrice(-value)), fontSize = 14.sp, color = p.ok, fontWeight = FontWeight.Medium)
            }
            if (active) KButton(S.Remove.t(), onRemove, kind = BtnKind.Ghost, height = 44.dp, fontSize = 15.sp)
            else KButton(S.Activate.t(), onActivate, height = 44.dp, fontSize = 15.sp)
        }
    }
}

// ------------------------------------------------------------------ Kaucja

@Composable
private fun DepositPanel(vm: KasaViewModel) {
    val p = K.p
    var typing by rememberSaveable { mutableStateOf(false) }
    var typed by rememberSaveable { mutableStateOf("") }
    Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(20.dp)) {
        CameraBox(
            onCode = vm::onCameraCode,
            hint = S.CameraHintDeposit.t(),
            useFrontCamera = vm.useFrontCamera,
            onToggleCamera = { vm.useFrontCamera = !vm.useFrontCamera },
            modifier = Modifier.weight(1f).fillMaxHeight(),
        )
        BoxWithConstraints(Modifier.width(300.dp).fillMaxHeight()) {
            val keyHeight = ((maxHeight - 360.dp) / 4).coerceIn(40.dp, 56.dp)
            Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Panel(padding = PaddingValues(16.dp)) {
                    Text(S.DepositReturned.t(), fontSize = 16.sp, color = p.ink2)
                    Text("${vm.containers.size}", fontSize = 48.sp, fontWeight = FontWeight.SemiBold, style = TextStyle(fontFeatureSettings = TABULAR))
                    Text("× ${formatPrice(vm.settings.depositRate)}", fontSize = 15.sp, color = p.ink2)
                    Text(S.DepositToReturn.t(formatPrice(vm.containersValue)), fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
                }
                KButton(S.IssueVoucher.t(), vm::finishDepositReturn, Modifier.fillMaxWidth(), kind = BtnKind.Pay, icon = Ic.ticket,
                    enabled = vm.containers.isNotEmpty())
                if (typing) {
                    Display(typed, S.ContainerCodePlaceholder.t(), height = 52.dp, size = 22.sp)
                    Keypad(onDigit = { if (typed.length < 14) typed += it }, onBackspace = { typed = typed.dropLast(1) }, onClear = { typed = "" },
                        keyHeight = keyHeight)
                    KButton(S.AddContainer.t(), { vm.addContainer(typed); typed = "" }, Modifier.fillMaxWidth(), kind = BtnKind.Secondary,
                        enabled = typed.isNotEmpty(), height = 48.dp)
                } else {
                    KButton(S.TypeManually.t(), { typing = true }, Modifier.fillMaxWidth(), kind = BtnKind.Ghost, icon = Ic.keyboard, height = 48.dp)
                }
                if (vm.containers.isNotEmpty()) {
                    KButton(S.ClearCounter.t(), vm::clearContainers, Modifier.fillMaxWidth(), kind = BtnKind.Danger, height = 48.dp)
                }
                Text(S.DepositHint.t(), fontSize = 14.sp, color = p.ink2)
            }
        }
    }
}

// ------------------------------------------------------------------ Koszyk (prawa strona)

@Composable
private fun ReceiptPanel(vm: KasaViewModel, modifier: Modifier) {
    val p = K.p
    val listState = rememberLazyListState()
    LaunchedEffect(vm.lastLineId, vm.lines.size) {
        val index = vm.lines.indexOfFirst { it.id == vm.lastLineId }
        if (index >= 0) listState.animateScrollToItem(index)
    }
    val totals = vm.totals
    val ctx = vm.priceContext
    var editing by rememberSaveable { mutableStateOf(false) }

    Column(modifier.background(p.panel).border(width = 1.dp, color = p.line).padding(20.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            KIcon(Ic.basket, size = 24.dp, tint = p.ink)
            Spacer(Modifier.width(10.dp))
            Text(S.ScoItems.t(vm.count), fontSize = 21.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
            KButton(if (editing) S.ScoEditDone.t() else S.ScoEditBasket.t(), { editing = !editing }, kind = BtnKind.Secondary,
                icon = if (editing) Ic.check else Ic.edit, enabled = vm.lines.isNotEmpty() || editing, height = 44.dp, fontSize = 15.sp)
        }
        vm.budget?.let { b ->
            Spacer(Modifier.height(12.dp))
            val over = totals.toPay > b
            Row {
                Text(if (over) S.BudgetOver.t(formatPrice(totals.toPay - b)) else S.BudgetLeft.t(formatPrice(b - totals.toPay)),
                    fontSize = 15.sp, color = if (over) p.sale else p.ink2, modifier = Modifier.weight(1f))
                Text(formatPrice(b), fontSize = 15.sp, color = p.ink3)
            }
            Spacer(Modifier.height(4.dp))
            Bar(totals.toPay.toFloat() / b, color = if (over) p.sale else p.brand)
        }
        Spacer(Modifier.height(10.dp))
        HLine()

        val empty = vm.lines.isEmpty() && vm.vouchers.isEmpty() && vm.coupons.isEmpty() && vm.giftCards.isEmpty() && vm.rewards.isEmpty()
        if (empty) {
            Column(Modifier.weight(1f).fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                KIcon(Ic.scan, size = 56.dp, tint = p.line)
                Spacer(Modifier.height(12.dp))
                Text(S.ScanFirst.t(), fontSize = 18.sp, color = p.ink2)
            }
        } else {
            LazyColumn(state = listState, modifier = Modifier.weight(1f)) {
                items(vm.lines, key = { it.id }) { line ->
                    ReceiptLine(
                        vm = vm,
                        line = line,
                        discounts = ctx.discounts(line),
                        total = ctx.total(line),
                        highlighted = line.id == vm.lastLineId,
                        editing = editing,
                        onPlus = { vm.increase(line) },
                        onRemove = {
                            if (line.rewardId != null) vm.removeRewardLine(line) else vm.requestStaff(StaffAction.RemoveLine(line.id))
                        },
                    )
                }
                items(totals.bundles, key = { "b" + it.label }) { b ->
                    val title = if (LocalLang.current == Lang.PL) bundleLabel(b.label) else S.BundleRow.t(b.label)
                    AdjustmentRow(Ic.layers, title, null, -b.value, null)
                }
                itemsIndexed(vm.coupons, key = { _, c -> "c" + c.code }) { i, c ->
                    val value = totals.coupons.getOrNull(i)?.value ?: 0
                    AdjustmentRow(Ic.ticketPercent, S.CouponRow.t(c.name),
                        if (value == 0) S.ConditionPrefix.t(couponConditions(c, LocalLang.current)) else null, -value,
                        if (c.code == Loyalty.BIRTHDAY_CODE) null else ({ vm.removeCoupon(c) }))
                }
                itemsIndexed(vm.rewards, key = { _, r -> "r" + r.id }) { i, r ->
                    AdjustmentRow(Ic.star, S.RewardRow.t(r.name), S.PointsShort.t(r.points), -(totals.rewards.getOrNull(i)?.value ?: 0)) { vm.removeReward(r) }
                }
                itemsIndexed(vm.vouchers, key = { _, v -> "v" + v.code }) { i, v ->
                    val used = totals.vouchers.getOrNull(i)?.value ?: 0
                    AdjustmentRow(Ic.ticket, S.VoucherRow.t(v.number), if (used < v.amount) S.VoucherRemainderNote.t(formatPrice(v.amount)) else null,
                        -used) { vm.removeVoucher(v) }
                }
                itemsIndexed(vm.giftCards, key = { _, g -> "g" + g.code }) { i, g ->
                    AdjustmentRow(Ic.gift, S.GiftCardRow.t(g.number), S.GiftBalanceNote.t(formatPrice(g.balance)),
                        -(totals.giftCards.getOrNull(i)?.value ?: 0)) { vm.removeGiftCard(g) }
                }
            }
        }

        if (vm.containers.isNotEmpty()) {
            Text(S.PendingContainers.t(vm.containers.size, formatPrice(vm.containersValue)), color = p.ok, fontSize = 15.sp,
                modifier = Modifier.padding(vertical = 6.dp))
        }
        HLine()
        Column(Modifier.padding(vertical = 12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            ScoTotalRow(S.ScoBeforeDiscounts.t(), formatPrice(totals.regular))
            if (totals.discount > 0) ScoTotalRow(S.ScoDiscount.t(), formatPrice(-totals.discount), color = p.sale)
            if (totals.deposits > 0) ScoTotalRow(S.DepositsLine.t(), formatPrice(totals.deposits))
            val paidWith = totals.voucherTotal + totals.giftCardTotal
            if (paidWith > 0) ScoTotalRow(S.VouchersLine.t(), formatPrice(-paidWith), color = p.ok)
            Spacer(Modifier.height(4.dp))
            ScoTotalRow(S.ScoSum.t(), formatPrice(totals.beforeDonation), big = true)
        }
        KButton(S.Pay.t(), vm::proceedToPayment, Modifier.fillMaxWidth(), kind = BtnKind.Pay, height = 76.dp, fontSize = 24.sp,
            enabled = vm.lines.isNotEmpty(), trailing = formatPrice(totals.beforeDonation), icon = Ic.card)
    }
}

@Composable
private fun ReceiptLine(
    vm: KasaViewModel,
    line: Line,
    discounts: List<Pair<String, Grosze>>,
    total: Grosze,
    highlighted: Boolean,
    editing: Boolean,
    onPlus: () -> Unit,
    onRemove: () -> Unit,
) {
    val p = K.p
    Column(
        Modifier.fillMaxWidth().background(if (highlighted) p.selected else Color.Transparent).clickable { vm.showProductInfo(line.product) }
            .padding(horizontal = 6.dp, vertical = 10.dp),
    ) {
        Row(verticalAlignment = Alignment.Top, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            ProductPicture(line.product, 40.dp)
            Column(Modifier.weight(1f)) {
                Text(line.product.name, fontSize = 17.sp, fontWeight = FontWeight.Medium, maxLines = 2, overflow = TextOverflow.Ellipsis)
                Text(line.detail(), fontSize = 14.sp, color = p.ink2, style = TextStyle(fontFeatureSettings = TABULAR))
                if (line.rewardId != null) {
                    Text(if (line.rewardId == Loyalty.STAMP_REWARD_ID) "Gratis za pieczątki" else S.Free.t(), fontSize = 14.sp, color = p.ok,
                        fontWeight = FontWeight.SemiBold)
                } else {
                    discounts.forEach { (label, amount) ->
                        Row {
                            Text(label, fontSize = 14.sp, color = p.sale, modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                            Text(formatPrice(-amount), fontSize = 14.sp, color = p.sale, style = TextStyle(fontFeatureSettings = TABULAR))
                        }
                    }
                }
                if (line.depositTotal > 0) Text(S.DepositPlus.t(formatPrice(line.depositTotal)), fontSize = 14.sp, color = p.ink2)
                if (line.product.ageRestricted) Tag("18+", modifier = Modifier.padding(top = 2.dp))
                if (line.product.allergens.any { it in vm.myAllergens }) {
                    Text(S.Allergens.t() + ": " + line.product.allergens.filter { it in vm.myAllergens }.joinToString(", ") { vm.allergenName(it) },
                        fontSize = 13.sp, color = p.warn)
                }
            }
            Column(horizontalAlignment = Alignment.End) {
                Money(total, size = 18.sp, weight = FontWeight.SemiBold)
                if (editing) {
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.padding(top = 6.dp)) {
                        if (!line.isWeighed && !line.isSpecial) SquareButton(Ic.plus, onPlus)
                        SquareButton(Ic.trash, onRemove)
                    }
                }
            }
        }
    }
    HLine()
}

@Composable
private fun SquareButton(icon: ImageVector, onClick: () -> Unit) {
    val p = K.p
    Box(
        Modifier.size(44.dp).clip(RoundedCornerShape(K.radius)).border(1.dp, p.lineStrong, RoundedCornerShape(K.radius)).clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) { KIcon(icon, size = 22.dp, tint = p.ink) }
}

@Composable
private fun AdjustmentRow(icon: ImageVector, title: String, subtitle: String?, amount: Grosze, onRemove: (() -> Unit)?) {
    val p = K.p
    Row(Modifier.fillMaxWidth().padding(horizontal = 6.dp, vertical = 10.dp), verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Box(Modifier.size(40.dp).clip(RoundedCornerShape(K.radiusSmall)).background(p.okSoft), contentAlignment = Alignment.Center) {
            KIcon(icon, size = 22.dp, tint = p.ok)
        }
        Column(Modifier.weight(1f)) {
            Text(title, fontSize = 16.sp, fontWeight = FontWeight.Medium)
            if (subtitle != null) Text(subtitle, fontSize = 13.sp, color = p.ink2)
        }
        Money(amount, size = 17.sp, color = p.ok)
        if (onRemove != null) SquareButton(Ic.trash, onRemove)
    }
    HLine()
}

