package pl.mostudio.kasa

import android.os.Looper
import androidx.compose.runtime.snapshots.Snapshot
import org.robolectric.Shadows.shadowOf
import java.time.Duration

/** Przepuszcza zadania głównego wątku i powiadomienia o zmianach stanu (jak w działającej aplikacji). */
fun pump(ms: Long = 50) {
    Snapshot.sendApplyNotifications()
    shadowOf(Looper.getMainLooper()).idleFor(Duration.ofMillis(ms))
}

/** Przewija symulowany czas (np. opóźnienia terminala płatniczego) bez czekania naprawdę. */
fun advance(ms: Long) {
    var left = ms
    while (left > 0) {
        pump(100)
        left -= 100
    }
}
