package pl.mostudio.kasa.data

import android.graphics.Bitmap
import android.graphics.Color
import com.google.zxing.BarcodeFormat
import com.google.zxing.EncodeHintType
import com.google.zxing.MultiFormatWriter
import com.google.zxing.common.BitMatrix

object Barcodes {

    /** Cyfra kontrolna EAN-8 / EAN-13 (wagi 3 i 1 liczone od prawej). */
    fun checkDigit(base: String): Int {
        var sum = 0
        base.reversed().forEachIndexed { i, c -> sum += (c - '0') * if (i % 2 == 0) 3 else 1 }
        return (10 - sum % 10) % 10
    }

    fun ean13(base12: String): String = base12 + checkDigit(base12)

    /** Kod kreskowy EAN-13 / EAN-8 / UPC-A jako obrazek. */
    fun eanBitmap(code: String, width: Int, height: Int): Bitmap? = runCatching {
        val format = when (code.length) {
            8 -> BarcodeFormat.EAN_8
            12 -> BarcodeFormat.UPC_A
            else -> BarcodeFormat.EAN_13
        }
        MultiFormatWriter().encode(code, format, width, height, mapOf(EncodeHintType.MARGIN to 10)).toBitmap()
    }.getOrNull()

    fun code128Bitmap(text: String, width: Int, height: Int): Bitmap? = runCatching {
        MultiFormatWriter().encode(text, BarcodeFormat.CODE_128, width, height, mapOf(EncodeHintType.MARGIN to 10)).toBitmap()
    }.getOrNull()

    fun qrBitmap(text: String, size: Int): Bitmap? = runCatching {
        MultiFormatWriter().encode(text, BarcodeFormat.QR_CODE, size, size, mapOf(EncodeHintType.MARGIN to 1)).toBitmap()
    }.getOrNull()

    private fun BitMatrix.toBitmap(): Bitmap {
        val w = width
        val h = height
        val pixels = IntArray(w * h)
        for (y in 0 until h) {
            val offset = y * w
            for (x in 0 until w) pixels[offset + x] = if (get(x, y)) Color.BLACK else Color.WHITE
        }
        return Bitmap.createBitmap(pixels, w, h, Bitmap.Config.ARGB_8888)
    }
}
