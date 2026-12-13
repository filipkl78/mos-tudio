package pl.mostudio.jedzenie.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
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
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import pl.mostudio.jedzenie.data.OrderStage
import pl.mostudio.jedzenie.data.OrderType
import pl.mostudio.jedzenie.data.PlacedOrder
import pl.mostudio.jedzenie.data.formatPrice
import pl.mostudio.jedzenie.ui.OrderViewModel

@Composable
fun OrderStatusScreen(vm: OrderViewModel) {
    val order = vm.placedOrder ?: return

    BoxWithConstraints(Modifier.fillMaxSize()) {
        val wide = maxWidth >= WideLayoutBreakpoint
        val content: @Composable () -> Unit = {
            StatusPanel(order, vm.orderStage, onNewOrder = vm::startNewOrder)
            OrderDetailsCard(order)
        }
        if (wide) {
            Row(
                Modifier.fillMaxSize().padding(40.dp),
                horizontalArrangement = Arrangement.spacedBy(40.dp, Alignment.CenterHorizontally),
                verticalAlignment = Alignment.CenterVertically,
            ) { content() }
        } else {
            Column(
                Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState())
                    .padding(32.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(32.dp),
            ) { content() }
        }
    }
}

@Composable
private fun StatusPanel(order: PlacedOrder, stage: OrderStage, onNewOrder: () -> Unit) {
    Column(
        Modifier.widthIn(max = 480.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text("🎉", fontSize = 72.sp)
        Text("Dziękujemy, ${order.customerName}!", style = MaterialTheme.typography.headlineMedium)
        Text("Numer zamówienia", color = MaterialTheme.colorScheme.onSurfaceVariant)
        Text(
            "#${order.number}",
            fontSize = 72.sp,
            fontWeight = FontWeight.Black,
            color = MaterialTheme.colorScheme.primary,
        )
        if (stage != OrderStage.Completed) {
            Text("Szacowany czas: ok. ${order.estimatedMinutes} min", style = MaterialTheme.typography.titleMedium)
        }

        Column(
            Modifier
                .fillMaxWidth()
                .padding(vertical = 16.dp),
            verticalArrangement = Arrangement.spacedBy(0.dp),
        ) {
            OrderStage.entries.forEachIndexed { index, s ->
                StageRow(
                    label = s.label(order.type),
                    reached = s.ordinal <= stage.ordinal,
                    current = s == stage,
                    showConnector = index < OrderStage.entries.lastIndex,
                )
            }
        }

        Button(
            onClick = onNewOrder,
            shape = RoundedCornerShape(16.dp),
            modifier = Modifier
                .fillMaxWidth()
                .height(60.dp),
        ) {
            Text("Nowe zamówienie")
        }
    }
}

@Composable
private fun StageRow(label: String, reached: Boolean, current: Boolean, showConnector: Boolean) {
    val active = MaterialTheme.colorScheme.primary
    val inactive = MaterialTheme.colorScheme.outlineVariant
    Row {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Box(
                Modifier
                    .size(36.dp)
                    .background(if (reached) active else inactive, CircleShape),
                contentAlignment = Alignment.Center,
            ) {
                if (reached) Icon(Icons.Filled.Check, contentDescription = null, tint = Color.White)
            }
            if (showConnector) {
                Box(
                    Modifier
                        .width(4.dp)
                        .height(28.dp)
                        .background(if (reached) active else inactive)
                )
            }
        }
        Text(
            label,
            style = if (current) MaterialTheme.typography.titleLarge else MaterialTheme.typography.bodyLarge,
            color = if (reached) MaterialTheme.colorScheme.onSurface else MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(start = 16.dp, top = 4.dp),
        )
    }
}

@Composable
private fun OrderDetailsCard(order: PlacedOrder) {
    Card(
        modifier = Modifier.widthIn(max = 460.dp).fillMaxWidth(),
        shape = RoundedCornerShape(24.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        elevation = CardDefaults.cardElevation(defaultElevation = 4.dp),
    ) {
        Column(Modifier.padding(24.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text("Szczegóły", style = MaterialTheme.typography.headlineSmall)
            Text("${order.type.emoji} ${order.type.label}" + when (order.type) {
                OrderType.DineIn -> " · stolik ${order.tableNumber}"
                OrderType.Delivery -> " · ${order.address}"
                OrderType.Pickup -> ""
            }, style = MaterialTheme.typography.bodyLarge)
            Text("Płatność: ${order.payment.label}", style = MaterialTheme.typography.bodyLarge)
            if (order.note.isNotBlank()) {
                Text("Uwagi: ${order.note}", style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            HorizontalDivider(Modifier.padding(vertical = 8.dp))
            order.items.forEach { item ->
                Row(Modifier.fillMaxWidth()) {
                    Text("${item.quantity}× ${item.dish.name}", modifier = Modifier.weight(1f))
                    Text(formatPrice(item.total))
                }
            }
            HorizontalDivider(Modifier.padding(vertical = 8.dp))
            if (order.summary.discount > 0) SummaryRow("Rabat", formatPrice(-order.summary.discount))
            if (order.summary.deliveryFee > 0) SummaryRow("Dostawa", formatPrice(order.summary.deliveryFee))
            SummaryRow("Razem", formatPrice(order.summary.total), bold = true)
        }
    }
}
