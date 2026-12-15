package pl.mostudio.kasa.ui.screens

import pl.mostudio.kasa.ui.theme.K
import pl.mostudio.kasa.ui.icons.Ic
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.animation.core.tween
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.RepeatMode
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.geometry.Offset
import androidx.compose.foundation.Canvas
import androidx.compose.ui.platform.LocalInspectionMode
import android.os.SystemClock
import com.google.mlkit.common.model.LocalModel
import com.google.mlkit.vision.label.ImageLabeling
import com.google.mlkit.vision.label.custom.CustomImageLabelerOptions
import pl.mostudio.kasa.data.ProduceModel
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import android.Manifest
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.annotation.OptIn
import androidx.camera.core.CameraSelector
import androidx.camera.core.ExperimentalGetImage
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.FilledTonalIconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.LocalLifecycleOwner
import pl.mostudio.kasa.ui.i18n.S
import pl.mostudio.kasa.ui.i18n.t
import com.google.mlkit.vision.barcode.BarcodeScannerOptions
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.common.InputImage
import java.util.concurrent.Executors

/**
 * Podgląd z kamery z rozpoznawaniem kodów kreskowych (EAN-13, EAN-8, UPC, Code 128).
 * Działa na urządzeniu, bez internetu.
 */
@OptIn(ExperimentalGetImage::class)
@Composable
fun CameraScanner(
    useFrontCamera: Boolean,
    onCode: (String) -> Unit,
    onNoCamera: () -> Unit,
    modifier: Modifier = Modifier,
    onScores: ((FloatArray) -> Unit)? = null,
) {
    val context = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current
    val currentOnCode by rememberUpdatedState(onCode)
    val currentOnNoCamera by rememberUpdatedState(onNoCamera)
    val currentOnScores by rememberUpdatedState(onScores)
    val produceMode = onScores != null
    val previewView = remember {
        PreviewView(context).apply { scaleType = PreviewView.ScaleType.FILL_CENTER }
    }

    DisposableEffect(useFrontCamera, lifecycleOwner, produceMode) {
        var disposed = false
        var lastLabel = 0L
        // Rozpoznawanie owoców i warzyw: model z assets, wszystkie 1000 wyników naraz (porównujemy je sami)
        val labeler = if (!produceMode) null else runCatching {
            ImageLabeling.getClient(
                CustomImageLabelerOptions.Builder(LocalModel.Builder().setAssetFilePath(ProduceModel.ASSET).build())
                    .setConfidenceThreshold(0f)
                    .setMaxResultCount(ProduceModel.CLASSES)
                    .build()
            )
        }.getOrNull()
        val mainHandler = Handler(Looper.getMainLooper())
        val executor = Executors.newSingleThreadExecutor()
        val scanner = BarcodeScanning.getClient(
            BarcodeScannerOptions.Builder()
                .setBarcodeFormats(
                    Barcode.FORMAT_EAN_13, Barcode.FORMAT_EAN_8,
                    Barcode.FORMAT_UPC_A, Barcode.FORMAT_UPC_E, Barcode.FORMAT_CODE_128,
                )
                .build()
        )
        val providerFuture = ProcessCameraProvider.getInstance(context)
        var provider: ProcessCameraProvider? = null

        providerFuture.addListener({
            if (disposed) return@addListener
            val p = providerFuture.get()
            provider = p

            val preview = Preview.Builder().build().also { it.setSurfaceProvider(previewView.surfaceProvider) }
            val analysis = ImageAnalysis.Builder()
                .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                .build()
            analysis.setAnalyzer(executor) { proxy ->
                val media = proxy.image
                if (media == null) {
                    proxy.close()
                    return@setAnalyzer
                }
                val input = InputImage.fromMediaImage(media, proxy.imageInfo.rotationDegrees)
                if (produceMode) {
                    val now = SystemClock.uptimeMillis()
                    if (labeler == null || now - lastLabel < 300) {
                        proxy.close()
                        return@setAnalyzer
                    }
                    lastLabel = now
                    labeler.process(input)
                        .addOnSuccessListener { labels ->
                            val scores = FloatArray(ProduceModel.CLASSES)
                            labels.forEach { l -> if (l.index in scores.indices) scores[l.index] = l.confidence }
                            if (!disposed) mainHandler.post { currentOnScores?.invoke(scores) }
                        }
                        .addOnCompleteListener { proxy.close() }
                    return@setAnalyzer
                }
                scanner.process(input)
                    .addOnSuccessListener { codes ->
                        val value = codes.firstNotNullOfOrNull { it.rawValue }
                        if (value != null && !disposed) mainHandler.post { currentOnCode(value) }
                    }
                    .addOnCompleteListener { proxy.close() }
            }

            val preferred = if (useFrontCamera) CameraSelector.DEFAULT_FRONT_CAMERA else CameraSelector.DEFAULT_BACK_CAMERA
            val fallback = if (useFrontCamera) CameraSelector.DEFAULT_BACK_CAMERA else CameraSelector.DEFAULT_FRONT_CAMERA
            val selector = listOf(preferred, fallback).firstOrNull { sel ->
                runCatching { p.hasCamera(sel) }.getOrDefault(false)
            }
            if (selector == null) {
                currentOnNoCamera()
                return@addListener
            }
            runCatching {
                p.unbindAll()
                p.bindToLifecycle(lifecycleOwner, selector, preview, analysis)
            }.onFailure { currentOnNoCamera() }
        }, ContextCompat.getMainExecutor(context))

        onDispose {
            disposed = true
            provider?.unbindAll()
            scanner.close()
            labeler?.close()
            executor.shutdown()
        }
    }

    AndroidView(factory = { previewView }, modifier = modifier)
}

/**
 * Kamera z celownikiem: prosi o uprawnienie, pokazuje podgląd i oddaje rozpoznane kody.
 * Używana w zakładkach „Skanuj” i „Kaucja”.
 */
@Composable
fun CameraBox(
    onCode: (String) -> Unit,
    hint: String,
    useFrontCamera: Boolean,
    onToggleCamera: () -> Unit,
    modifier: Modifier = Modifier,
    onScores: ((FloatArray) -> Unit)? = null,
) {
    val context = LocalContext.current
    val preview = LocalInspectionMode.current
    var hasPermission by remember {
        mutableStateOf(!preview && ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED)
    }
    var permissionDenied by remember { mutableStateOf(false) }
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        hasPermission = granted
        permissionDenied = !granted
    }
    LaunchedEffect(Unit) {
        if (!hasPermission && !preview) launcher.launch(Manifest.permission.CAMERA)
    }
    var noCamera by remember { mutableStateOf(false) }

    Box(
        modifier.clip(RoundedCornerShape(K.radius)).background(Color(0xFF15191D)),
        contentAlignment = Alignment.Center,
    ) {
        when {
            preview -> Viewfinder(onScores != null)
            hasPermission && !noCamera -> {
                CameraScanner(
                    useFrontCamera = useFrontCamera,
                    onCode = onCode,
                    onNoCamera = { noCamera = true },
                    modifier = Modifier.fillMaxSize(),
                    onScores = onScores,
                )
                Viewfinder(onScores != null)
            }
            noCamera -> CameraMessage(S.CameraNoCamera.t())
            else -> Column(horizontalAlignment = Alignment.CenterHorizontally) {
                CameraMessage(if (permissionDenied) S.CameraNoPermission.t() else S.CameraStarting.t())
                if (permissionDenied) {
                    KButton(S.CameraAllow.t(), { launcher.launch(Manifest.permission.CAMERA) }, Modifier.padding(top = 12.dp), height = 48.dp)
                }
            }
        }
        if (preview || (hasPermission && !noCamera)) {
            Row(
                Modifier.align(Alignment.TopStart).padding(12.dp).clip(RoundedCornerShape(K.radiusSmall))
                    .background(Color.Black.copy(alpha = 0.55f)).padding(horizontal = 12.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                KIcon(Ic.scan, size = 18.dp, tint = Color.White)
                Text(hint, color = Color.White, fontSize = 15.sp)
            }
            Box(
                Modifier.align(Alignment.BottomEnd).padding(12.dp).size(48.dp).clip(RoundedCornerShape(K.radius))
                    .background(Color.Black.copy(alpha = 0.55f)).clickable(onClick = onToggleCamera),
                contentAlignment = Alignment.Center,
            ) { KIcon(Ic.refresh, size = 24.dp, tint = Color.White, description = "Zmień kamerę") }
        }
    }
}

/** Celownik: narożniki ramki i czerwona linia lasera (wąsko na kod kreskowy, kwadrat na owoc). */
@Composable
private fun Viewfinder(square: Boolean) {
    val laser = rememberInfiniteTransition(label = "laser").animateFloat(0.35f, 1f, infiniteRepeatable(tween(900), RepeatMode.Reverse), label = "a")
    Canvas(Modifier.fillMaxSize()) {
        val w = if (square) size.height * 0.68f else size.width * 0.76f
        val h = if (square) size.height * 0.68f else minOf(size.height * 0.42f, 150.dp.toPx())
        val left = (size.width - w) / 2
        val top = (size.height - h) / 2
        val c = minOf(w, h) * 0.18f
        val stroke = 4.dp.toPx()
        val white = Color.White
        fun corner(x: Float, y: Float, dx: Float, dy: Float) {
            drawLine(white, Offset(x, y), Offset(x + dx * c, y), stroke, cap = StrokeCap.Square)
            drawLine(white, Offset(x, y), Offset(x, y + dy * c), stroke, cap = StrokeCap.Square)
        }
        corner(left, top, 1f, 1f)
        corner(left + w, top, -1f, 1f)
        corner(left, top + h, 1f, -1f)
        corner(left + w, top + h, -1f, -1f)
        if (!square) drawLine(Color(0xFFFF3B30).copy(alpha = laser.value), Offset(left + 12.dp.toPx(), top + h / 2),
            Offset(left + w - 12.dp.toPx(), top + h / 2), 2.dp.toPx())
    }
}

@Composable
private fun CameraMessage(text: String) {
    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
        KIcon(Ic.camera, size = 48.dp, tint = Color.White.copy(alpha = 0.8f))
        Text(text, color = Color.White, textAlign = TextAlign.Center, fontSize = 17.sp)
    }
}
