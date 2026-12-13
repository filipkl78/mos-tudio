package pl.mostudio.jedzenie.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import pl.mostudio.jedzenie.data.MenuRepository
import pl.mostudio.jedzenie.data.OrderType
import pl.mostudio.jedzenie.data.PaymentMethod
import pl.mostudio.jedzenie.data.formatPrice
import pl.mostudio.jedzenie.ui.OrderViewModel

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CheckoutScreen(vm: OrderViewModel) {
    var attemptedSubmit by remember { mutableStateOf(false) }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Finalizacja zamówienia") },
                navigationIcon = {
                    IconButton(onClick = vm::back) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Wróć do menu")
                    }
                },
            )
        },
    ) { padding ->
        BoxWithConstraints(
            Modifier
                .padding(padding)
                .fillMaxSize()
        ) {
            val wide = maxWidth >= WideLayoutBreakpoint
            val summary: @Composable (Modifier) -> Unit = { mod ->
                OrderSummaryCard(
                    vm = vm,
                    scrollItems = wide,
                    showErrors = attemptedSubmit,
                    onSubmit = { attemptedSubmit = true; vm.placeOrder() },
                    modifier = mod,
                )
            }
            if (wide) {
                Row(Modifier.fillMaxSize().padding(24.dp), horizontalArrangement = Arrangement.spacedBy(24.dp)) {
                    CheckoutForm(
                        vm,
                        Modifier
                            .weight(1.4f)
                            .verticalScroll(rememberScrollState())
                    )
                    summary(Modifier.weight(1f))
                }
            } else {
                Column(
                    Modifier
                        .fillMaxSize()
                        .verticalScroll(rememberScrollState())
                        .padding(24.dp),
                    verticalArrangement = Arrangement.spacedBy(24.dp),
                ) {
                    CheckoutForm(vm, Modifier.fillMaxWidth())
                    summary(Modifier.fillMaxWidth())
                }
            }
        }
    }
}

@Composable
private fun CheckoutForm(vm: OrderViewModel, modifier: Modifier = Modifier) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(16.dp)) {
        SectionTitle("Sposób realizacji")
        Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
            OrderType.entries.forEach { type ->
                ChoiceTile(
                    selected = vm.orderType == type,
                    emoji = type.emoji,
                    label = type.label,
                    onClick = { vm.selectOrderType(type) },
                    modifier = Modifier.weight(1f),
                )
            }
        }
        if (vm.orderType == OrderType.Delivery) {
            Text(
                "Darmowa dostawa od ${formatPrice(MenuRepository.FREE_DELIVERY_FROM)}, " +
                    "poniżej tej kwoty ${formatPrice(MenuRepository.DELIVERY_FEE)}.",
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }

        SectionTitle("Twoje dane")
        OutlinedTextField(
            value = vm.customerName,
            onValueChange = { vm.customerName = it },
            label = { Text("Imię") },
            singleLine = true,
            modifier = Modifier.fillMaxWidth(),
        )
        when (vm.orderType) {
            OrderType.DineIn -> OutlinedTextField(
                value = vm.tableNumber,
                onValueChange = { v -> vm.tableNumber = v.filter { it.isDigit() }.take(3) },
                label = { Text("Numer stolika") },
                singleLine = true,
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                modifier = Modifier.fillMaxWidth(),
            )
            OrderType.Pickup, OrderType.Delivery -> OutlinedTextField(
                value = vm.phone,
                onValueChange = { v -> vm.phone = v.filter { it.isDigit() || it == ' ' || it == '+' }.take(15) },
                label = { Text("Telefon") },
                placeholder = { Text("np. 600 100 200") },
                singleLine = true,
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone),
                modifier = Modifier.fillMaxWidth(),
            )
        }
        if (vm.orderType == OrderType.Delivery) {
            OutlinedTextField(
                value = vm.address,
                onValueChange = { vm.address = it },
                label = { Text("Adres dostawy (ulica, nr, miasto)") },
                minLines = 2,
                modifier = Modifier.fillMaxWidth(),
            )
        }

        SectionTitle("Płatność")
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            PaymentMethod.entries.forEach { method ->
                FilterChip(
                    selected = vm.payment == method,
                    onClick = { vm.selectPayment(method) },
                    label = { Text(method.label, modifier = Modifier.padding(horizontal = 8.dp, vertical = 10.dp)) },
                )
            }
        }
        Text(
            when (vm.payment) {
                PaymentMethod.Blik -> "Po złożeniu zamówienia wpiszesz kod BLIK w aplikacji banku."
                PaymentMethod.Card -> "Zapłacisz kartą lub telefonem na terminalu."
                PaymentMethod.Cash -> when (vm.orderType) {
                    OrderType.Delivery -> "Zapłacisz gotówką kurierowi."
                    else -> "Zapłacisz gotówką przy kasie."
                }
            },
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )

        SectionTitle("Uwagi do zamówienia")
        OutlinedTextField(
            value = vm.orderNote,
            onValueChange = { if (it.length <= 300) vm.orderNote = it },
            label = { Text("np. alergie, prośby do kuchni") },
            minLines = 2,
            modifier = Modifier.fillMaxWidth(),
        )
        Spacer(Modifier.height(8.dp))
    }
}

@Composable
private fun OrderSummaryCard(
    vm: OrderViewModel,
    /** true tylko gdy karta ma ograniczoną wysokość (układ dwukolumnowy). */
    scrollItems: Boolean,
    showErrors: Boolean,
    onSubmit: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Card(
        modifier = modifier,
        shape = RoundedCornerShape(24.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        elevation = CardDefaults.cardElevation(defaultElevation = 4.dp),
    ) {
        Column(Modifier.padding(24.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text("Podsumowanie", style = MaterialTheme.typography.headlineSmall)
            Column(
                if (scrollItems) Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState())
                else Modifier,
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                vm.cart.forEach { item ->
                    Row(Modifier.fillMaxWidth()) {
                        Text("${item.quantity}×", style = MaterialTheme.typography.bodyLarge,
                            modifier = Modifier.padding(end = 8.dp))
                        Column(Modifier.weight(1f)) {
                            Text(item.dish.name, style = MaterialTheme.typography.bodyLarge)
                            if (item.options.isNotEmpty()) {
                                Text(item.options.joinToString(", ") { it.name },
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                        }
                        Text(formatPrice(item.total), style = MaterialTheme.typography.bodyLarge)
                    }
                }
            }
            HorizontalDivider()
            PriceSummaryBlock(vm)

            if (showErrors && vm.validationErrors.isNotEmpty()) {
                Column {
                    vm.validationErrors.forEach {
                        Text("• $it", color = MaterialTheme.colorScheme.error)
                    }
                }
            }

            Button(
                onClick = onSubmit,
                enabled = !vm.isSubmitting && vm.cart.isNotEmpty(),
                shape = RoundedCornerShape(16.dp),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(64.dp),
            ) {
                if (vm.isSubmitting) {
                    CircularProgressIndicator(
                        color = MaterialTheme.colorScheme.onPrimary,
                        strokeWidth = 3.dp,
                        modifier = Modifier.size(28.dp),
                    )
                } else {
                    Text("Zamawiam i płacę · ${formatPrice(vm.summary.total)}", fontSize = 18.sp)
                }
            }
        }
    }
}

@Composable
private fun SectionTitle(text: String) {
    Text(text, style = MaterialTheme.typography.titleLarge, modifier = Modifier.padding(top = 8.dp))
}

@Composable
private fun ChoiceTile(
    selected: Boolean,
    emoji: String,
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = MaterialTheme.colorScheme
    Surface(
        shape = RoundedCornerShape(20.dp),
        color = if (selected) colors.primaryContainer else colors.surface,
        border = BorderStroke(if (selected) 3.dp else 1.dp, if (selected) colors.primary else colors.outlineVariant),
        modifier = modifier.selectable(selected = selected, onClick = onClick, role = Role.RadioButton),
    ) {
        Column(
            Modifier.padding(vertical = 20.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text(emoji, fontSize = 40.sp)
            Text(label, style = MaterialTheme.typography.titleMedium)
        }
    }
}
