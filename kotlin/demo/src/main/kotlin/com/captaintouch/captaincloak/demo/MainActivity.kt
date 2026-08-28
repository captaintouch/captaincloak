package com.captaintouch.captaincloak.demo

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.core.view.WindowCompat

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Draw edge-to-edge so the root Compose view's bounds equal the window's actual pixel
        // dimensions — PixelCopy captures the whole window, and DemoScreen relies on its own
        // bounds matching that exactly so the hidden-pixel overlay lines up with what's captured.
        WindowCompat.setDecorFitsSystemWindows(window, false)
        setContent {
            MaterialTheme {
                Surface {
                    DemoScreen()
                }
            }
        }
    }
}
