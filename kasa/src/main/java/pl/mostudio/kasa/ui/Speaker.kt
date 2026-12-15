package pl.mostudio.kasa.ui

import android.content.Context
import android.speech.tts.TextToSpeech
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.platform.LocalContext
import pl.mostudio.kasa.ui.i18n.Lang
import java.util.Locale

/** Komunikaty głosowe po polsku, angielsku albo ukraińsku (syntezator mowy Androida). */
class Speaker(context: Context) : TextToSpeech.OnInitListener {
    private val tts = TextToSpeech(context.applicationContext, this)
    private var initialized = false
    private var currentLang: Lang? = null
    private var currentOk = false
    private var pending: Triple<String, Lang, Boolean>? = null

    override fun onInit(status: Int) {
        if (status != TextToSpeech.SUCCESS) return
        initialized = true
        pending?.let { (text, lang, slow) -> say(text, lang, slow) }
        pending = null
    }

    /** Mówi w języku klienta ([slow] — wolniej); jeśli tablet nie ma głosu w tym języku — milczy. */
    fun say(text: String, lang: Lang, slow: Boolean = false) {
        if (!initialized) {
            pending = Triple(text, lang, slow)
            return
        }
        runCatching { tts.setSpeechRate(if (slow) 0.75f else 1.0f) }
        if (currentLang != lang) {
            val result = runCatching { tts.setLanguage(Locale.forLanguageTag(lang.tag)) }.getOrDefault(TextToSpeech.LANG_NOT_SUPPORTED)
            currentOk = result != TextToSpeech.LANG_MISSING_DATA && result != TextToSpeech.LANG_NOT_SUPPORTED
            currentLang = lang
        }
        if (currentOk) tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, "kasa")
    }

    fun shutdown() {
        runCatching {
            tts.stop()
            tts.shutdown()
        }
    }
}

@Composable
fun rememberSpeaker(): Speaker {
    val context = LocalContext.current
    val speaker = remember { Speaker(context) }
    DisposableEffect(speaker) { onDispose { speaker.shutdown() } }
    return speaker
}
