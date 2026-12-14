package pl.mostudio.kasa.server

import com.google.zxing.BarcodeFormat
import com.google.zxing.BinaryBitmap
import com.google.zxing.DecodeHintType
import com.google.zxing.MultiFormatReader
import com.google.zxing.RGBLuminanceSource
import com.google.zxing.common.GlobalHistogramBinarizer
import com.google.zxing.common.HybridBinarizer

/**
 * Odczyt kodu kreskowego ze zdjęcia zrobionego telefonem klienta („Skanuj i kupuj”).
 * Telefon w sieci Wi-Fi sklepu nie ma dostępu do kamery na żywo (strona nie jest HTTPS), więc klient robi zdjęcie kodu,
 * a kasa je odczytuje.
 */
object PhotoCodes {
    private val hints = mapOf(
        DecodeHintType.TRY_HARDER to true,
        DecodeHintType.POSSIBLE_FORMATS to listOf(
            BarcodeFormat.EAN_13, BarcodeFormat.EAN_8, BarcodeFormat.UPC_A, BarcodeFormat.UPC_E, BarcodeFormat.CODE_128,
        ),
    )

    /** Piksele ARGB obrazu. Zwraca odczytany kod albo null. Próbuje też obrotu o 90° (zdjęcie pionowe). */
    fun decode(width: Int, height: Int, argb: IntArray): String? {
        var w = width
        var h = height
        var px = argb
        repeat(2) { turn ->
            if (turn == 1) {
                val rotated = IntArray(px.size)
                for (y in 0 until h) for (x in 0 until w) rotated[x * h + (h - 1 - y)] = px[y * w + x]
                px = rotated
                w = h.also { h = w }
            }
            val source = RGBLuminanceSource(w, h, px)
            for (binarizer in listOf(HybridBinarizer(source), GlobalHistogramBinarizer(source))) {
                val result = runCatching { MultiFormatReader().decode(BinaryBitmap(binarizer), hints) }.getOrNull()
                if (result != null) return result.text
            }
        }
        return null
    }
}
