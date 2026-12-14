package pl.mostudio.kasa.server

import com.google.zxing.BarcodeFormat
import com.google.zxing.oned.EAN13Writer
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import kotlin.random.Random

/**
 * Kod kreskowy ze „zdjęcia” z telefonu: lekko rozmyty, nierówno oświetlony, z szumem matrycy, niewyśrodkowany,
 * czasem obrócony (telefon trzymany pionowo). Na tablecie najpierw czyta go ML Kit, a ZXing jest zapasem.
 */
class PhotoCodesTest {
    private fun photo(code: String, width: Int, height: Int, rotate: Boolean, seed: Int): Triple<Int, Int, IntArray> {
        val m = EAN13Writer().encode(code, BarcodeFormat.EAN_13, 420, 160)
        val rnd = Random(seed)
        val gray = IntArray(width * height) { 138 }
        for (y in 0 until m.height) for (x in 0 until m.width) gray[(height / 3 + y) * width + width / 5 + x] = if (m.get(x, y)) 30 else 235
        val px = IntArray(width * height)
        for (y in 0 until height) for (x in 0 until width) {
            val l = gray[y * width + maxOf(0, x - 1)]
            val c = gray[y * width + x]
            val r = gray[y * width + minOf(width - 1, x + 1)]
            val light = 0.7 + 0.3 * x / width
            val n = ((l + 2 * c + r) / 4.0 * light + rnd.nextInt(-8, 9)).toInt().coerceIn(0, 255)
            px[y * width + x] = 0xFF000000.toInt() or (n shl 16) or (n shl 8) or n
        }
        if (!rotate) return Triple(width, height, px)
        val rot = IntArray(px.size)
        for (y in 0 until height) for (x in 0 until width) rot[x * height + (height - 1 - y)] = px[y * width + x]
        return Triple(height, width, rot)
    }

    @Test
    fun readsPhotos() {
        (1..5).forEach { seed ->
            val (w, h, px) = photo("5901234123457", 800, 600, rotate = false, seed = seed)
            assertEquals("zdjęcie $seed", "5901234123457", PhotoCodes.decode(w, h, px))
        }
    }

    @Test
    fun readsPhotosTakenSideways() {
        (1..5).forEach { seed ->
            val (w, h, px) = photo("2000000000015", 800, 600, rotate = true, seed = seed)
            assertEquals("zdjęcie $seed", "2000000000015", PhotoCodes.decode(w, h, px))
        }
    }

    @Test
    fun noCodeOnPhoto() {
        val rnd = Random(3)
        val px = IntArray(640 * 480) { val n = rnd.nextInt(256); 0xFF000000.toInt() or (n shl 16) or (n shl 8) or n }
        assertNull(PhotoCodes.decode(640, 480, px))
    }
}
