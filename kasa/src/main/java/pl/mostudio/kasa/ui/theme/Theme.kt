package pl.mostudio.kasa.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp

val Teal = Color(0xFF00796B)
val TealDark = Color(0xFF004D40)
val TealLight = Color(0xFFB2DFDB)
val Background = Color(0xFFF2F6F5)
val Ink = Color(0xFF1B2B28)
val SaleRed = Color(0xFFD32F2F)
val Amber = Color(0xFFFFB300)
val OkGreen = Color(0xFF2E7D32)

/** Kolory sklepu do wyboru w panelu (nazwa, główny, ciemny, jasny). */
enum class BrandColor(val key: String, val label: String, val main: Color, val dark: Color, val light: Color) {
    Teal("teal", "Morski", Color(0xFF00796B), Color(0xFF004D40), Color(0xFFB2DFDB)),
    Blue("blue", "Niebieski", Color(0xFF1565C0), Color(0xFF0D3C7A), Color(0xFFBBDEFB)),
    Green("green", "Zielony", Color(0xFF2E7D32), Color(0xFF1B4D1E), Color(0xFFC8E6C9)),
    Red("red", "Czerwony", Color(0xFFC62828), Color(0xFF7F1414), Color(0xFFFFCDD2)),
    Purple("purple", "Fioletowy", Color(0xFF6A1B9A), Color(0xFF3F0E5E), Color(0xFFE1BEE7)),
    Orange("orange", "Pomarańczowy", Color(0xFFD84315), Color(0xFF8A2A0B), Color(0xFFFFCCBC)),
    Pink("pink", "Różowy", Color(0xFFAD1457), Color(0xFF6A0C35), Color(0xFFF8BBD0)),
    Navy("navy", "Granatowy", Color(0xFF283593), Color(0xFF151C55), Color(0xFFC5CAE9)),
    ;

    companion object {
        fun of(key: String): BrandColor = entries.firstOrNull { it.key == key } ?: Teal
    }
}

private fun colorsFor(brand: BrandColor) = lightColorScheme(
    primary = brand.main,
    onPrimary = Color.White,
    primaryContainer = brand.light,
    onPrimaryContainer = brand.dark,
    secondary = Color(0xFF455A64),
    onSecondary = Color.White,
    secondaryContainer = Color(0xFFE0E7E6),
    onSecondaryContainer = Ink,
    background = Background,
    onBackground = Ink,
    surface = Color.White,
    onSurface = Ink,
    surfaceVariant = Color(0xFFE8EEED),
    onSurfaceVariant = Color(0xFF52615E),
    error = SaleRed,
)

private val typography = Typography(
    displayMedium = TextStyle(fontSize = 48.sp, fontWeight = FontWeight.Bold),
    headlineLarge = TextStyle(fontSize = 34.sp, fontWeight = FontWeight.Bold),
    headlineMedium = TextStyle(fontSize = 28.sp, fontWeight = FontWeight.Bold),
    headlineSmall = TextStyle(fontSize = 23.sp, fontWeight = FontWeight.Bold),
    titleLarge = TextStyle(fontSize = 21.sp, fontWeight = FontWeight.SemiBold),
    titleMedium = TextStyle(fontSize = 18.sp, fontWeight = FontWeight.SemiBold),
    bodyLarge = TextStyle(fontSize = 17.sp),
    bodyMedium = TextStyle(fontSize = 15.sp),
    labelLarge = TextStyle(fontSize = 18.sp, fontWeight = FontWeight.SemiBold),
)

@Composable
fun KasaTheme(brand: String = BrandColor.Teal.key, content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = colorsFor(BrandColor.of(brand)), typography = typography, content = content)
}
