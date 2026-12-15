package pl.mostudio.kasa

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Bitmap
import android.os.BatteryManager
import android.os.Bundle
import android.os.SystemClock
import android.view.KeyEvent
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.background
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Density
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.core.view.drawToBitmap
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import pl.mostudio.kasa.data.Opt
import pl.mostudio.kasa.data.on
import pl.mostudio.kasa.ui.KasaViewModel
import pl.mostudio.kasa.ui.Screen
import pl.mostudio.kasa.ui.ShopTab
import pl.mostudio.kasa.ui.i18n.LocalLang
import pl.mostudio.kasa.ui.rememberSpeaker
import pl.mostudio.kasa.ui.screens.AlbumDialog
import pl.mostudio.kasa.ui.screens.CalledTicketOverlay
import pl.mostudio.kasa.ui.screens.CashierApp
import pl.mostudio.kasa.ui.screens.ClosedScreen
import pl.mostudio.kasa.ui.screens.FinishedScreen
import pl.mostudio.kasa.ui.screens.InventoryScreen
import pl.mostudio.kasa.ui.screens.KasaDialogs
import pl.mostudio.kasa.ui.screens.LocalProductImages
import pl.mostudio.kasa.ui.screens.LocalUserActivity
import pl.mostudio.kasa.ui.screens.LockOverlay
import pl.mostudio.kasa.ui.screens.OutOfOrderScreen
import pl.mostudio.kasa.ui.screens.PanelMessageBanner
import pl.mostudio.kasa.ui.screens.PaymentScreen
import pl.mostudio.kasa.ui.screens.ScreensaverOverlay
import pl.mostudio.kasa.ui.screens.ShoppingScreen
import pl.mostudio.kasa.ui.screens.TeachScreen
import pl.mostudio.kasa.ui.screens.TicketDialog
import pl.mostudio.kasa.ui.screens.TutorialOverlay
import pl.mostudio.kasa.ui.screens.WelcomeScreen
import pl.mostudio.kasa.ui.screens.rememberBeeper
import pl.mostudio.kasa.ui.screens.trackActivity
import pl.mostudio.kasa.ui.theme.K
import pl.mostudio.kasa.ui.theme.KasaTheme
import java.io.ByteArrayOutputStream

class KasaActivity : ComponentActivity() {
    private val vm: KasaViewModel by viewModels()

    /** Znaki z czytnika kodów (pistoletu), który „pisze” kod jak klawiatura i kończy Enterem. */
    private val scanBuffer = StringBuilder()
    private var lastKeyTime = 0L

    /** Bateria tabletu — do diagnostyki w panelu i powiadomienia o słabej baterii. */
    private val batteryReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val level = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
            val scale = intent.getIntExtra(BatteryManager.EXTRA_SCALE, 100)
            val plugged = intent.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) != 0
            if (level >= 0 && scale > 0) vm.onBattery(level * 100 / scale, plugged)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Kiosk: ekran nie gaśnie, paski systemowe ukryte (wysuwają się gestem od krawędzi).
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        WindowInsetsControllerCompat(window, window.decorView).apply {
            hide(WindowInsetsCompat.Type.systemBars())
            systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        }
        runCatching { registerReceiver(batteryReceiver, IntentFilter(Intent.ACTION_BATTERY_CHANGED)) }
        setContent {
            KasaTheme(brand = vm.settings.storeColor, largeText = vm.largeText, highContrast = vm.highContrast) {
                Surface(Modifier.fillMaxSize()) {
                    KasaApp(vm)
                }
            }
            // Przygaszony ekran, gdy sklep zamknięty
            LaunchedEffect(vm.dimmed) {
                window.attributes = window.attributes.apply {
                    screenBrightness = if (vm.dimmed) 0.08f else WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
                }
            }
            // Przypięcie aplikacji (Android pyta raz o zgodę; obsługa odpina w panelu obsługi)
            val pinned = vm.settings.on(Opt.PinScreen)
            LaunchedEffect(pinned) { runCatching { if (pinned) startLockTask() else stopLockTask() } }
        }
        // Podgląd ekranu w panelu: zrzut co 2 s, tylko gdy ktoś go ogląda
        lifecycleScope.launch {
            while (true) {
                delay(2000)
                if (System.currentTimeMillis() - vm.previewWantedAt > 10_000 || !vm.settings.on(Opt.ScreenPreview)) continue
                val bitmap = runCatching { window.decorView.rootView.drawToBitmap(Bitmap.Config.RGB_565) }.getOrNull() ?: continue
                vm.screenJpeg = withContext(Dispatchers.Default) {
                    val scaled = Bitmap.createScaledBitmap(bitmap, bitmap.width / 2, bitmap.height / 2, true)
                    ByteArrayOutputStream().also { scaled.compress(Bitmap.CompressFormat.JPEG, 70, it) }.toByteArray()
                }
            }
        }
    }

    override fun onDestroy() {
        runCatching { unregisterReceiver(batteryReceiver) }
        super.onDestroy()
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val hardware = event.device?.isVirtual == false
        // Kasa pracownika: klawiatura komputerowa (cyfry, Enter, klawisze F) — czytnik kodów też „pisze” cyframi i Enterem
        if (hardware && vm.cashierMode && event.action == KeyEvent.ACTION_DOWN) {
            val ch = event.unicodeChar.takeIf { it != 0 }?.toChar()
            if (vm.cashierHardwareKey(event.keyCode, ch)) return true
        }
        // W wyszukiwarce klawiatura ma pisać w polu tekstowym.
        val typingInSearch = vm.screen == Screen.Shopping && vm.tab == ShopTab.Search
        if (hardware && !typingInSearch && !vm.cashierMode) {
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
    LaunchedEffect(vm.speech) { vm.speech?.let { speaker.say(it.text, it.lang, it.slow) } }

    // Przycisk „wstecz” nie zamyka kasy; z płatności wraca do skanowania.
    BackHandler(enabled = true) {
        if (vm.screen == Screen.Payment) vm.backToShopping()
    }

    CompositionLocalProvider(
        LocalLang provides vm.lang,
        LocalProductImages provides { code -> vm.shop.imageFile(code) },
        LocalUserActivity provides vm::activity,
    ) {
        Box(Modifier.fillMaxSize().trackActivity(vm::activity)) {
            LowModeFrame(vm.lowMode) {
                Box(Modifier.fillMaxSize()) {
                    when {
                        vm.settings.outOfOrder -> OutOfOrderScreen(vm)
                        vm.cashierMode && vm.screen != Screen.Inventory && vm.screen != Screen.Teach -> {
                            // Kasa pracownika (z kasjerem)
                            CashierApp(vm)
                            if (vm.locked) LockOverlay(vm)
                        }
                        vm.closedNow && vm.screen == Screen.Welcome -> ClosedScreen(vm)
                        else -> {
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
                    }
                    PanelMessageBanner(vm)
                    TutorialOverlay(vm)
                    CalledTicketOverlay(vm)
                }
            }
            if (vm.screensaver && vm.screen == Screen.Welcome && !vm.cashierMode) ScreensaverOverlay(vm)
            if (vm.cleaningUntil > 0) pl.mostudio.kasa.ui.screens.CleaningOverlay(vm)
        }
        KasaDialogs(vm)
        TicketDialog(vm)
        if (vm.showAlbum) AlbumDialog(vm)
    }
}

/**
 * Tryb „ekran niżej” (dostępność): cały interfejs mieści się w dolnych 70% ekranu, żeby osoba na wózku
 * albo dziecko sięgnęło do każdego przycisku.
 */
@Composable
private fun LowModeFrame(low: Boolean, content: @Composable () -> Unit) {
    if (!low) return content()
    BoxWithConstraints(Modifier.fillMaxSize().background(K.p.bg), contentAlignment = Alignment.BottomCenter) {
        // Ten sam układ ekranu, tylko zmniejszony do 72% i przy dolnej krawędzi
        val w = maxWidth * 0.72f
        val h = maxHeight * 0.72f
        val density = LocalDensity.current
        Box(Modifier.size(w, h)) {
            CompositionLocalProvider(LocalDensity provides Density(density.density * 0.72f, density.fontScale)) { content() }
        }
    }
}
