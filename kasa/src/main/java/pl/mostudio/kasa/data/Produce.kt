package pl.mostudio.kasa.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import kotlin.math.sqrt

/**
 * Rozpoznawanie owoców, warzyw i pieczywa kamerą, w całości na tablecie.
 * Model EfficientNet-Lite0 (ImageNet, 1000 klas) daje wynik dla każdej klasy. Część produktów kasa zna od razu
 * (banany, jabłka, cytryny, ogórki, chleb), a każdy inny produkt obsługa może „pokazać” kasie — wtedy kasa
 * porównuje obraz z zapamiętanymi wzorcami.
 */
object ProduceModel {
    const val ASSET = "produce/efficientnet_lite0_int8.tflite"
    const val CLASSES = 1000

    /** Podpowiedzi bez uczenia: kod produktu z katalogu -> numery klas ImageNet w modelu. */
    val HINTS: Map<String, List<Int>> = mapOf(
        "4011" to listOf(954),            // banana
        "4131" to listOf(948, 957, 952),  // Granny Smith, pomegranate, fig
        "4053" to listOf(951, 950),       // lemon, orange
        "4062" to listOf(943, 939),       // cucumber, zucchini
        "1002" to listOf(930, 962, 931),  // French loaf, meat loaf, bagel
        "1004" to listOf(930),            // French loaf
    )

    /** Wzorzec ma tyle największych wyników (reszta to szum). */
    const val SIGNATURE_SIZE = 40

    /** Ile wzorców pamiętamy na produkt (najnowsze). */
    const val MAX_EXAMPLES = 16

    /** Pierwiastki z prawdopodobieństw, długość 1 — do porównań kosinusowych. */
    fun normalized(scores: FloatArray): FloatArray {
        val v = FloatArray(scores.size) { sqrt(scores[it].coerceAtLeast(0f)) }
        val n = sqrt(v.sumOf { (it * it).toDouble() }).toFloat()
        if (n > 0f) for (i in v.indices) v[i] /= n
        return v
    }
}

/** Zapamiętany wygląd produktu: kilkadziesiąt najważniejszych klas i ich wagi (długość 1). */
class ProduceSignature(val index: IntArray, val value: FloatArray) {
    /** Podobieństwo do obrazu z kamery (po [ProduceModel.normalized]): 0–1. */
    fun similarity(normalizedFrame: FloatArray): Float {
        var s = 0f
        for (i in index.indices) s += value[i] * normalizedFrame.getOrElse(index[i]) { 0f }
        return s
    }

    companion object {
        fun of(scores: FloatArray, size: Int = ProduceModel.SIGNATURE_SIZE): ProduceSignature {
            val v = ProduceModel.normalized(scores)
            val top = v.indices.sortedByDescending { v[it] }.take(size).filter { v[it] > 0f }
            val n = sqrt(top.sumOf { (v[it] * v[it]).toDouble() }).toFloat().takeIf { it > 0f } ?: 1f
            return ProduceSignature(top.toIntArray(), FloatArray(top.size) { v[top[it]] / n })
        }
    }
}

/** Wzorce produktów pokazanych kasie przez obsługę. */
class ProduceStore(private val file: File) {
    private val examples = HashMap<String, MutableList<ProduceSignature>>()
    var version by mutableIntStateOf(0)
        private set

    init { load() }

    fun load() {
        examples.clear()
        runCatching {
            val o = JSONObject(file.readText())
            o.keys().forEach { code ->
                val list = o.getJSONArray(code).objects().map { e ->
                    val idx = e.getJSONArray("i")
                    val v = e.getJSONArray("v")
                    ProduceSignature(IntArray(idx.length()) { idx.getInt(it) }, FloatArray(v.length()) { v.getDouble(it).toFloat() })
                }
                if (list.isNotEmpty()) examples[code] = list.toMutableList()
            }
        }
        version++
    }

    private fun save() {
        file.writeAtomically(JSONObject().apply {
            examples.forEach { (code, list) ->
                put(code, JSONArray().apply {
                    list.forEach { s ->
                        put(JSONObject().put("i", JSONArray(s.index.toList()))
                            .put("v", JSONArray(s.value.map { Math.round(it * 10000) / 10000.0 })))
                    }
                })
            }
        }.toString())
        version++
    }

    fun count(code: String): Int = examples[code]?.size ?: 0

    val taughtCodes: Set<String> get() = examples.keys

    /** Dopisuje wzorce z kilku klatek (najnowsze zostają, gdy jest ich za dużo). */
    fun teach(code: String, frames: List<FloatArray>) {
        if (frames.isEmpty()) return
        val list = examples.getOrPut(code) { mutableListOf() }
        frames.forEach { list += ProduceSignature.of(it) }
        while (list.size > ProduceModel.MAX_EXAMPLES) list.removeAt(0)
        save()
    }

    fun forget(code: String) {
        if (examples.remove(code) != null) save()
    }

    /**
     * Ocena 0–1 dla każdego z [candidates]: większa z podpowiedzi ImageNet i podobieństwa do pokazanych wzorców.
     * Zwraca tylko produkty z oceną > 0.
     */
    fun score(scores: FloatArray, candidates: Collection<String>): Map<String, Float> {
        val frame = ProduceModel.normalized(scores)
        val out = HashMap<String, Float>()
        for (code in candidates) {
            val hint = ProduceModel.HINTS[code]?.sumOf { scores.getOrElse(it) { 0f }.toDouble() }?.toFloat() ?: 0f
            val best = examples[code]?.maxOfOrNull { it.similarity(frame) } ?: 0f
            val taught = ((best - TAUGHT_FLOOR) / (1f - TAUGHT_FLOOR - 0.1f)).coerceIn(0f, 1f)
            val s = maxOf(hint.coerceIn(0f, 1f), taught)
            if (s > 0f) out[code] = s
        }
        return out
    }

    companion object {
        /** Podobieństwo, poniżej którego wzorzec nic nie znaczy (różne produkty też bywają trochę podobne). */
        const val TAUGHT_FLOOR = 0.45f
    }
}

/** Wygładzanie ocen z kolejnych klatek, żeby podpowiedzi nie skakały. */
class ProduceTracker(private val keep: Float = 0.6f, private val threshold: Float = 0.22f) {
    private val ema = HashMap<String, Float>()

    fun reset() = ema.clear()

    /** Dodaje oceny z nowej klatki i zwraca do 3 najlepszych produktów (od najpewniejszego). */
    fun update(frame: Map<String, Float>): List<String> {
        (ema.keys + frame.keys).forEach { k -> ema[k] = keep * (ema[k] ?: 0f) + (1 - keep) * (frame[k] ?: 0f) }
        ema.entries.removeAll { it.value < 0.01f }
        return ema.entries.filter { it.value >= threshold }.sortedByDescending { it.value }.take(3).map { it.key }
    }
}
