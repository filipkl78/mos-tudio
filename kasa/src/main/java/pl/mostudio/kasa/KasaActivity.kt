package pl.mostudio.kasa

import android.os.Bundle
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Modifier
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.lifecycle.viewmodel.compose.viewModel
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.Screen
import pl.mostudio.kasa.ui.screens.FinishedScreen
import pl.mostudio.kasa.ui.rememberSpeaker
import pl.mostudio.kasa.ui.screens.KasaDialogs
import pl.mostudio.kasa.ui.screens.LockOverlay
import pl.mostudio.kasa.ui.screens.OutOfOrderScreen
import pl.mostudio.kasa.ui.screens.PaymentScreen
import pl.mostudio.kasa.ui.screens.ShoppingScreen
import pl.mostudio.kasa.ui.screens.WelcomeScreen
import pl.mostudio.kasa.ui.screens.rememberBeeper
import pl.mostudio.kasa.ui.theme.KasaTheme

class KasaActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Kiosk: ekran nie gaśnie, paski systemowe ukryte (wysuwają się gestem od krawędzi).
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        WindowInsetsControllerCompat(window, window.decorView).apply {
            hide(WindowInsetsCompat.Type.systemBars())
            systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        }
        setContent {
            KasaTheme {
                Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
                    KasaApp()
                }
            }
        }
    }
}

@Composable
fun KasaApp(vm: KasaViewModel = viewModel()) {
    val beeper = rememberBeeper()
    val speaker = rememberSpeaker()
    LaunchedEffect(vm.scanBeep) { if (vm.scanBeep > 0) beeper.ok() }
    LaunchedEffect(vm.errorBeep) { if (vm.errorBeep > 0) beeper.error() }
    LaunchedEffect(vm.speech) { vm.speech?.let { speaker.say(it.text) } }

    // Przycisk „wstecz” nie zamyka kasy; z płatności wraca do skanowania.
    BackHandler(enabled = true) {
        if (vm.screen == Screen.Payment) vm.backToShopping()
    }

    if (vm.settings.outOfOrder) {
        OutOfOrderScreen(vm)
    } else {
        when (vm.screen) {
            Screen.Welcome -> WelcomeScreen(vm)
            Screen.Shopping -> ShoppingScreen(vm)
            Screen.Payment -> PaymentScreen(vm)
            Screen.Finished -> FinishedScreen(vm)
        }
        if (vm.locked) LockOverlay(vm)
    }
    KasaDialogs(vm)
}
