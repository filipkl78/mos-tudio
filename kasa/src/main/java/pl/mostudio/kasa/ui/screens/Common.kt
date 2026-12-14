package pl.mostudio.kasa.ui.screens

import android.graphics.BitmapFactory
import android.media.AudioManager
import android.media.ToneGenerator
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.FilterQuality
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.draw.clip
import androidx.compose.runtime.produceState
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.foundation.layout.size
import androidx.compose.ui.unit.TextUnit
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import pl.mostudio.kasa.data.Barcodes
import pl.mostudio.kasa.data.Coupon
import pl.mostudio.kasa.data.Line
import pl.mostudio.kasa.data.PaymentMethod
import pl.mostudio.kasa.data.Product
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.data.formatWeight
import pl.mostudio.kasa.ui.i18n.Lang
import pl.mostudio.kasa.ui.i18n.S

/** Klawiatura numeryczna jak na terminalu: 1–9, C, 0, ⌫. */
@Composable
fun NumericKeypad(
    onDigit: (Char) -> Unit,
    onBackspace: () -> Unit,
    onClear: () -> Unit,
    modifier: Modifier = Modifier,
    keyHeight: Dp = 64.dp,
) {
    val rows = listOf("123", "456", "789", "C0<")
    Column(modifier, verticalArrangement = Arrangement.spacedBy(8.dp)) {
        rows.forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                row.forEach { key ->
                    FilledTonalButton(
                        onClick = {
                            when (key) {
                                'C' -> onClear()
                                '<' -> onBackspace()
                                else -> onDigit(key)
                            }
                        },
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier
                            .weight(1f)
                            .height(keyHeight),
                    ) {
                        Text(if (key == '<') "⌫" else key.toString(), fontSize = 24.sp, fontWeight = FontWeight.Bold)
                    }
                }
            }
        }
    }
}

/** Wysokość klawisza dopasowana do miejsca na ekranie ([reserved] = reszta kolumny). */
fun keyHeightFor(available: Dp, reserved: Dp): Dp = ((available - reserved) / 4).coerceIn(40.dp, 64.dp)

/** Pole, w którym widać wpisywane cyfry. */
@Composable
fun CodeDisplay(
    text: String,
    placeholder: String,
    modifier: Modifier = Modifier,
    fontSize: Int = 30,
    height: Dp = 64.dp,
) {
    Surface(
        shape = RoundedCornerShape(14.dp),
        color = MaterialTheme.colorScheme.surface,
        border = BorderStroke(2.dp, MaterialTheme.colorScheme.primary),
        modifier = modifier
            .fillMaxWidth()
            .height(height),
    ) {
        Box(Modifier.padding(horizontal = 14.dp), contentAlignment = Alignment.Center) {
            if (text.isEmpty()) {
                Text(placeholder, color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 16.sp)
            } else {
                Text(text, fontFamily = FontFamily.Monospace, fontSize = fontSize.sp, fontWeight = FontWeight.Bold, maxLines = 1)
            }
        }
    }
}

/** Mała etykieta w nagłówku (licznik czasu, tryb demo, karta klienta). */
@Composable
fun Chip(text: String, color: Color = MaterialTheme.colorScheme.secondaryContainer, contentColor: Color = MaterialTheme.colorScheme.onSecondaryContainer) {
    Surface(shape = RoundedCornerShape(50), color = color, contentColor = contentColor) {
        Text(text, style = MaterialTheme.typography.titleMedium, maxLines = 1,
            modifier = Modifier.padding(horizontal = 14.dp, vertical = 8.dp))
    }
}

/** Kod kreskowy EAN narysowany dokładnie w rozdzielczości ekranu (ostre kreski — łatwo go sfotografować i zeskanować). */
@Composable
fun BarcodeImage(code: String, modifier: Modifier = Modifier) {
    BoxWithConstraints(modifier.background(Color.White), contentAlignment = Alignment.Center) {
        val w = if (constraints.hasBoundedWidth) constraints.maxWidth else 600
        val h = if (constraints.hasBoundedHeight) constraints.maxHeight else 200
        val bitmap = remember(code, w, h) { Barcodes.eanBitmap(code, w, h)?.asImageBitmap() }
        if (bitmap != null) {
            Image(bitmap, contentDescription = "Kod kreskowy $code", modifier = Modifier.fillMaxSize(), filterQuality = FilterQuality.None)
        } else {
            Text(code, fontFamily = FontFamily.Monospace, color = Color.Black)
        }
    }
}

@Composable
fun QrImage(text: String, modifier: Modifier = Modifier) {
    BoxWithConstraints(modifier.background(Color.White), contentAlignment = Alignment.Center) {
        val size = minOf(
            if (constraints.hasBoundedWidth) constraints.maxWidth else 400,
            if (constraints.hasBoundedHeight) constraints.maxHeight else 400,
        )
        val bitmap = remember(text, size) { Barcodes.qrBitmap(text, size)?.asImageBitmap() }
        if (bitmap != null) {
            Image(bitmap, contentDescription = "Kod QR", modifier = Modifier.fillMaxSize(), filterQuality = FilterQuality.None)
        }
    }
}

/** Czas od rozpoczęcia zakupów, odświeżany co pół sekundy. */
@Composable
fun rememberElapsedMs(startedAt: Long?): Long {
    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    LaunchedEffect(startedAt) {
        while (startedAt != null) {
            now = System.currentTimeMillis()
            delay(500)
        }
    }
    return if (startedAt == null) 0L else (now - startedAt).coerceAtLeast(0L)
}

/** Dźwięk „piknięcia” przy skanie. */
class Beeper(private val tone: ToneGenerator?) {
    fun ok() { tone?.startTone(ToneGenerator.TONE_PROP_BEEP, 120) }
    fun error() { tone?.startTone(ToneGenerator.TONE_PROP_NACK, 300) }
}

@Composable
fun rememberBeeper(): Beeper {
    val tone = remember { runCatching { ToneGenerator(AudioManager.STREAM_MUSIC, 90) }.getOrNull() }
    DisposableEffect(tone) { onDispose { tone?.release() } }
    return remember(tone) { Beeper(tone) }
}

fun Line.detail(): String =
    if (isWeighed) "${formatWeight(grams)} × ${formatPrice(product.price)}/kg"
    else "$quantity × ${formatPrice(product.price)}"

fun unitLabel(isKg: Boolean, lang: Lang = Lang.PL) = (if (isKg) S.PerKg else S.PerPiece).get(lang)

/** Warunki kuponu w języku klienta. */
fun couponConditions(c: Coupon, lang: Lang): String = buildList {
    if (c.minBasket > 0) add(S.CondFrom.get(lang, formatPrice(c.minBasket)))
    if (c.loyaltyOnly) add(S.CondCard.get(lang))
}.joinToString(", ").ifEmpty { S.CondNone.get(lang) }

fun PaymentMethod.label(lang: Lang): String = when (this) {
    PaymentMethod.Card -> S.MethodCard.get(lang)
    PaymentMethod.Blik -> S.MethodBlik.get(lang)
    PaymentMethod.Phone -> S.MethodPhone.get(lang)
    PaymentMethod.Cash -> S.MethodCash.get(lang)
    PaymentMethod.Wallet -> S.MethodWallet.get(lang)
    PaymentMethod.Demo -> S.MethodDemo.get(lang)
    PaymentMethod.VoucherOnly -> label
}

/** Gdzie leżą zdjęcia produktów (ustawiane w KasaApp). */
val LocalProductImages = staticCompositionLocalOf<(String) -> File?> { { null } }

/** Wywoływane przy każdym dotyku — licznik „Czy nadal tu jesteś?”. */
val LocalUserActivity = staticCompositionLocalOf<() -> Unit> { {} }

/** Zauważa każdy dotyk (bez przechwytywania go). */
fun Modifier.trackActivity(onActivity: () -> Unit): Modifier = pointerInput(Unit) {
    awaitPointerEventScope {
        while (true) {
            awaitPointerEvent(PointerEventPass.Initial)
            onActivity()
        }
    }
}

private object ImageCache {
    private val map = object : LinkedHashMap<String, ImageBitmap>(64, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, ImageBitmap>?) = size > 80
    }

    @Synchronized fun get(key: String): ImageBitmap? = map[key]
    @Synchronized fun put(key: String, value: ImageBitmap) { map[key] = value }
}

/** Zdjęcie produktu (jeśli dodano je w panelu) albo jego emoji. */
@Composable
fun ProductVisual(product: Product, size: Dp, emojiSize: TextUnit, modifier: Modifier = Modifier) {
    val fileFor = LocalProductImages.current
    val key = "${product.code}:${product.imageVersion}"
    val bitmap by produceState(initialValue = if (product.imageVersion > 0) ImageCache.get(key) else null, key) {
        if (product.imageVersion > 0 && value == null) {
            value = withContext(Dispatchers.IO) {
                runCatching {
                    fileFor(product.code)?.takeIf { it.exists() }?.let { BitmapFactory.decodeFile(it.path)?.asImageBitmap() }
                }.getOrNull()
            }?.also { ImageCache.put(key, it) }
        }
    }
    val b = bitmap
    if (b != null) {
        Image(b, contentDescription = product.name, contentScale = ContentScale.Crop,
            modifier = modifier.size(size).clip(RoundedCornerShape(12.dp)))
    } else {
        Box(modifier.size(size), contentAlignment = Alignment.Center) { Text(product.emoji, fontSize = emojiSize) }
    }
}
