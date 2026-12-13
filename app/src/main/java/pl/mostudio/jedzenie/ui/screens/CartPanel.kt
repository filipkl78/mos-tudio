package pl.mostudio.jedzenie.ui.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import pl.mostudio.jedzenie.data.CartItem
import pl.mostudio.jedzenie.data.formatPrice
import pl.mostudio.jedzenie.ui.OrderViewModel
import pl.mostudio.jedzenie.ui.Screen
import pl.mostudio.jedzenie.ui.theme.Green

/** Panel koszyka — na szerokim ekranie stale widoczny po prawej stronie menu. */
@Composable
fun CartPanel(vm: OrderViewModel, onCheckout: () -> Unit, modifier: Modifier = Modifier, showTitle: Boolean = true) {
    Surface(modifier = modifier, color = MaterialTheme.colorScheme.surface, shadowElevation = 8.dp) {
        Column(Modifier.fillMaxSize().padding(24.dp)) {
            if (showTitle) {
                Text("Twoje zamówienie", style = MaterialTheme.typography.headlineSmall)
                Text(
                    if (vm.itemCount == 0) "Brak pozycji" else "Pozycji: ${vm.itemCount}",
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }

            if (vm.cart.isEmpty()) {
                Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("🛒", fontSize = 64.sp)
                        Text("Koszyk jest pusty", style = MaterialTheme.typography.titleMedium)
                        Text("Dotknij dania, aby je dodać", color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
            } else {
                LazyColumn(
                    Modifier.weight(1f),
                    contentPadding = PaddingValues(vertical = 12.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    items(vm.cart, key = { it.key }) { item ->
                        CartItemRow(
                            item = item,
                            onMinus = { vm.changeQuantity(item, -1) },
                            onPlus = { vm.changeQuantity(item, +1) },
                            onRemove = { vm.removeFromCart(item) },
                        )
                    }
                }
                HorizontalDivider()
                PromoCodeField(vm)
                PriceSummaryBlock(vm)
            }

            Button(
                onClick = onCheckout,
                enabled = vm.cart.isNotEmpty(),
                shape = RoundedCornerShape(16.dp),
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 16.dp)
                    .height(60.dp),
            ) {
                Text("Przejdź do zamówienia · ${formatPrice(vm.summary.total)}")
            }
        }
    }
}

@Composable
private fun CartItemRow(item: CartItem, onMinus: () -> Unit, onPlus: () -> Unit, onRemove: () -> Unit) {
    Row(verticalAlignment = Alignment.Top, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Text(item.dish.emoji, fontSize = 32.sp)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(item.dish.name, style = MaterialTheme.typography.titleMedium)
            if (item.options.isNotEmpty()) {
                Text(
                    item.options.joinToString(", ") { it.name },
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            if (item.note.isNotBlank()) {
                Text("„${item.note}”", style = MaterialTheme.typography.bodyMedium, fontStyle = FontStyle.Italic,
                    color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                QuantityStepper(item.quantity, onMinus, onPlus, buttonSize = 36.dp)
                IconButton(onClick = onRemove) {
                    Icon(Icons.Filled.Delete, contentDescription = "Usuń", tint = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
        }
        Text(formatPrice(item.total), style = MaterialTheme.typography.titleMedium)
    }
}

@Composable
private fun PromoCodeField(vm: OrderViewModel) {
    Column(Modifier.padding(vertical = 12.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedTextField(
                value = vm.promoCode,
                onValueChange = vm::updatePromo,
                singleLine = true,
                label = { Text("Kod rabatowy") },
                modifier = Modifier.weight(1f),
            )
            OutlinedButton(onClick = vm::applyPromo, enabled = vm.promoCode.isNotBlank(), modifier = Modifier.height(56.dp)) {
                Text("Zastosuj")
            }
        }
        vm.promoMessage?.let {
            Text(
                it,
                color = if (vm.appliedPromoPercent > 0) Green else MaterialTheme.colorScheme.error,
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.padding(top = 4.dp),
            )
        }
    }
}

@Composable
fun PriceSummaryBlock(vm: OrderViewModel) {
    val s = vm.summary
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        SummaryRow("Wartość", formatPrice(s.subtotal))
        if (s.discount > 0) SummaryRow("Rabat", formatPrice(-s.discount), valueColor = Green)
        if (s.deliveryFee > 0) SummaryRow("Dostawa", formatPrice(s.deliveryFee))
        SummaryRow("Do zapłaty", formatPrice(s.total), bold = true)
    }
}

/** Koszyk jako osobny ekran — używany na węższych ekranach (tablet w pionie). */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CartScreen(vm: OrderViewModel) {
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Twoje zamówienie") },
                navigationIcon = {
                    IconButton(onClick = vm::back) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Wróć")
                    }
                },
            )
        },
    ) { padding ->
        CartPanel(
            vm = vm,
            onCheckout = { vm.goTo(Screen.Checkout) },
            showTitle = false,
            modifier = Modifier
                .padding(padding)
                .fillMaxSize(),
        )
    }
}

