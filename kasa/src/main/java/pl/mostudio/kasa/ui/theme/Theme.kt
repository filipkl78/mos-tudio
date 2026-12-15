package pl.mostudio.kasa.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import pl.mostudio.kasa.R

/** Krój pisma kasy: IBM Plex Sans (licencja OFL) — polskie i ukraińskie znaki. */
val Plex = FontFamily(
    Font(R.font.plex_sans_regular, FontWeight.Normal),
    Font(R.font.plex_sans_medium, FontWeight.Medium),
    Font(R.font.plex_sans_semibold, FontWeight.SemiBold),
    Font(R.font.plex_sans_bold, FontWeight.Bold),
)

/** Krój jak na wydruku z drukarki paragonów. */
val PlexMono = FontFamily(
    Font(R.font.plex_mono_regular, FontWeight.Normal),
    Font(R.font.plex_mono_semibold, FontWeight.SemiBold),
    Font(R.font.plex_mono_semibold, FontWeight.Bold),
)

/** Kolory sklepu do wyboru w panelu (nazwa, główny, ciemny, jasny). */
enum class BrandColor(val key: String, val label: String, val main: Color, val dark: Color, val light: Color) {
    Teal("teal", "Morski", Color(0xFF00695C), Color(0xFF004A41), Color(0xFFDCEEEB)),
    Blue("blue", "Niebieski", Color(0xFF0B5CAD), Color(0xFF07407A), Color(0xFFDDE9F6)),
    Green("green", "Zielony", Color(0xFF1E7B34), Color(0xFF145424), Color(0xFFDDEFE1)),
    Red("red", "Czerwony", Color(0xFFC8102E), Color(0xFF8A0B20), Color(0xFFF8DDE1)),
    Purple("purple", "Fioletowy", Color(0xFF5B2A86), Color(0xFF3D1C5A), Color(0xFFE9E0F1)),
    Orange("orange", "Pomarańczowy", Color(0xFFC9500E), Color(0xFF8A3709), Color(0xFFF8E4D7)),
    Pink("pink", "Różowy", Color(0xFFA8124B), Color(0xFF730C33), Color(0xFFF5DCE5)),
    Navy("navy", "Granatowy", Color(0xFF1B2A5C), Color(0xFF111B3C), Color(0xFFDFE3EF)),
    /** Styl dyskontu: czerwony nagłówek, żółte etykiety z cenami, zielony przycisk płacenia. */
    Discount("dyskont", "Dyskont (czerwony i żółte ceny)", Color(0xFFD51F26), Color(0xFF9E1218), Color(0xFFFFF4C4)),
    ;

    companion object {
        fun of(key: String): BrandColor = entries.firstOrNull { it.key == key } ?: Teal
    }
}

/** Kolory ekranu kasy. W trybie wysokiego kontrastu wszystkie się zmieniają. */
@Immutable
data class Palette(
    val bg: Color,
    val panel: Color,
    val field: Color,
    val line: Color,
    val lineStrong: Color,
    val ink: Color,
    val ink2: Color,
    val ink3: Color,
    val brand: Color,
    val brandDark: Color,
    val brandSoft: Color,
    val onBrand: Color,
    val sale: Color,
    val saleSoft: Color,
    val ok: Color,
    val okSoft: Color,
    val warn: Color,
    val warnSoft: Color,
    val info: Color,
    val infoSoft: Color,
    val bar: Color,
    val onBar: Color,
    val selected: Color,
    val highContrast: Boolean,
    /** Żółta etykieta pod ceną (jak na półce w dyskoncie); null = zwykła cena. */
    val priceTag: Color? = null,
    /** Pasek pod nagłówkiem w drugim kolorze sklepu; null = bez paska. */
    val stripe: Color? = null,
)

fun lightPalette(brand: BrandColor) = if (brand == BrandColor.Discount) discountPalette() else Palette(
    bg = Color(0xFFECEEF1),
    panel = Color.White,
    field = Color(0xFFF4F5F7),
    line = Color(0xFFD7DBE0),
    lineStrong = Color(0xFFB6BDC6),
    ink = Color(0xFF14181D),
    ink2 = Color(0xFF4A5360),
    ink3 = Color(0xFF7A8490),
    brand = brand.main,
    brandDark = brand.dark,
    brandSoft = brand.light,
    onBrand = Color.White,
    sale = Color(0xFFC8102E),
    saleSoft = Color(0xFFFBE3E6),
    ok = Color(0xFF1B7A38),
    okSoft = Color(0xFFE2F2E6),
    warn = Color(0xFF8F5300),
    warnSoft = Color(0xFFFFF1CC),
    info = Color(0xFF1D4F91),
    infoSoft = Color(0xFFE3ECF8),
    bar = Color(0xFFF7F8FA),
    onBar = Color(0xFF2B323B),
    selected = Color(0xFFFFF4C2),
    highContrast = false,
)

/** Dyskont: białe tło, czerwony nagłówek, żółte ceny, zielone „Zapłać”. */
fun discountPalette() = Palette(
    bg = Color(0xFFF2F2F2),
    panel = Color.White,
    field = Color(0xFFF5F5F5),
    line = Color(0xFFDADADA),
    lineStrong = Color(0xFFB8B8B8),
    ink = Color(0xFF151515),
    ink2 = Color(0xFF4B4B4B),
    ink3 = Color(0xFF7D7D7D),
    brand = BrandColor.Discount.main,
    brandDark = BrandColor.Discount.dark,
    brandSoft = Color(0xFFFDE3E4),
    onBrand = Color.White,
    sale = Color(0xFFD51F26),
    saleSoft = Color(0xFFFFF4C4),
    ok = Color(0xFF1E8A3A),
    okSoft = Color(0xFFE2F3E6),
    warn = Color(0xFF8F5300),
    warnSoft = Color(0xFFFFF1CC),
    info = Color(0xFF1D4F91),
    infoSoft = Color(0xFFE3ECF8),
    bar = Color.White,
    onBar = Color(0xFF222222),
    selected = Color(0xFFFFF4C4),
    highContrast = false,
    priceTag = Color(0xFFFFD200),
    stripe = Color(0xFFFFD200),
)

/** Wysoki kontrast: czarne tło, białe napisy, żółte przyciski. */
fun contrastPalette() = Palette(
    bg = Color.Black,
    panel = Color(0xFF0D0D0D),
    field = Color(0xFF1A1A1A),
    line = Color(0xFFE6E6E6),
    lineStrong = Color.White,
    ink = Color.White,
    ink2 = Color(0xFFEDEDED),
    ink3 = Color(0xFFD0D0D0),
    brand = Color(0xFFFFD400),
    brandDark = Color(0xFFFFE566),
    brandSoft = Color(0xFF332B00),
    onBrand = Color.Black,
    sale = Color(0xFFFF8A8A),
    saleSoft = Color(0xFF3A1010),
    ok = Color(0xFF7CF0A3),
    okSoft = Color(0xFF0F2E1A),
    warn = Color(0xFFFFD400),
    warnSoft = Color(0xFF332B00),
    info = Color(0xFF9CC8FF),
    infoSoft = Color(0xFF0F2038),
    bar = Color.Black,
    onBar = Color.White,
    selected = Color(0xFF4D4000),
    highContrast = true,
)

val LocalPalette = staticCompositionLocalOf { lightPalette(BrandColor.Teal) }

/** Skrót: `K.p.brand`, `K.p.ink` itd. */
object K {
    val p: Palette
        @Composable @ReadOnlyComposable get() = LocalPalette.current

    /** Zaokrąglenie paneli i przycisków (jak w prawdziwych kasach — prawie kanciaste). */
    val radius = 6.dp
    val radiusSmall = 4.dp
}

// Zostawione dla starszych ekranów (te same odcienie co w palecie).
val SaleRed = Color(0xFFC8102E)
val Amber = Color(0xFFF2A900)
val OkGreen = Color(0xFF1B7A38)
val Ink = Color(0xFF14181D)

/** Cyfry o stałej szerokości — kolumny cen się nie „rozjeżdżają”. */
const val TABULAR = "tnum"

private val typography = Typography(
    displayLarge = TextStyle(fontFamily = Plex, fontSize = 56.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-0.5).sp),
    displayMedium = TextStyle(fontFamily = Plex, fontSize = 44.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-0.5).sp),
    displaySmall = TextStyle(fontFamily = Plex, fontSize = 36.sp, fontWeight = FontWeight.SemiBold),
    headlineLarge = TextStyle(fontFamily = Plex, fontSize = 32.sp, fontWeight = FontWeight.SemiBold),
    headlineMedium = TextStyle(fontFamily = Plex, fontSize = 27.sp, fontWeight = FontWeight.SemiBold),
    headlineSmall = TextStyle(fontFamily = Plex, fontSize = 23.sp, fontWeight = FontWeight.SemiBold),
    titleLarge = TextStyle(fontFamily = Plex, fontSize = 21.sp, fontWeight = FontWeight.SemiBold),
    titleMedium = TextStyle(fontFamily = Plex, fontSize = 18.sp, fontWeight = FontWeight.Medium),
    titleSmall = TextStyle(fontFamily = Plex, fontSize = 16.sp, fontWeight = FontWeight.Medium),
    bodyLarge = TextStyle(fontFamily = Plex, fontSize = 18.sp, lineHeight = 25.sp),
    bodyMedium = TextStyle(fontFamily = Plex, fontSize = 16.sp, lineHeight = 22.sp),
    bodySmall = TextStyle(fontFamily = Plex, fontSize = 14.sp, lineHeight = 19.sp),
    labelLarge = TextStyle(fontFamily = Plex, fontSize = 18.sp, fontWeight = FontWeight.SemiBold),
    labelMedium = TextStyle(fontFamily = Plex, fontSize = 15.sp, fontWeight = FontWeight.Medium),
    labelSmall = TextStyle(fontFamily = Plex, fontSize = 13.sp, fontWeight = FontWeight.Medium),
)

private fun colorsFor(p: Palette) = if (p.highContrast) darkColorScheme(
    primary = p.brand, onPrimary = p.onBrand, primaryContainer = p.brandSoft, onPrimaryContainer = p.brand,
    secondary = p.ink2, onSecondary = Color.Black, secondaryContainer = p.field, onSecondaryContainer = p.ink,
    background = p.bg, onBackground = p.ink, surface = p.panel, onSurface = p.ink,
    surfaceVariant = p.field, onSurfaceVariant = p.ink2, outline = p.line, outlineVariant = p.line, error = p.sale,
) else lightColorScheme(
    primary = p.brand, onPrimary = p.onBrand, primaryContainer = p.brandSoft, onPrimaryContainer = p.brandDark,
    secondary = Color(0xFF3D4651), onSecondary = Color.White, secondaryContainer = Color(0xFFE3E6EA), onSecondaryContainer = p.ink,
    tertiary = p.info, background = p.bg, onBackground = p.ink, surface = p.panel, onSurface = p.ink,
    surfaceVariant = p.field, onSurfaceVariant = p.ink2, surfaceContainer = p.panel, surfaceContainerHigh = p.panel,
    surfaceContainerHighest = p.field, surfaceContainerLow = p.panel, outline = p.lineStrong, outlineVariant = p.line,
    error = p.sale,
)

/**
 * Motyw kasy. [largeText] powiększa wszystkie napisy o 25%, [highContrast] włącza czarno-żółte kolory
 * (przyciski „Duży tekst” i „Kontrast” na ekranie kasy).
 */
@Composable
fun KasaTheme(
    brand: String = BrandColor.Teal.key,
    largeText: Boolean = false,
    highContrast: Boolean = false,
    content: @Composable () -> Unit,
) {
    val palette = if (highContrast) contrastPalette() else lightPalette(BrandColor.of(brand))
    val density = LocalDensity.current
    val scaled = if (largeText) Density(density.density, density.fontScale * 1.25f) else density
    CompositionLocalProvider(LocalPalette provides palette, LocalDensity provides scaled) {
        MaterialTheme(colorScheme = colorsFor(palette), typography = typography) {
            // Kolor tekstu zawsze z palety (też w trybie wysokiego kontrastu)
            CompositionLocalProvider(androidx.compose.material3.LocalContentColor provides palette.ink, content = content)
        }
    }
}

/** Kolor pośredni (np. delikatne tło w kolorze sklepu). */
fun Color.mix(other: Color, amount: Float): Color = lerp(this, other, amount)
