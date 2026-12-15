package pl.mostudio.kasa.ui.screens

import android.graphics.BitmapFactory
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import pl.mostudio.kasa.data.Grosze
import pl.mostudio.kasa.data.Product
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.ui.i18n.Lang
import pl.mostudio.kasa.ui.icons.Ic
import pl.mostudio.kasa.ui.icons.Pictograms
import pl.mostudio.kasa.ui.theme.K
import pl.mostudio.kasa.ui.theme.Palette
import pl.mostudio.kasa.ui.theme.TABULAR

/*
 * Wspólne klocki wyglądu kasy: płaskie panele z cienką ramką, kanciaste przyciski, ikony liniowe,
 * piktogramy produktów i flagi. Bez emoji, gradientów i cieni — jak w terminalach sklepowych.
 */

/** Ikona liniowa w kolorze tekstu (albo [tint]). */
@Composable
fun KIcon(icon: ImageVector, modifier: Modifier = Modifier, size: Dp = 24.dp, tint: Color = LocalContentColor.current, description: String? = null) {
    Icon(icon, contentDescription = description, tint = tint, modifier = modifier.size(size))
}

/** Biały panel z cienką ramką. */
@Composable
fun Panel(
    modifier: Modifier = Modifier,
    padding: PaddingValues = PaddingValues(16.dp),
    color: Color = K.p.panel,
    border: Color = K.p.line,
    content: @Composable ColumnScope.() -> Unit,
) {
    Surface(modifier = modifier, color = color, contentColor = K.p.ink, shape = RoundedCornerShape(K.radius), border = BorderStroke(1.dp, border)) {
        Column(Modifier.padding(padding), content = content)
    }
}

enum class BtnKind { Primary, Secondary, Pay, Danger, Ghost, Dark, Soft }

private data class BtnColors(val bg: Color, val fg: Color, val border: Color?, val pressed: Color)

@Composable
private fun colorsFor(kind: BtnKind, p: Palette): BtnColors = when (kind) {
    BtnKind.Primary -> BtnColors(p.brand, p.onBrand, null, p.brandDark)
    BtnKind.Pay -> if (p.highContrast) BtnColors(p.brand, p.onBrand, null, p.brandDark) else BtnColors(p.ok, Color.White, null, Color(0xFF145C2A))
    BtnKind.Danger -> BtnColors(p.panel, p.sale, p.sale, p.saleSoft)
    BtnKind.Secondary -> BtnColors(p.panel, p.ink, p.lineStrong, p.field)
    BtnKind.Ghost -> BtnColors(Color.Transparent, p.ink, null, p.field)
    BtnKind.Dark -> if (p.highContrast) BtnColors(p.panel, p.ink, p.lineStrong, p.field) else BtnColors(Color(0xFF2B323B), Color.White, null, Color(0xFF1B2027))
    BtnKind.Soft -> BtnColors(p.brandSoft, if (p.highContrast) p.brand else p.brandDark, null, p.brandSoft)
}

/** Przycisk kasy: płaski, prostokątny, z opcjonalną ikoną. */
@Composable
fun KButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    kind: BtnKind = BtnKind.Primary,
    icon: ImageVector? = null,
    enabled: Boolean = true,
    height: Dp = 56.dp,
    fontSize: TextUnit = 18.sp,
    trailing: String? = null,
    center: Boolean = true,
) {
    val p = K.p
    val c = colorsFor(kind, p)
    val interaction = remember { MutableInteractionSource() }
    val pressed by interaction.collectIsPressedAsState()
    val bg = when {
        !enabled -> p.field
        pressed -> c.pressed
        else -> c.bg
    }
    val fg = if (enabled) c.fg else p.ink3
    Row(
        modifier
            .heightIn(min = height)
            .clip(RoundedCornerShape(K.radius))
            .background(bg)
            .then(if (c.border != null && enabled) Modifier.border(1.dp, c.border, RoundedCornerShape(K.radius)) else if (!enabled) Modifier.border(1.dp, p.line, RoundedCornerShape(K.radius)) else Modifier)
            .clickable(interactionSource = interaction, indication = null, enabled = enabled, onClick = onClick)
            .padding(horizontal = 18.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = if (center && trailing == null) Arrangement.Center else Arrangement.Start,
    ) {
        if (icon != null) {
            KIcon(icon, size = 24.dp, tint = fg)
            Spacer(Modifier.width(10.dp))
        }
        Text(text, color = fg, fontSize = fontSize, fontWeight = FontWeight.SemiBold, maxLines = 2, overflow = TextOverflow.Ellipsis,
            textAlign = if (center && trailing == null) TextAlign.Center else TextAlign.Start,
            modifier = if (trailing != null) Modifier.weight(1f) else Modifier)
        if (trailing != null) {
            Text(trailing, color = fg, fontSize = fontSize * 1.15f, fontWeight = FontWeight.SemiBold, style = TextStyle(fontFeatureSettings = TABULAR))
        }
    }
}

/** Przycisk paska narzędzi (dół ekranu): ikona i podpis. */
@Composable
fun ToolButton(
    icon: ImageVector,
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    selected: Boolean = false,
    danger: Boolean = false,
    enabled: Boolean = true,
    leading: (@Composable () -> Unit)? = null,
) {
    val p = K.p
    val fg = when {
        !enabled -> p.ink3
        danger -> p.sale
        selected -> if (p.highContrast) p.brand else p.brandDark
        else -> p.onBar
    }
    Row(
        modifier
            .height(56.dp)
            .clip(RoundedCornerShape(K.radius))
            .background(if (selected) p.brandSoft else p.panel)
            .border(1.dp, if (selected) p.brand else p.line, RoundedCornerShape(K.radius))
            .clickable(enabled = enabled, onClick = onClick)
            .padding(horizontal = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        if (leading != null) leading() else KIcon(icon, size = 24.dp, tint = fg)
        Text(label, color = fg, fontSize = 16.sp, fontWeight = FontWeight.Medium, maxLines = 1)
    }
}

/** Mały napis nad sekcją. */
@Composable
fun SectionLabel(text: String, modifier: Modifier = Modifier) {
    Text(text, modifier = modifier, color = K.p.ink2, fontSize = 14.sp, fontWeight = FontWeight.Medium, letterSpacing = 0.2.sp)
}

/** Kwota z cyframi o stałej szerokości. */
@Composable
fun Money(value: Grosze, modifier: Modifier = Modifier, size: TextUnit = 18.sp, weight: FontWeight = FontWeight.Medium, color: Color = Color.Unspecified) {
    Text(formatPrice(value), modifier = modifier, fontSize = size, fontWeight = weight, color = color, maxLines = 1,
        style = TextStyle(fontFeatureSettings = TABULAR))
}

/** Krótka etykieta (np. „−30%”, „18+”, „z kartą”). */
@Composable
fun Tag(text: String, color: Color = K.p.sale, background: Color = K.p.saleSoft, modifier: Modifier = Modifier) {
    Text(
        text,
        color = color,
        fontSize = 13.sp,
        fontWeight = FontWeight.SemiBold,
        maxLines = 1,
        modifier = modifier.clip(RoundedCornerShape(K.radiusSmall)).background(background).padding(horizontal = 6.dp, vertical = 2.dp),
    )
}

@Composable
fun HLine(modifier: Modifier = Modifier, color: Color = K.p.line) {
    Box(modifier.fillMaxWidth().height(1.dp).background(color))
}

enum class NoticeKind { Info, Ok, Warn, Error }

/** Pasek komunikatu z ikoną. */
@Composable
fun NoticeStrip(text: String, kind: NoticeKind, modifier: Modifier = Modifier, action: (@Composable RowScope.() -> Unit)? = null) {
    val p = K.p
    val (fg, bg, icon) = when (kind) {
        NoticeKind.Info -> Triple(p.info, p.infoSoft, Ic.info)
        NoticeKind.Ok -> Triple(p.ok, p.okSoft, Ic.checkCircle)
        NoticeKind.Warn -> Triple(p.warn, p.warnSoft, Ic.alert)
        NoticeKind.Error -> Triple(p.sale, p.saleSoft, Ic.alert)
    }
    Row(
        modifier.fillMaxWidth().clip(RoundedCornerShape(K.radius)).background(bg)
            .border(1.dp, fg.copy(alpha = 0.35f), RoundedCornerShape(K.radius)).padding(horizontal = 14.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        KIcon(icon, size = 22.dp, tint = fg)
        Text(text, color = if (p.highContrast) p.ink else fg, fontSize = 17.sp, fontWeight = FontWeight.Medium, maxLines = 2,
            overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
        action?.invoke(this)
    }
}

/** Okienko kasy: biała karta z tytułem, krzyżykiem i przyciskami na dole. */
@Composable
fun KDialog(
    title: String,
    onDismiss: (() -> Unit)?,
    width: Dp = 560.dp,
    icon: ImageVector? = null,
    scroll: Boolean = true,
    actions: (@Composable RowScope.() -> Unit)? = null,
    content: @Composable ColumnScope.() -> Unit,
) {
    // W podglądzie (zrzuty ekranu) okienko rysujemy w tym samym oknie, z przyciemnionym tłem
    if (androidx.compose.ui.platform.LocalInspectionMode.current) {
        Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.45f)), contentAlignment = Alignment.Center) {
            DialogCard(title, onDismiss, width, icon, scroll, actions, content)
        }
        return
    }
    Dialog(onDismissRequest = { onDismiss?.invoke() }, properties = DialogProperties(usePlatformDefaultWidth = false, dismissOnClickOutside = onDismiss != null)) {
        DialogCard(title, onDismiss, width, icon, scroll, actions, content)
    }
}

@Composable
private fun DialogCard(
    title: String,
    onDismiss: (() -> Unit)?,
    width: Dp,
    icon: ImageVector?,
    scroll: Boolean,
    actions: (@Composable RowScope.() -> Unit)?,
    content: @Composable ColumnScope.() -> Unit,
) {
    run {
        val p = K.p
        val onActivity = LocalUserActivity.current
        Surface(color = p.panel, contentColor = p.ink, shape = RoundedCornerShape(8.dp), border = BorderStroke(1.dp, p.line),
            modifier = Modifier.widthIn(max = width).fillMaxWidth(0.94f).trackActivity(onActivity)) {
            Column {
                Row(Modifier.fillMaxWidth().padding(start = 22.dp, end = 8.dp, top = 8.dp, bottom = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                    if (icon != null) {
                        KIcon(icon, size = 26.dp, tint = p.brand)
                        Spacer(Modifier.width(12.dp))
                    }
                    Text(title, fontSize = 22.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f).padding(vertical = 10.dp))
                    if (onDismiss != null) {
                        Box(Modifier.size(52.dp).clip(RoundedCornerShape(K.radius)).clickable(onClick = onDismiss), contentAlignment = Alignment.Center) {
                            KIcon(Ic.close, size = 26.dp, tint = p.ink2, description = "Zamknij")
                        }
                    }
                }
                HLine()
                Column(
                    Modifier.padding(22.dp).then(if (scroll) Modifier.heightIn(max = 560.dp).verticalScroll(rememberScrollState()) else Modifier),
                    verticalArrangement = Arrangement.spacedBy(14.dp),
                    content = content,
                )
                if (actions != null) {
                    HLine()
                    Row(Modifier.fillMaxWidth().padding(16.dp), horizontalArrangement = Arrangement.spacedBy(12.dp), content = actions)
                }
            }
        }
    }
}

/** Klawisz klawiatury numerycznej. */
@Composable
fun Key(label: String, onClick: () -> Unit, modifier: Modifier = Modifier, icon: ImageVector? = null, height: Dp = 60.dp, emphasis: Boolean = false) {
    val p = K.p
    val interaction = remember { MutableInteractionSource() }
    val pressed by interaction.collectIsPressedAsState()
    Box(
        modifier.height(height).clip(RoundedCornerShape(K.radius))
            .background(if (pressed) p.line else if (emphasis) p.brandSoft else p.field)
            .border(1.dp, p.line, RoundedCornerShape(K.radius))
            .clickable(interactionSource = interaction, indication = null, onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        if (icon != null) KIcon(icon, size = 26.dp, tint = p.ink)
        else Text(label, fontSize = 26.sp, fontWeight = FontWeight.Medium, color = p.ink)
    }
}

/** Klawiatura 1–9, C, 0, ⌫ (albo z przecinkiem). */
@Composable
fun Keypad(onDigit: (Char) -> Unit, onBackspace: () -> Unit, onClear: () -> Unit, modifier: Modifier = Modifier, keyHeight: Dp = 60.dp, comma: Boolean = false) {
    val rows = listOf("123", "456", "789", if (comma) ",0<" else "C0<")
    Column(modifier, verticalArrangement = Arrangement.spacedBy(8.dp)) {
        rows.forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                row.forEach { k ->
                    when (k) {
                        '<' -> Key("", onBackspace, Modifier.weight(1f), icon = Ic.arrowLeft, height = keyHeight)
                        'C' -> Key("C", onClear, Modifier.weight(1f), height = keyHeight)
                        else -> Key(k.toString(), { onDigit(k) }, Modifier.weight(1f), height = keyHeight)
                    }
                }
            }
        }
    }
}

/** Pole z wpisanymi cyframi (jak wyświetlacz terminala). */
@Composable
fun Display(text: String, placeholder: String, modifier: Modifier = Modifier, height: Dp = 60.dp, size: TextUnit = 28.sp) {
    val p = K.p
    Box(
        modifier.fillMaxWidth().height(height).clip(RoundedCornerShape(K.radius)).background(p.panel)
            .border(2.dp, if (text.isEmpty()) p.lineStrong else p.brand, RoundedCornerShape(K.radius)).padding(horizontal = 16.dp),
        contentAlignment = Alignment.CenterStart,
    ) {
        if (text.isEmpty()) Text(placeholder, color = p.ink3, fontSize = 17.sp)
        else Text(text, fontSize = size, fontWeight = FontWeight.Medium, style = TextStyle(fontFeatureSettings = TABULAR, letterSpacing = 1.sp), maxLines = 1)
    }
}

private object PhotoCache {
    private val map = object : LinkedHashMap<String, ImageBitmap>(64, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, ImageBitmap>?) = size > 80
    }

    @Synchronized fun get(key: String): ImageBitmap? = map[key]
    @Synchronized fun put(key: String, value: ImageBitmap) { map[key] = value }
}

/** Zdjęcie produktu z panelu albo jego piktogram (zamiast emoji). */
@Composable
fun ProductPicture(product: Product, size: Dp, modifier: Modifier = Modifier, background: Boolean = true) {
    val p = K.p
    val fileFor = LocalProductImages.current
    val key = "${product.code}:${product.imageVersion}"
    val bitmap by produceState(initialValue = if (product.imageVersion > 0) PhotoCache.get(key) else null, key) {
        if (product.imageVersion > 0 && value == null) {
            value = withContext(Dispatchers.IO) {
                runCatching { fileFor(product.code)?.takeIf { it.exists() }?.let { BitmapFactory.decodeFile(it.path)?.asImageBitmap() } }.getOrNull()
            }?.also { PhotoCache.put(key, it) }
        }
    }
    val b = bitmap
    if (b != null) {
        Image(b, contentDescription = product.name, contentScale = ContentScale.Crop, modifier = modifier.size(size).clip(RoundedCornerShape(K.radiusSmall)))
    } else {
        val pic = remember(product.emoji, product.name, product.category) { Pictograms.keyFor(product.emoji, product.name, product.category) }
        Box(
            modifier.size(size).clip(RoundedCornerShape(K.radiusSmall)).then(if (background) Modifier.background(p.field) else Modifier),
            contentAlignment = Alignment.Center,
        ) {
            Icon(Pictograms.vector(pic), contentDescription = product.name, tint = if (p.highContrast) p.ink else p.brandDark, modifier = Modifier.size(size * 0.62f))
        }
    }
}

/** Piktogram po kluczu (np. „giftCard”). */
@Composable
fun Pictogram(key: String, size: Dp, tint: Color = K.p.brandDark, modifier: Modifier = Modifier) {
    Icon(Pictograms.vector(key), contentDescription = null, tint = tint, modifier = modifier.size(size))
}

/** Flaga języka (rysowana, bez emoji). */
@Composable
fun Flag(lang: Lang, modifier: Modifier = Modifier, width: Dp = 34.dp) {
    Canvas(modifier.size(width, width * 2 / 3).clip(RoundedCornerShape(2.dp)).border(1.dp, Color(0x33000000), RoundedCornerShape(2.dp))) {
        val w = size.width
        val h = size.height
        when (lang) {
            Lang.PL -> {
                drawRect(Color.White, size = Size(w, h / 2))
                drawRect(Color(0xFFDC143C), topLeft = Offset(0f, h / 2), size = Size(w, h / 2))
            }
            Lang.UK -> {
                drawRect(Color(0xFF0057B7), size = Size(w, h / 2))
                drawRect(Color(0xFFFFD700), topLeft = Offset(0f, h / 2), size = Size(w, h / 2))
            }
            Lang.EN -> {
                val blue = Color(0xFF012169)
                val red = Color(0xFFC8102E)
                drawRect(blue)
                clipRect {
                    drawLine(Color.White, Offset(0f, 0f), Offset(w, h), strokeWidth = h * 0.2f)
                    drawLine(Color.White, Offset(w, 0f), Offset(0f, h), strokeWidth = h * 0.2f)
                    drawLine(red, Offset(0f, 0f), Offset(w, h), strokeWidth = h * 0.07f)
                    drawLine(red, Offset(w, 0f), Offset(0f, h), strokeWidth = h * 0.07f)
                }
                drawRect(Color.White, topLeft = Offset(w / 2 - h * 0.17f, 0f), size = Size(h * 0.34f, h))
                drawRect(Color.White, topLeft = Offset(0f, h / 2 - h * 0.17f), size = Size(w, h * 0.34f))
                drawRect(red, topLeft = Offset(w / 2 - h * 0.1f, 0f), size = Size(h * 0.2f, h))
                drawRect(red, topLeft = Offset(0f, h / 2 - h * 0.1f), size = Size(w, h * 0.2f))
            }
        }
    }
}

/** Pasek postępu (np. budżet, pieczątki, kasa ekspresowa). */
@Composable
fun Bar(fraction: Float, modifier: Modifier = Modifier, color: Color = K.p.brand, height: Dp = 8.dp) {
    val p = K.p
    Box(modifier.fillMaxWidth().height(height).clip(RoundedCornerShape(height / 2)).background(p.field)) {
        Box(Modifier.fillMaxWidth(fraction.coerceIn(0f, 1f)).height(height).clip(RoundedCornerShape(height / 2)).background(color))
    }
}

/** Duża liczba z podpisem (podsumowania). */
@Composable
fun BigValue(label: String, value: String, modifier: Modifier = Modifier, color: Color = Color.Unspecified) {
    Column(modifier) {
        Text(label, color = K.p.ink2, fontSize = 15.sp)
        Text(value, fontSize = 30.sp, fontWeight = FontWeight.SemiBold, color = color, style = TextStyle(fontFeatureSettings = TABULAR))
    }
}

/** Kafel z ikoną i podpisem (np. menu kasjera, gry dla dzieci). */
@Composable
fun IconTile(icon: ImageVector, label: String, onClick: () -> Unit, modifier: Modifier = Modifier, subtitle: String? = null, enabled: Boolean = true) {
    val p = K.p
    Column(
        modifier.clip(RoundedCornerShape(K.radius)).background(p.panel).border(1.dp, p.line, RoundedCornerShape(K.radius))
            .clickable(enabled = enabled, onClick = onClick).padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        KIcon(icon, size = 28.dp, tint = if (enabled) (if (p.highContrast) p.brand else p.brandDark) else p.ink3)
        Text(label, fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = if (enabled) p.ink else p.ink3, maxLines = 2)
        if (subtitle != null) Text(subtitle, fontSize = 14.sp, color = p.ink2, maxLines = 2)
    }
}

/** Cena — w stylu „Dyskont” na żółtej etykiecie jak na półce. */
@Composable
fun PriceLabel(text: String, fontSize: androidx.compose.ui.unit.TextUnit, modifier: Modifier = Modifier, color: Color = K.p.ink) {
    val tag = K.p.priceTag
    Text(
        text, fontSize = fontSize, fontWeight = if (tag != null) FontWeight.Bold else FontWeight.SemiBold,
        color = if (tag != null) Color(0xFF151515) else color,
        style = TextStyle(fontFeatureSettings = TABULAR),
        modifier = if (tag != null) modifier.clip(RoundedCornerShape(4.dp)).background(tag).padding(horizontal = 6.dp, vertical = 1.dp) else modifier,
    )
}
