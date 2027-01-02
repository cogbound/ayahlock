package com.ayahlock.ayah_lock

import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Lets a ringing prayer alarm appear over the locked screen. Nothing else of
 * the app is ever shown there.
 */
class MainActivity : FlutterActivity() {
    private var alarm = false

    override fun onCreate(savedInstanceState: Bundle?) {
        markAlarm(isAlarm(intent))
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        markAlarm(isAlarm(intent))
        super.onNewIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        markAlarm(alarm)
    }

    override fun onStop() {
        // While another app is in front, Android has to know beforehand that this
        // one may open over the lock screen, or the alarm would wait behind it.
        // If the phone was locked with this app in front, it stays hidden.
        val screenOn = (getSystemService(Context.POWER_SERVICE) as PowerManager).isInteractive
        if (!alarm && screenOn) overLock(true)
        super.onStop()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ayahlock/alarm").setMethodCallHandler { call, result ->
            when (call.method) {
                "done" -> {
                    val locked = (getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager).isKeyguardLocked
                    if (alarm && locked) moveTaskToBack(true) // back to the lock screen
                    markAlarm(false)
                    result.success(null)
                }
                "canFullScreen" -> {
                    val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    result.success(
                        Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE || manager.canUseFullScreenIntent()
                    )
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun isAlarm(intent: Intent?): Boolean =
        intent != null &&
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0 &&
            intent.getStringExtra("payload")?.startsWith("alarm\n") == true

    private fun markAlarm(on: Boolean) {
        alarm = on
        overLock(on)
        if (on) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    private fun overLock(on: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(on)
            setTurnScreenOn(on)
        }
    }
}
