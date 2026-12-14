package pl.mostudio.kasa

import android.os.Bundle
import android.os.SystemClock
import android.view.KeyEvent
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Modifier
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.Screen
import pl.mostudio.kasa.ui.ShopTab
import pl.mostudio.kasa.ui.i18n.LocalLang
import pl.mostudio.kasa.ui.rememberSpeaker
import pl.mostudio.kasa.ui.screens.FinishedScreen
import pl.mostudio.kasa.ui.screens.AlbumDialog
import pl.mostudio.kasa.ui.screens.CalledTicketOverlay
import pl.mostudio.kasa.ui.screens.CashierApp
import pl.mostudio.kasa.ui.screens.InventoryScreen
import pl.mostudio.kasa.ui.screens.TeachScreen
import pl.mostudio.kasa.ui.screens.TicketDialog
import pl.mostudio.kasa.ui.screens.TutorialOverlay
import pl.mostudio.kasa.ui.screens.KasaDialogs
import pl.mostudio.kasa.ui.screens.LocalProductImages
import pl.mostudio.kasa.ui.screens.LocalUserActivity
import pl.mostudio.kasa.ui.screens.LockOverlay
import pl.mostudio.kasa.ui.screens.OutOfOrderScreen
import pl.mostudio.kasa.ui.screens.PaymentScreen
import pl.mostudio.kasa.ui.screens.ShoppingScreen
import pl.mostudio.kasa.ui.screens.WelcomeScreen
import pl.mostudio.kasa.ui.screens.rememberBeeper
import pl.mostudio.kasa.ui.screens.trackActivity
import pl.mostudio.kasa.ui.theme.KasaTheme

class KasaActivity : ComponentActivity() {
    private val vm: KasaViewModel by viewModels()

    /** Znaki z czytnika kodów (pistoletu), który „pisze” kod jak klawiatura i kończy Enterem. */
    private val scanBuffer = StringBuilder()
    private var lastKeyTime = 0L

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Kiosk: ekran nie gaśnie, paski systemowe ukryte (wysuwają się gestem od krawędzi).
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        WindowInsetsControllerCompat(window, window.decorView).apply {
            hide(WindowInsetsCompat.Type.systemBars())
            systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        }
        setContent {
            KasaTheme(brand = vm.settings.storeColor) {
                Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
                    KasaApp(vm)
                }
            }
        }
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val hardware = event.device?.isVirtual == false
        // W wyszukiwarce klawiatura ma pisać w polu tekstowym.
        val typingInSearch = vm.screen == Screen.Shopping && vm.tab == ShopTab.Search
        if (hardware && !typingInSearch) {
            val enter = event.keyCode == KeyEvent.KEYCODE_ENTER || event.keyCode == KeyEvent.KEYCODE_NUMPAD_ENTER
            val char = event.unicodeChar
            val codeChar = char != 0 && Character.isLetterOrDigit(char)
            if (enter || codeChar) {
                if (event.action == KeyEvent.ACTION_DOWN) {
                    val now = SystemClock.uptimeMillis()
                    if (now - lastKeyTime > 300) scanBuffer.clear()
                    lastKeyTime = now
                    if (enter) {
                        val code = scanBuffer.toString()
                        scanBuffer.clear()
                        if (code.length >= 4) vm.onHardwareScan(code)
                    } else {
                        scanBuffer.append(char.toChar())
                    }
                }
                return true
            }
        }
        return super.dispatchKeyEvent(event)
    }
}

@Composable
fun KasaApp(vm: KasaViewModel) {
    val beeper = rememberBeeper()
    val speaker = rememberSpeaker()
    LaunchedEffect(vm.scanBeep) { if (vm.scanBeep > 0) beeper.ok() }
    LaunchedEffect(vm.errorBeep) { if (vm.errorBeep > 0) beeper.error() }
    LaunchedEffect(vm.speech) { vm.speech?.let { speaker.say(it.text, it.lang) } }

    // Przycisk „wstecz” nie zamyka kasy; z płatności wraca do skanowania.
    BackHandler(enabled = true) {
        if (vm.screen == Screen.Payment) vm.backToShopping()
    }

    CompositionLocalProvider(
        LocalLang provides vm.lang,
        LocalProductImages provides { code -> vm.shop.imageFile(code) },
        LocalUserActivity provides vm::activity,
    ) {
        Box(
            Modifier
                .fillMaxSize()
                .trackActivity(vm::activity)
        ) {
            if (vm.settings.outOfOrder) {
                OutOfOrderScreen(vm)
            } else if (vm.cashierMode && vm.screen != Screen.Inventory && vm.screen != Screen.Teach) {
                // Kasa pracownika (z kasjerem)
                CashierApp(vm)
                if (vm.locked) LockOverlay(vm)
            } else {
                when (vm.screen) {
                    Screen.Welcome -> WelcomeScreen(vm)
                    Screen.Shopping -> ShoppingScreen(vm)
                    Screen.Payment -> PaymentScreen(vm)
                    Screen.Finished -> FinishedScreen(vm)
                    Screen.Inventory -> InventoryScreen(vm)
                    Screen.Teach -> TeachScreen(vm)
                }
                if (vm.locked) LockOverlay(vm)
            }
            TutorialOverlay(vm)
            CalledTicketOverlay(vm)
        }
        KasaDialogs(vm)
        TicketDialog(vm)
        if (vm.showAlbum) AlbumDialog(vm)
    }
}
