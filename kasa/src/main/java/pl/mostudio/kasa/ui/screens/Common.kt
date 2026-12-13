package pl.mostudio.kasa.ui.screens

import android.media.AudioManager
import android.media.ToneGenerator
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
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
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import pl.mostudio.kasa.data.Line
import pl.mostudio.kasa.data.formatPrice
import pl.mostudio.kasa.data.formatWeight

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
                        Text(
                            when (key) { '<' -> "⌫"; else -> key.toString() },
                            fontSize = 26.sp,
                            fontWeight = FontWeight.Bold,
                        )
                    }
                }
            }
        }
    }
}

/** Pole, w którym widać wpisywane cyfry. */
@Composable
fun CodeDisplay(text: String, placeholder: String, modifier: Modifier = Modifier, fontSize: Int = 30) {
    Surface(
        shape = RoundedCornerShape(14.dp),
        color = MaterialTheme.colorScheme.surface,
        border = androidx.compose.foundation.BorderStroke(2.dp, MaterialTheme.colorScheme.primary),
        modifier = modifier
            .fillMaxWidth()
            .height(72.dp),
    ) {
        Box(Modifier.padding(horizontal = 16.dp), contentAlignment = Alignment.Center) {
            if (text.isEmpty()) {
                Text(placeholder, color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 18.sp)
            } else {
                Text(text, fontFamily = FontFamily.Monospace, fontSize = fontSize.sp, fontWeight = FontWeight.Bold,
                    maxLines = 1)
            }
        }
    }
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

fun unitLabel(isKg: Boolean) = if (isKg) "/kg" else "/szt."
