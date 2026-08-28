package com.captaintouch.captaincloak.demo

import android.app.Activity
import android.graphics.Bitmap
import android.os.Handler
import android.os.Looper
import android.view.PixelCopy
import android.view.Window
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.captaintouch.captaincloak.ArgbImage
import com.captaintouch.captaincloak.CaptainCloak
import com.captaintouch.captaincloak.CaptainCloakError
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlinx.coroutines.suspendCancellableCoroutine

/**
 * Single-screen demo: type a message, tap Start, and the screen's own pixels get the message
 * hidden inside them via [CaptainCloak.hide]. The overlay carrying those pixels sits on top of
 * the real UI but never intercepts touches — unlike iOS/macOS, Compose composables don't consume
 * touch input unless they explicitly opt in (e.g. via `clickable`/`pointerInput`), so a plain
 * `Image` with no such modifier already lets taps fall through to `Stop` (and everything else)
 * underneath it.
 */
@Composable
fun DemoScreen() {
    var message by remember { mutableStateOf("") }
    var isRunning by remember { mutableStateOf(false) }
    var overlayBitmap by remember { mutableStateOf<ImageBitmap?>(null) }
    var errorMessage by remember { mutableStateOf<String?>(null) }

    val context = LocalContext.current
    val view = LocalView.current

    Box(modifier = Modifier.fillMaxSize()) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .systemBarsPadding()
                .padding(32.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center
        ) {
            Text("CaptainCloak", style = MaterialTheme.typography.headlineMedium)
            Spacer(Modifier.height(8.dp))
            Text(
                "Hide a message in this screen's pixels.",
                style = MaterialTheme.typography.bodyMedium,
                textAlign = TextAlign.Center
            )
            Spacer(Modifier.height(24.dp))
            OutlinedTextField(
                value = message,
                onValueChange = { message = it },
                label = { Text("Message to hide") },
                enabled = !isRunning,
                singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(Modifier.height(16.dp))
            Button(
                onClick = {
                    if (isRunning) {
                        isRunning = false
                        overlayBitmap = null
                    } else {
                        errorMessage = null
                        isRunning = true // recomposes to the "running" look; capture happens below once drawn
                    }
                },
                enabled = isRunning || message.isNotBlank()
            ) {
                Text(if (isRunning) "Stop" else "Start")
            }
            errorMessage?.let {
                Spacer(Modifier.height(16.dp))
                Text(it, color = MaterialTheme.colorScheme.error, textAlign = TextAlign.Center)
            }
            if (isRunning) {
                Spacer(Modifier.height(16.dp))
                Text(
                    "Hidden pixels are live on this screen — imperceptible by design. Tapping still works normally.",
                    style = MaterialTheme.typography.bodySmall,
                    textAlign = TextAlign.Center
                )
            }
        }

        overlayBitmap?.let { bitmap ->
            Image(bitmap = bitmap, contentDescription = null, modifier = Modifier.fillMaxSize())
        }
    }

    LaunchedEffect(isRunning) {
        if (!isRunning || overlayBitmap != null) return@LaunchedEffect

        // Let the "running" UI actually get laid out and drawn before capturing the window —
        // right after the click, the label/hint above haven't been drawn with their new state yet.
        withFrameNanos {}

        val window = (context as? Activity)?.window
        if (window == null || view.width == 0 || view.height == 0) {
            errorMessage = "Couldn't capture the screen to hide pixels in."
            isRunning = false
            return@LaunchedEffect
        }

        try {
            val captured = captureWindow(window, view.width, view.height)
            val encoded = CaptainCloak.hide(message, captured.toArgbImage())
            overlayBitmap = encoded.toBitmap().asImageBitmap()
        } catch (e: CaptainCloakError) {
            errorMessage = e.message
            isRunning = false
        } catch (e: Exception) {
            errorMessage = e.message ?: "Couldn't capture the screen to hide pixels in."
            isRunning = false
        }
    }
}

private suspend fun captureWindow(window: Window, width: Int, height: Int): Bitmap =
    suspendCancellableCoroutine { continuation ->
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        PixelCopy.request(
            window,
            bitmap,
            { result ->
                if (result == PixelCopy.SUCCESS) {
                    continuation.resume(bitmap)
                } else {
                    continuation.resumeWithException(IllegalStateException("PixelCopy failed with result $result"))
                }
            },
            Handler(Looper.getMainLooper())
        )
    }

private fun Bitmap.toArgbImage(): ArgbImage {
    val pixels = IntArray(width * height)
    getPixels(pixels, 0, width, 0, 0, width, height)
    return ArgbImage(width, height, pixels)
}

private fun ArgbImage.toBitmap(): Bitmap {
    val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
    bitmap.setPixels(pixels, 0, width, 0, 0, width, height)
    return bitmap
}
