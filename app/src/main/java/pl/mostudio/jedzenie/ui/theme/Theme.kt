package pl.mostudio.jedzenie.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp

val Orange = Color(0xFFE65100)
val OrangeLight = Color(0xFFFFE0B2)
val Cream = Color(0xFFFFF8F3)
val Brown = Color(0xFF3E2723)
val Green = Color(0xFF2E7D32)

private val colors = lightColorScheme(
    primary = Orange,
    onPrimary = Color.White,
    primaryContainer = OrangeLight,
    onPrimaryContainer = Brown,
    secondary = Color(0xFF6D4C41),
    onSecondary = Color.White,
    secondaryContainer = Color(0xFFF3E5DC),
    onSecondaryContainer = Brown,
    tertiary = Green,
    background = Cream,
    onBackground = Brown,
    surface = Color.White,
    onSurface = Brown,
    surfaceVariant = Color(0xFFF5EDE6),
    onSurfaceVariant = Color(0xFF6D5D55),
)

// Większe fonty — aplikacja jest obsługiwana dotykiem na tablecie, często z odległości.
private val typography = Typography(
    headlineMedium = TextStyle(fontSize = 30.sp, fontWeight = FontWeight.Bold),
    headlineSmall = TextStyle(fontSize = 24.sp, fontWeight = FontWeight.Bold),
    titleLarge = TextStyle(fontSize = 22.sp, fontWeight = FontWeight.SemiBold),
    titleMedium = TextStyle(fontSize = 18.sp, fontWeight = FontWeight.SemiBold),
    bodyLarge = TextStyle(fontSize = 17.sp),
    bodyMedium = TextStyle(fontSize = 15.sp),
    labelLarge = TextStyle(fontSize = 16.sp, fontWeight = FontWeight.SemiBold),
)

@Composable
fun FoodTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = colors, typography = typography, content = content)
}
