package pl.mostudio.kasa.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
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
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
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
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import pl.mostudio.kasa.data.Coupon
import pl.mostudio.kasa.data.CustomerStore
import pl.mostudio.kasa.data.DefaultCatalog
import pl.mostudio.kasa.data.Grosze
import pl.mostudio.kasa.data.Line
import pl.mostudio.kasa.data.PriceContext
import pl.mostudio.kasa.data.Product
import pl.mostudio.kasa.data.Reward
import pl.mostudio.kasa.data.bundleLabel
import pl.mostudio.kasa.data.formatClock
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.ShopTab
import pl.mostudio.kasa.ui.StaffAction
import pl.mostudio.kasa.ui.i18n.Lang
import pl.mostudio.kasa.ui.i18n.LocalLang
import pl.mostudio.kasa.ui.i18n.S
import pl.mostudio.kasa.ui.i18n.t
import pl.mostudio.kasa.ui.theme.Amber
import pl.mostudio.kasa.ui.theme.OkGreen
import pl.mostudio.kasa.ui.theme.SaleRed

@Composable
fun ShoppingScreen(vm: KasaViewModel) {
    Row(Modifier.fillMaxSize()) {
        Column(
            Modifier
                .weight(1.45f)
                .fillMaxHeight()
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Header(vm)
            ExpressBanner(vm)
            if (vm.settings.kidsMode) KidsTaskBar(vm)
            NoticeBar(vm)
            if (vm.needsAgeCheck) AgeBanner(onCall = { vm.requestStaff(StaffAction.VerifyAge) })
            TabBar(vm)
            Box(
                Modifier
                    .weight(1f)
                    .fillMaxWidth()
            ) {
                when (vm.tab) {
                    ShopTab.Scan -> ScanPanel(vm)
                    ShopTab.NoCode -> NoCodePanel(vm)
                    ShopTab.Search -> SearchPanel(vm.shop.products.all, onPick = vm::selectProduct)
                    ShopTab.MyCard -> MyCardPanel(vm)
                    ShopTab.Deposit -> DepositPanel(vm)
                }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                OutlinedButton(onClick = { vm.requestStaff(StaffAction.Help) }, modifier = Modifier.height(48.dp)) {
                    Text(S.CallStaff.t())
                }
                Box(Modifier.weight(1f))
                TextButton(
                    onClick = {
                        if (vm.lines.isEmpty() && vm.containers.isEmpty()) vm.resetAll()
                        else vm.requestStaff(StaffAction.CancelTransaction)
                    },
                ) { Text(S.CancelShopping.t(), color = SaleRed) }
            }
        }

        ReceiptPanel(
            vm,
            Modifier
                .weight(1f)
                .fillMaxHeight(),
        )
    }
}

@Composable
private fun Header(vm: KasaViewModel) {
    val elapsed = rememberElapsedMs(vm.startedAt)
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Column(Modifier.weight(1f)) {
            Text(
                when (vm.tab) {
                    ShopTab.Deposit -> S.TitleDeposit.t()
                    ShopTab.MyCard -> S.TitleMyCard.t()
                    ShopTab.NoCode -> S.TitleNoCode.t()
                    ShopTab.Search -> S.TitleSearch.t()
                    ShopTab.Scan -> S.TitleScan.t()
                },
                style = MaterialTheme.typography.headlineMedium,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
            Text(S.KioskSubtitle.t(vm.settings.storeName + " · " + vm.settings.kioskName),
                color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        LanguageSwitch(vm)
        if (vm.settings.demoMode) Chip("🧪 DEMO", color = Amber.copy(alpha = 0.35f))
        Chip("⏱ ${formatClock(elapsed)}")
        if (vm.loyaltyActive) {
            Chip("💚 " + S.PointsShort.t(vm.availablePoints), color = MaterialTheme.colorScheme.primaryContainer)
        } else {
            OutlinedButton(onClick = { vm.selectTab(ShopTab.MyCard) }, modifier = Modifier.height(44.dp)) { Text(S.HaveCardShort.t()) }
        }
    }
}

/** Trzy flagi: polski, angielski, ukraiński. */
@Composable
fun LanguageSwitch(vm: KasaViewModel, onDark: Boolean = false) {
    Row(horizontalArrangement = Arrangement.spacedBy(2.dp)) {
        Lang.entries.forEach { l ->
            val selected = vm.lang == l
            Surface(
                shape = RoundedCornerShape(10.dp),
                color = when {
                    selected && onDark -> Color.White.copy(alpha = 0.3f)
                    selected -> MaterialTheme.colorScheme.primaryContainer
                    else -> Color.Transparent
                },
                modifier = Modifier
                    .size(44.dp)
                    .clip(RoundedCornerShape(10.dp))
                    .clickable { vm.selectLanguage(l) },
            ) {
                Box(contentAlignment = Alignment.Center) { Text(l.flag, fontSize = 24.sp) }
            }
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
    Surface(
        shape = RoundedCornerShape(14.dp),
        color = if (notice.isError) Color(0xFFFFEBEE) else Color(0xFFE8F5E9),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Text(
            (if (notice.isError) "⚠️  " else "✅  ") + notice.text,
            color = if (notice.isError) SaleRed else OkGreen,
            style = MaterialTheme.typography.titleMedium,
            maxLines = 2,
            modifier = Modifier.padding(horizontal = 16.dp, vertical = 10.dp),
        )
    }
}

@Composable
private fun AgeBanner(onCall: () -> Unit) {
    Surface(shape = RoundedCornerShape(14.dp), color = Amber.copy(alpha = 0.25f), modifier = Modifier.fillMaxWidth()) {
        Row(Modifier.padding(horizontal = 16.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
            Text("🔞", fontSize = 26.sp)
            Text(
                S.AgeBanner.t(),
                style = MaterialTheme.typography.titleMedium,
                modifier = Modifier
                    .weight(1f)
                    .padding(horizontal = 12.dp),
            )
            Button(onClick = onCall) { Text(S.CallStaffShort.t()) }
        }
    }
}

@Composable
private fun TabBar(vm: KasaViewModel) {
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        ShopTab.entries.forEach { t ->
            val selected = t == vm.tab
            Button(
                onClick = { vm.selectTab(t) },
                colors = if (selected) ButtonDefaults.buttonColors()
                else ButtonDefaults.buttonColors(
                    containerColor = MaterialTheme.colorScheme.surface,
                    contentColor = MaterialTheme.colorScheme.onSurface,
                ),
                border = if (selected) null else BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant),
                shape = RoundedCornerShape(14.dp),
                contentPadding = PaddingValues(horizontal = 6.dp),
                modifier = Modifier
                    .weight(1f)
                    .height(52.dp),
            ) {
                Text(t.label.t(), fontSize = 15.sp, maxLines = 2, textAlign = TextAlign.Center, lineHeight = 17.sp)
            }
        }
    }
}

// ------------------------------------------------------------------ Skanuj / wpisz kod

/** Kamera włączona od razu + klawiatura do ręcznego wpisania kodu (produkt, kupon, bon, karta podarunkowa). */
@Composable
private fun ScanPanel(vm: KasaViewModel) {
    var typed by rememberSaveable { mutableStateOf("") }
    Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        CameraBox(
            onCode = vm::onCameraCode,
            hint = S.CameraHint.t(),
            useFrontCamera = vm.useFrontCamera,
            onToggleCamera = { vm.useFrontCamera = !vm.useFrontCamera },
            modifier = Modifier
                .weight(1f)
                .fillMaxHeight(),
        )
        BoxWithConstraints(
            Modifier
                .width(280.dp)
                .fillMaxHeight()
        ) {
            val keyHeight = keyHeightFor(maxHeight, 214.dp)
            Column(
                Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text(S.OrTypeCode.t(), style = MaterialTheme.typography.titleLarge)
                CodeDisplay(typed, placeholder = S.CodePlaceholder.t(), fontSize = 21, height = 58.dp)
                NumericKeypad(
                    onDigit = { if (typed.length < 14) typed += it },
                    onBackspace = { typed = typed.dropLast(1) },
                    onClear = { typed = "" },
                    keyHeight = keyHeight,
                )
                Button(
                    onClick = { if (vm.enterCode(typed)) typed = "" },
                    enabled = typed.isNotEmpty(),
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(58.dp),
                ) { Text(S.Add.t(), fontSize = 20.sp) }
            }
        }
    }
}

// ------------------------------------------------------------------ Bez kodu / Szukaj

/** Produkty bez kodu: kamera rozpoznaje owoce i warzywa („Czy to…?”) albo wybór z listy. */
@Composable
private fun NoCodePanel(vm: KasaViewModel) {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        if (vm.settings.produceCamera) {
            if (vm.produceCamera) {
                Row(
                    Modifier
                        .fillMaxWidth()
                        .height(240.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    CameraBox(
                        onCode = {},
                        hint = S.ProduceLooking.t(),
                        useFrontCamera = vm.useFrontCamera,
                        onToggleCamera = { vm.useFrontCamera = !vm.useFrontCamera },
                        modifier = Modifier
                            .weight(1f)
                            .fillMaxHeight(),
                        onScores = vm::onProduceScores,
                    )
                    Column(
                        Modifier
                            .weight(1f)
                            .fillMaxHeight(),
                        verticalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Text(S.ProduceIsIt.t(), style = MaterialTheme.typography.titleLarge)
                        if (vm.produceSuggestions.isEmpty()) {
                            Text(
                                if (vm.produceNothing) S.ProduceNone.t() else S.ProduceLooking.t(),
                                style = MaterialTheme.typography.titleMedium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                        }
                        vm.produceSuggestions.forEach { p ->
                            Surface(
                                shape = RoundedCornerShape(16.dp),
                                color = MaterialTheme.colorScheme.primaryContainer,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clickable { vm.pickSuggestion(p) },
                            ) {
                                Row(Modifier.padding(8.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                    ProductVisual(p, size = 44.dp, emojiSize = 32.sp)
                                    Text(p.name, style = MaterialTheme.typography.titleLarge, modifier = Modifier.weight(1f), maxLines = 1,
                                        overflow = TextOverflow.Ellipsis)
                                    Text("✓", style = MaterialTheme.typography.titleLarge, color = MaterialTheme.colorScheme.primary)
                                }
                            }
                        }
                        Spacer(Modifier.weight(1f))
                        TextButton(onClick = vm::toggleProduceCamera) { Text(S.ProduceClose.t()) }
                    }
                }
            } else {
                OutlinedButton(
                    onClick = vm::toggleProduceCamera,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(56.dp),
                ) { Text(S.ProduceCamera.t(), fontSize = 20.sp) }
            }
        }
        Box(Modifier.weight(1f)) {
            ProductGrid(vm.shop.products.all.filter { !it.hasBarcode }, vm.priceContext, onPick = vm::selectProduct)
        }
    }
}

@Composable
private fun ProductGrid(products: List<Product>, ctx: PriceContext, onPick: (Product) -> Unit) {
    val lang = LocalLang.current
    LazyVerticalGrid(
        columns = GridCells.Adaptive(minSize = 140.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
        modifier = Modifier.fillMaxSize(),
    ) {
        items(products, key = { it.code }) { p ->
            val promo = ctx.discounts(Line(0, p, 1, grams = 1000)).lastOrNull()
            Surface(
                shape = RoundedCornerShape(18.dp),
                color = MaterialTheme.colorScheme.surface,
                shadowElevation = 2.dp,
                modifier = Modifier.clickable { onPick(p) },
            ) {
                Column(
                    Modifier
                        .fillMaxWidth()
                        .padding(vertical = 12.dp, horizontal = 8.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    ProductVisual(p, size = 64.dp, emojiSize = 44.sp)
                    Text(p.name, style = MaterialTheme.typography.titleMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    Text(
                        formatPrice(p.price) + unitLabel(p.isWeighed, lang),
                        color = MaterialTheme.colorScheme.primary,
                        fontWeight = FontWeight.Bold,
                    )
                    if (promo != null) {
                        Text("🔥 " + promo.first, color = SaleRed, style = MaterialTheme.typography.bodyMedium,
                            maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                }
            }
        }
    }
}

@Composable
private fun SearchPanel(all: List<Product>, onPick: (Product) -> Unit) {
    val lang = LocalLang.current
    var query by rememberSaveable { mutableStateOf("") }
    val results = remember(query, all) {
        val q = query.trim()
        val list = all.filter { !it.isBag }
        if (q.isEmpty()) list.sortedBy { it.name }
        else list.filter { it.name.contains(q, ignoreCase = true) || it.code.startsWith(q) || it.category.contains(q, ignoreCase = true) }
    }
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        OutlinedTextField(
            value = query,
            onValueChange = { query = it },
            singleLine = true,
            placeholder = { Text(S.SearchPlaceholder.t()) },
            leadingIcon = { Icon(Icons.Filled.Search, contentDescription = null) },
            shape = RoundedCornerShape(14.dp),
            modifier = Modifier.fillMaxWidth(),
        )
        LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            items(results, key = { it.code }) { p ->
                Surface(
                    shape = RoundedCornerShape(14.dp),
                    color = MaterialTheme.colorScheme.surface,
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable { onPick(p) },
                ) {
                    Row(Modifier.padding(10.dp), verticalAlignment = Alignment.CenterVertically) {
                        ProductVisual(p, size = 44.dp, emojiSize = 28.sp)
                        Column(
                            Modifier
                                .weight(1f)
                                .padding(horizontal = 12.dp)
                        ) {
                            Text(p.name, style = MaterialTheme.typography.titleMedium)
                            Text(S.CodeLabel.t(p.code) + if (p.category.isNotBlank()) " · ${p.category}" else "",
                                color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        Text(
                            formatPrice(p.price) + unitLabel(p.isWeighed, lang),
                            style = MaterialTheme.typography.titleMedium,
                            color = MaterialTheme.colorScheme.primary,
                        )
                    }
                }
            }
        }
    }
}

// ------------------------------------------------------------------ Moja karta

@Composable
private fun MyCardPanel(vm: KasaViewModel) {
    if (!vm.loyaltyActive) {
        var phone by rememberSaveable { mutableStateOf("") }
        Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(20.dp)) {
            Column(
                Modifier
                    .weight(1f)
                    .fillMaxHeight()
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                LoyaltyCard(phone = null, points = null, store = vm.settings.storeName)
                Text(S.CardAdd.t(), style = MaterialTheme.typography.titleLarge)
                Benefit("💰", S.Benefit1.t())
                Benefit("⭐", S.Benefit2.t(vm.settings.pointsPerZloty))
                Benefit("🎟️", S.Benefit3.t())
                Benefit("📱", S.Benefit4.t(CustomerStore.WELCOME_BONUS))
            }
            BoxWithConstraints(
                Modifier
                    .width(280.dp)
                    .fillMaxHeight()
            ) {
                val keyHeight = keyHeightFor(maxHeight, 214.dp)
                Column(
                    Modifier
                        .fillMaxSize()
                        .verticalScroll(rememberScrollState()),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Text(S.PhoneNumber.t(), style = MaterialTheme.typography.titleLarge)
                    CodeDisplay(phone.chunked(3).joinToString(" "), placeholder = S.PhonePlaceholder.t(), height = 58.dp)
                    NumericKeypad(
                        onDigit = { if (phone.length < 9) phone += it },
                        onBackspace = { phone = phone.dropLast(1) },
                        onClear = { phone = "" },
                        keyHeight = keyHeight,
                    )
                    Button(
                        onClick = {
                            vm.activateLoyalty(phone)
                            phone = ""
                        },
                        enabled = phone.length == 9,
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(58.dp),
                    ) { Text(S.AddCard.t(), fontSize = 20.sp) }
                }
            }
        }
    } else {
        val lang = LocalLang.current
        Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(20.dp)) {
            Column(
                Modifier
                    .weight(1f)
                    .fillMaxHeight()
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                LoyaltyCard(phone = vm.loyaltyPhone, points = vm.availablePoints, store = vm.settings.storeName)
                Surface(shape = RoundedCornerShape(16.dp), color = MaterialTheme.colorScheme.primaryContainer, modifier = Modifier.fillMaxWidth()) {
                    Column(Modifier.padding(16.dp)) {
                        Text(S.Savings.t(), style = MaterialTheme.typography.titleMedium)
                        Text(formatPrice(vm.totals.discount), style = MaterialTheme.typography.headlineMedium, color = OkGreen)
                        if (vm.pointsToEarn > 0) Text("⭐ " + S.PointsWillEarn.t(vm.pointsToEarn), style = MaterialTheme.typography.titleMedium)
                        if (vm.reservedPoints > 0) Text(S.PointsReserved.t(vm.reservedPoints), color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
                Text(S.CouponScanHint.t(), color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            LazyColumn(
                Modifier
                    .weight(1.15f)
                    .fillMaxHeight(),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                item { Text(S.RewardsTitle.t(), style = MaterialTheme.typography.titleLarge) }
                items(DefaultCatalog.rewards, key = { "r" + it.id }) { r ->
                    val taken = vm.rewards.any { it.id == r.id }
                    RewardRow(
                        reward = r,
                        taken = taken,
                        affordable = vm.availablePoints >= r.points,
                        onRedeem = { vm.redeemReward(r) },
                        onRemove = { vm.removeReward(r) },
                    )
                }
                item { Text(S.CouponsTitle.t(), style = MaterialTheme.typography.titleLarge, modifier = Modifier.padding(top = 8.dp)) }
                items(DefaultCatalog.coupons, key = { "c" + it.code }) { c ->
                    val index = vm.coupons.indexOfFirst { it.code == c.code }
                    CouponRow(
                        coupon = c,
                        conditions = couponConditions(c, lang),
                        active = index >= 0,
                        value = if (index >= 0) vm.totals.coupons.getOrNull(index)?.value else null,
                        onActivate = { vm.applyCoupon(c) },
                        onRemove = { vm.removeCoupon(c) },
                    )
                }
            }
        }
    }
}

@Composable
private fun LoyaltyCard(phone: String?, points: Int?, store: String) {
    Box(
        Modifier
            .widthIn(max = 400.dp)
            .fillMaxWidth()
            .aspectRatio(1.75f)
            .clip(RoundedCornerShape(20.dp))
            .background(Brush.linearGradient(listOf(MaterialTheme.colorScheme.primary, MaterialTheme.colorScheme.onPrimaryContainer)))
            .padding(20.dp)
    ) {
        Text(S.CardTitle.t(), color = Color.White, fontWeight = FontWeight.Bold, modifier = Modifier.align(Alignment.TopStart))
        Column(Modifier.align(Alignment.CenterStart)) {
            Text(
                if (phone == null) "•••  •••  •••" else "•••  •••  ${phone.takeLast(3)}",
                color = Color.White,
                fontFamily = FontFamily.Monospace,
                fontSize = 26.sp,
            )
            if (points != null) Text("⭐ " + S.PointsShort.t(points), color = Color.White, fontSize = 22.sp, fontWeight = FontWeight.Bold)
        }
        Text(
            if (phone == null) S.CardInactive.t() else S.CardActive.t(),
            color = Color.White.copy(alpha = 0.9f),
            style = MaterialTheme.typography.titleMedium,
            modifier = Modifier.align(Alignment.BottomStart),
        )
        Text(store, color = Color.White.copy(alpha = 0.8f), modifier = Modifier.align(Alignment.BottomEnd))
    }
}

@Composable
private fun Benefit(icon: String, text: String) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text(icon, fontSize = 24.sp)
        Text(text, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.padding(start = 12.dp))
    }
}

@Composable
private fun RewardRow(reward: Reward, taken: Boolean, affordable: Boolean, onRedeem: () -> Unit, onRemove: () -> Unit) {
    Surface(
        shape = RoundedCornerShape(16.dp),
        color = if (taken) MaterialTheme.colorScheme.primaryContainer else MaterialTheme.colorScheme.surface,
        border = BorderStroke(1.dp, if (taken) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outlineVariant),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Row(Modifier.padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(reward.emoji, fontSize = 30.sp)
            Column(
                Modifier
                    .weight(1f)
                    .padding(horizontal = 12.dp)
            ) {
                Text(reward.name, style = MaterialTheme.typography.titleMedium)
                Text("⭐ " + S.PointsShort.t(reward.points), color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            when {
                taken -> TextButton(onClick = onRemove) { Text(S.Remove.t()) }
                else -> Button(onClick = onRedeem, enabled = affordable) { Text(S.Redeem.t()) }
            }
        }
    }
}

@Composable
private fun CouponRow(coupon: Coupon, conditions: String, active: Boolean, value: Grosze?, onActivate: () -> Unit, onRemove: () -> Unit) {
    Surface(
        shape = RoundedCornerShape(16.dp),
        color = if (active) MaterialTheme.colorScheme.primaryContainer else MaterialTheme.colorScheme.surface,
        border = BorderStroke(1.dp, if (active) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outlineVariant),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Row(Modifier.padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(coupon.emoji, fontSize = 30.sp)
            Column(
                Modifier
                    .weight(1f)
                    .padding(horizontal = 12.dp)
            ) {
                Text(coupon.name, style = MaterialTheme.typography.titleMedium)
                Text(conditions, color = MaterialTheme.colorScheme.onSurfaceVariant)
                if (active && value == 0) Text(S.CouponConditionNotMet.t(), color = SaleRed)
                if (active && value != null && value > 0) Text(S.CouponApplied.t(formatPrice(-value)), color = OkGreen, fontWeight = FontWeight.Bold)
            }
            if (active) {
                TextButton(onClick = onRemove) { Text(S.Remove.t()) }
            } else {
                Button(onClick = onActivate) { Text(S.Activate.t()) }
            }
        }
    }
}

// ------------------------------------------------------------------ Kaucja

@Composable
private fun DepositPanel(vm: KasaViewModel) {
    var typing by rememberSaveable { mutableStateOf(false) }
    var typed by rememberSaveable { mutableStateOf("") }
    Row(Modifier.fillMaxSize(), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        CameraBox(
            onCode = vm::onCameraCode,
            hint = S.CameraHintDeposit.t(),
            useFrontCamera = vm.useFrontCamera,
            onToggleCamera = { vm.useFrontCamera = !vm.useFrontCamera },
            modifier = Modifier
                .weight(1f)
                .fillMaxHeight(),
        )
        BoxWithConstraints(
            Modifier
                .width(280.dp)
                .fillMaxHeight()
        ) {
            val keyHeight = keyHeightFor(maxHeight, 330.dp)
            Column(
                Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Surface(shape = RoundedCornerShape(18.dp), color = MaterialTheme.colorScheme.primaryContainer, modifier = Modifier.fillMaxWidth()) {
                    Column(Modifier.padding(14.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                        Text(S.DepositReturned.t(), style = MaterialTheme.typography.titleMedium)
                        Text("${vm.containers.size}", fontSize = 46.sp, fontWeight = FontWeight.Bold)
                        Text("× ${formatPrice(vm.settings.depositRate)}", color = MaterialTheme.colorScheme.onSurfaceVariant)
                        Text(S.DepositToReturn.t(formatPrice(vm.containersValue)), style = MaterialTheme.typography.titleLarge)
                    }
                }
                Button(
                    onClick = vm::finishDepositReturn,
                    enabled = vm.containers.isNotEmpty(),
                    colors = ButtonDefaults.buttonColors(containerColor = OkGreen),
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(60.dp),
                ) { Text(S.IssueVoucher.t(), fontSize = 20.sp) }
                if (typing) {
                    CodeDisplay(typed, placeholder = S.ContainerCodePlaceholder.t(), fontSize = 21, height = 56.dp)
                    NumericKeypad(
                        onDigit = { if (typed.length < 14) typed += it },
                        onBackspace = { typed = typed.dropLast(1) },
                        onClear = { typed = "" },
                        keyHeight = keyHeight,
                    )
                    OutlinedButton(
                        onClick = {
                            vm.addContainer(typed)
                            typed = ""
                        },
                        enabled = typed.isNotEmpty(),
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(52.dp),
                    ) { Text(S.AddContainer.t()) }
                } else {
                    TextButton(onClick = { typing = true }, modifier = Modifier.fillMaxWidth()) { Text(S.TypeManually.t()) }
                }
                if (vm.containers.isNotEmpty()) {
                    TextButton(onClick = vm::clearContainers, modifier = Modifier.fillMaxWidth()) {
                        Text(S.ClearCounter.t(), color = SaleRed)
                    }
                }
                Text(
                    S.DepositHint.t(),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
        }
    }
}

// ------------------------------------------------------------------ Paragon (prawa strona)

@Composable
private fun ReceiptPanel(vm: KasaViewModel, modifier: Modifier) {
    val listState = rememberLazyListState()
    LaunchedEffect(vm.lastLineId, vm.lines.size) {
        val index = vm.lines.indexOfFirst { it.id == vm.lastLineId }
        if (index >= 0) listState.animateScrollToItem(index)
    }
    val totals = vm.totals
    val ctx = vm.priceContext

    Surface(modifier = modifier, color = MaterialTheme.colorScheme.surface, shadowElevation = 8.dp) {
        Column(Modifier.padding(18.dp)) {
            Text(S.YourShopping.t(), style = MaterialTheme.typography.headlineSmall)
            Text(S.ItemsCount.t(vm.count), color = MaterialTheme.colorScheme.onSurfaceVariant)

            val empty = vm.lines.isEmpty() && vm.vouchers.isEmpty() && vm.coupons.isEmpty() && vm.giftCards.isEmpty() && vm.rewards.isEmpty()
            if (empty) {
                Box(
                    Modifier
                        .weight(1f)
                        .fillMaxWidth(),
                    contentAlignment = Alignment.Center,
                ) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("🧺", fontSize = 60.sp)
                        Text(S.ScanFirst.t(), style = MaterialTheme.typography.titleMedium)
                    }
                }
            } else {
                LazyColumn(
                    state = listState,
                    contentPadding = PaddingValues(vertical = 8.dp),
                    verticalArrangement = Arrangement.spacedBy(4.dp),
                    modifier = Modifier.weight(1f),
                ) {
                    items(vm.lines, key = { it.id }) { line ->
                        ReceiptLine(
                            line = line,
                            discounts = ctx.discounts(line),
                            total = ctx.total(line),
                            highlighted = line.id == vm.lastLineId,
                            onPlus = { vm.increase(line) },
                            onRemove = {
                                if (line.rewardId != null) vm.removeRewardLine(line)
                                else vm.requestStaff(StaffAction.RemoveLine(line.id))
                            },
                        )
                    }
                    items(totals.bundles, key = { "b" + it.label }) { b ->
                        val title = if (LocalLang.current == Lang.PL) bundleLabel(b.label) else S.BundleRow.t(b.label)
                        AdjustmentRow(icon = "🧺", title = title, subtitle = null, amount = -b.value, onRemove = null)
                    }
                    itemsIndexed(vm.coupons, key = { _, c -> "c" + c.code }) { i, c ->
                        val value = totals.coupons.getOrNull(i)?.value ?: 0
                        AdjustmentRow(
                            icon = "🎟️",
                            title = S.CouponRow.t(c.name),
                            subtitle = if (value == 0) S.ConditionPrefix.t(couponConditions(c, LocalLang.current)) else null,
                            amount = -value,
                            onRemove = { vm.removeCoupon(c) },
                        )
                    }
                    itemsIndexed(vm.rewards, key = { _, r -> "r" + r.id }) { i, r ->
                        AdjustmentRow(
                            icon = r.emoji,
                            title = S.RewardRow.t(r.name),
                            subtitle = "⭐ " + S.PointsShort.t(r.points),
                            amount = -(totals.rewards.getOrNull(i)?.value ?: 0),
                            onRemove = { vm.removeReward(r) },
                        )
                    }
                    itemsIndexed(vm.vouchers, key = { _, v -> "v" + v.code }) { i, v ->
                        val used = totals.vouchers.getOrNull(i)?.value ?: 0
                        AdjustmentRow(
                            icon = "🎫",
                            title = S.VoucherRow.t(v.number),
                            subtitle = if (used < v.amount) S.VoucherRemainderNote.t(formatPrice(v.amount)) else null,
                            amount = -used,
                            onRemove = { vm.removeVoucher(v) },
                        )
                    }
                    itemsIndexed(vm.giftCards, key = { _, g -> "g" + g.code }) { i, g ->
                        AdjustmentRow(
                            icon = "🎁",
                            title = S.GiftCardRow.t(g.number),
                            subtitle = S.GiftBalanceNote.t(formatPrice(g.balance)),
                            amount = -(totals.giftCards.getOrNull(i)?.value ?: 0),
                            onRemove = { vm.removeGiftCard(g) },
                        )
                    }
                }
            }

            if (vm.containers.isNotEmpty()) {
                Text(
                    S.PendingContainers.t(vm.containers.size, formatPrice(vm.containersValue)),
                    color = OkGreen,
                    style = MaterialTheme.typography.bodyMedium,
                    modifier = Modifier.padding(vertical = 4.dp),
                )
            }

            HorizontalDivider()
            Column(Modifier.padding(vertical = 10.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                if (totals.discount > 0) {
                    TotalRow(S.SubtotalNoDiscounts.t(), formatPrice(totals.regular))
                    TotalRow(S.DiscountsAndCoupons.t(), formatPrice(-totals.discount), color = SaleRed)
                }
                if (totals.deposits > 0) TotalRow(S.DepositsLine.t(), formatPrice(totals.deposits))
                val paidWith = totals.voucherTotal + totals.giftCardTotal
                if (paidWith > 0) TotalRow(S.VouchersLine.t(), formatPrice(-paidWith), color = OkGreen)
                Row(verticalAlignment = Alignment.Bottom) {
                    Text(S.ToPay.t(), style = MaterialTheme.typography.headlineSmall, modifier = Modifier.weight(1f))
                    Text(formatPrice(totals.beforeDonation), style = MaterialTheme.typography.headlineLarge)
                }
            }
            Button(
                onClick = vm::proceedToPayment,
                enabled = vm.lines.isNotEmpty(),
                shape = RoundedCornerShape(16.dp),
                colors = ButtonDefaults.buttonColors(containerColor = OkGreen),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(68.dp),
            ) { Text(S.Pay.t(), fontSize = 26.sp, fontWeight = FontWeight.Bold) }
        }
    }
}

@Composable
private fun ReceiptLine(
    line: Line,
    discounts: List<Pair<String, Grosze>>,
    total: Grosze,
    highlighted: Boolean,
    onPlus: () -> Unit,
    onRemove: () -> Unit,
) {
    Surface(
        shape = RoundedCornerShape(12.dp),
        color = if (highlighted) MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.5f) else Color.Transparent,
    ) {
        Row(Modifier.padding(horizontal = 6.dp, vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
            ProductVisual(line.product, size = 40.dp, emojiSize = 26.sp)
            Column(
                Modifier
                    .weight(1f)
                    .padding(horizontal = 10.dp)
            ) {
                Text(line.product.name, style = MaterialTheme.typography.titleMedium, maxLines = 2, overflow = TextOverflow.Ellipsis)
                Text(line.detail(), color = MaterialTheme.colorScheme.onSurfaceVariant)
                if (line.rewardId != null) {
                    Text("⭐ " + S.Free.t(), color = OkGreen, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.bodyMedium)
                } else {
                    discounts.forEach { (label, amount) ->
                        Text("$label  ${formatPrice(-amount)}", color = SaleRed, style = MaterialTheme.typography.bodyMedium)
                    }
                }
                if (line.depositTotal > 0) {
                    Text(S.DepositPlus.t(formatPrice(line.depositTotal)), style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                if (line.product.ageRestricted) Text("🔞 18+", style = MaterialTheme.typography.bodyMedium)
            }
            Column(horizontalAlignment = Alignment.End) {
                Text(formatPrice(total), style = MaterialTheme.typography.titleMedium)
                Row {
                    if (!line.isWeighed && !line.isSpecial) {
                        IconButton(onClick = onPlus) { Text("+", fontSize = 24.sp, fontWeight = FontWeight.Bold) }
                    }
                    IconButton(onClick = onRemove) {
                        Icon(Icons.Filled.Delete, contentDescription = S.Remove.t(), tint = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
            }
        }
    }
}

@Composable
private fun AdjustmentRow(icon: String, title: String, subtitle: String?, amount: Grosze, onRemove: (() -> Unit)?) {
    Surface(shape = RoundedCornerShape(12.dp), color = Color(0xFFE8F5E9)) {
        Row(Modifier.padding(horizontal = 6.dp, vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(icon, fontSize = 24.sp, modifier = Modifier.padding(start = 6.dp))
            Column(
                Modifier
                    .weight(1f)
                    .padding(horizontal = 10.dp, vertical = 6.dp)
            ) {
                Text(title, style = MaterialTheme.typography.titleMedium)
                if (subtitle != null) Text(subtitle, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            Text(formatPrice(amount), style = MaterialTheme.typography.titleMedium, color = OkGreen,
                modifier = Modifier.padding(end = if (onRemove == null) 10.dp else 0.dp))
            if (onRemove != null) {
                IconButton(onClick = onRemove) {
                    Icon(Icons.Filled.Delete, contentDescription = S.Remove.t(), tint = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
        }
    }
}

@Composable
private fun TotalRow(label: String, value: String, color: Color = Color.Unspecified) {
    Row {
        Text(label, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.weight(1f))
        Text(value, style = MaterialTheme.typography.bodyLarge, color = color)
    }
}
