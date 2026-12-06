package com.example.pimbi

import android.content.Context
import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val alertChannel = "pimbi/alerts"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, alertChannel)
            .setMethodCallHandler { call, result ->
                if (call.method != "playFinishAlert") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }

                val soundEnabled = call.argument<Boolean>("sound") ?: true
                try {
                    val vibrator = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                    if (vibrator.hasVibrator()) {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            vibrator.vibrate(
                                VibrationEffect.createWaveform(
                                    longArrayOf(0, 260, 130, 260, 130, 520),
                                    intArrayOf(0, 255, 0, 255, 0, 255),
                                    -1
                                )
                            )
                        } else {
                            @Suppress("DEPRECATION")
                            vibrator.vibrate(1170)
                        }
                    }

                    if (soundEnabled) {
                        val tone = ToneGenerator(AudioManager.STREAM_ALARM, 100)
                        tone.startTone(ToneGenerator.TONE_PROP_ACK, 900)
                        Handler(Looper.getMainLooper()).postDelayed({ tone.release() }, 1100)
                    }
                    result.success(true)
                } catch (error: Exception) {
                    result.error("ALERT_FAILED", error.message, null)
                }
            }
    }
}