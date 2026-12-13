package pl.mostudio.jedzenie.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.FilledTonalIconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import pl.mostudio.jedzenie.data.Dish

/** Kolorowe tło z emoji w miejscu zdjęcia dania (zdjęcia można podpiąć później). */
@Composable
fun DishImage(dish: Dish, modifier: Modifier = Modifier, emojiSize: Int = 56) {
    val (top, bottom) = categoryGradient(dish.categoryId)
    Box(
        modifier = modifier.background(Brush.verticalGradient(listOf(top, bottom))),
        contentAlignment = Alignment.Center,
    ) {
        Text(dish.emoji, fontSize = emojiSize.sp)
    }
}

private fun categoryGradient(categoryId: String): Pair<Color, Color> = when (categoryId) {
    "pizza" -> Color(0xFFFFCCBC) to Color(0xFFFF8A65)
    "burgers" -> Color(0xFFFFE0B2) to Color(0xFFFFB74D)
    "pierogi" -> Color(0xFFFFF9C4) to Color(0xFFFFE082)
    "salads" -> Color(0xFFDCEDC8) to Color(0xFFAED581)
    "soups" -> Color(0xFFFFECB3) to Color(0xFFFFCA28)
    "desserts" -> Color(0xFFF8BBD0) to Color(0xFFF48FB1)
    "drinks" -> Color(0xFFB3E5FC) to Color(0xFF4FC3F7)
    else -> Color(0xFFEEEEEE) to Color(0xFFBDBDBD)
}

@Composable
fun QuantityStepper(
    quantity: Int,
    onMinus: () -> Unit,
    onPlus: () -> Unit,
    buttonSize: Dp = 40.dp,
    minusEnabled: Boolean = true,
) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        FilledTonalIconButton(onClick = onMinus, enabled = minusEnabled, modifier = Modifier.size(buttonSize)) {
            Text("−", fontSize = 22.sp, fontWeight = FontWeight.Bold)
        }
        Text(
            "$quantity",
            style = MaterialTheme.typography.titleMedium,
            textAlign = TextAlign.Center,
            modifier = Modifier.widthIn(min = 28.dp),
        )
        FilledTonalIconButton(onClick = onPlus, modifier = Modifier.size(buttonSize)) {
            Text("+", fontSize = 22.sp, fontWeight = FontWeight.Bold)
        }
    }
}

@Composable
fun TagChip(text: String) {
    val color = when (text) {
        "wege" -> Color(0xFF2E7D32)
        "ostre" -> Color(0xFFC62828)
        else -> MaterialTheme.colorScheme.secondary
    }
    Text(
        text = text,
        color = Color.White,
        style = MaterialTheme.typography.labelMedium,
        modifier = Modifier
            .background(color, RoundedCornerShape(50))
            .padding(horizontal = 10.dp, vertical = 3.dp),
    )
}

@Composable
fun SummaryRow(label: String, value: String, bold: Boolean = false, valueColor: Color = Color.Unspecified) {
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        val style = if (bold) MaterialTheme.typography.titleLarge else MaterialTheme.typography.bodyLarge
        Text(label, style = style)
        Text(value, style = style, color = valueColor)
    }
}
