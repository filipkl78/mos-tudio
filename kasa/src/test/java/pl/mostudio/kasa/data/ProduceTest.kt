package pl.mostudio.kasa.data

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File
import java.util.zip.ZipFile

/**
 * Rozpoznawanie owoców i warzyw na prawdziwych wynikach modelu: wycinki zdjęć z Open Images
 * (8 na produkt), przepuszczone przez ten sam model EfficientNet-Lite0, który jest w aplikacji.
 */
class ProduceTest {
    @get:Rule val tmp = TemporaryFolder()

    private val noCode = listOf("4011", "4131", "4087", "4072", "4562", "4663", "4062", "4053", "1001", "1002", "1003", "1004")

    private val real: Map<String, List<FloatArray>> by lazy {
        val o = JSONObject(javaClass.classLoader!!.getResource("produce_scores.json")!!.readText())
        o.keys().asSequence().associateWith { k ->
            o.getJSONArray(k).objects().map { e ->
                FloatArray(ProduceModel.CLASSES).also { v ->
                    val idx = e.getJSONArray("i")
                    val value = e.getJSONArray("v")
                    for (n in 0 until idx.length()) v[idx.getInt(n)] = value.getDouble(n).toFloat()
                }
            }
        }
    }

    private fun store() = ProduceStore(File(tmp.root, "produce.json"))

    private fun best(store: ProduceStore, frame: FloatArray): String? =
        store.score(frame, noCode).filterValues { it >= 0.22f }.maxByOrNull { it.value }?.key

    @Test
    fun hintsPointAtTheRightModelClasses() {
        val labels = ZipFile(File("src/main/assets/${ProduceModel.ASSET}")).use { z ->
            z.getInputStream(z.entries().nextElement()).bufferedReader().readLines()
        }
        assertEquals(ProduceModel.CLASSES, labels.size)
        val names = ProduceModel.HINTS.mapValues { (_, idx) -> idx.map { labels[it] } }
        assertEquals(listOf("banana"), names["4011"])
        assertEquals(listOf("Granny Smith", "pomegranate", "fig"), names["4131"])
        assertEquals(listOf("lemon", "orange"), names["4053"])
        assertEquals(listOf("cucumber", "zucchini"), names["4062"])
        assertEquals(listOf("French loaf", "meat loaf", "bagel"), names["1002"])
    }

    @Test
    fun knownProduceWithoutTeaching() {
        val s = store()
        // Liczby zgodne z pomiarem tego samego modelu w Pythonie (próg podpowiedzi 0,22).
        val expected = mapOf("Banana" to ("4011" to 7), "Lemon" to ("4053" to 8), "Apple" to ("4131" to 5),
            "Cucumber" to ("4062" to 5), "Bread" to ("1002" to 7))
        expected.forEach { (cls, want) ->
            val answers = real[cls]!!.map { best(s, it) }
            assertEquals(cls, want.second, answers.count { it == want.first })
            // Gdy kasa nie jest pewna, nic nie podpowiada — ale nie podpowiada złego produktu
            assertTrue(cls + ": " + answers, answers.all { it == null || it == want.first })
        }
        // Pomidorów model sam nie zna — bez nauki kasa ich nie podpowie jako pomidorów
        assertTrue(real["Tomato"]!!.none { best(s, it) == "4087" })
    }

    @Test
    fun teachingAddsProductsTheModelDoesNotKnow() {
        val s = store()
        s.teach("4087", real["Tomato"]!!.take(4))
        s.teach("4072", real["Potato"]!!.take(4))
        s.teach("4562", real["Carrot"]!!.take(4))
        assertEquals(4, s.count("4087"))
        // Ta sama klatka co pokazana: pełna pewność
        assertEquals(1f, s.score(real["Tomato"]!![0], noCode)["4087"]!!, 0.001f)
        // Inne zdjęcia pomidorów: pomidory w trzech podpowiedziach
        val tomatoHits = real["Tomato"]!!.drop(4).count { frame ->
            s.score(frame, noCode).entries.sortedByDescending { it.value }.take(3).any { it.key == "4087" }
        }
        assertEquals(4, tomatoHits)
        // Zapisane w pliku i do usunięcia
        val again = ProduceStore(File(tmp.root, "produce.json"))
        assertEquals(4, again.count("4072"))
        assertEquals(setOf("4087", "4072", "4562"), again.taughtCodes)
        again.forget("4072")
        assertEquals(0, ProduceStore(File(tmp.root, "produce.json")).count("4072"))
    }

    @Test
    fun teachingKeepsOnlyTheNewestExamples() {
        val s = store()
        repeat(3) { s.teach("4087", real["Tomato"]!!) }
        assertEquals(ProduceModel.MAX_EXAMPLES, s.count("4087"))
    }

    @Test
    fun trackerIgnoresASingleOddFrame() {
        val t = ProduceTracker()
        assertEquals(listOf("4011"), t.update(mapOf("4011" to 0.9f)))
        repeat(2) { t.update(mapOf("4011" to 0.9f)) }
        // Jedna klatka z cytryną: banan zostaje pierwszą podpowiedzią
        assertEquals("4011", t.update(mapOf("4053" to 0.9f)).first())
        // Kilka klatek z cytryną: cytryna wychodzi na prowadzenie
        repeat(2) { t.update(mapOf("4053" to 0.9f)) }
        assertEquals("4053", t.update(mapOf("4053" to 0.9f)).first())
        // Kamera nic nie widzi: podpowiedzi znikają
        repeat(6) { t.update(emptyMap()) }
        assertEquals(emptyList<String>(), t.update(emptyMap()))
    }

    @Test
    fun signatureOfEmptyFrame() {
        val sig = ProduceSignature.of(FloatArray(ProduceModel.CLASSES))
        assertEquals(0, sig.index.size)
        assertEquals(0f, sig.similarity(FloatArray(ProduceModel.CLASSES)), 0f)
        assertNull(best(store(), FloatArray(ProduceModel.CLASSES)))
    }
}
