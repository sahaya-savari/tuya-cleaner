package com.siftix.siftix

import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private lateinit var storageBridge: StorageBridge

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        storageBridge = StorageBridge(applicationContext, this)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.tuya.cleaner/storage"
        ).setMethodCallHandler(storageBridge)
        registerDynamicShortcuts()
        TuyaHomeWidgetProvider.updateAll(applicationContext)
    }

    private fun registerDynamicShortcuts() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N_MR1) return
        try {
            val sm = getSystemService(ShortcutManager::class.java) ?: return
            val icon = Icon.createWithResource(this, applicationInfo.icon)
            val shortcuts = listOf(
                ShortcutInfo.Builder(this, "onetap")
                    .setShortLabel("One-Tap Sweep")
                    .setLongLabel("Run One-Tap Sweep")
                    .setIcon(icon)
                    .setIntent(
                        Intent(this, MainActivity::class.java).apply {
                            action = Intent.ACTION_VIEW
                            putExtra("shortcut_action", "onetap")
                        }
                    )
                    .build(),
                ShortcutInfo.Builder(this, "swiper")
                    .setShortLabel("Swiper")
                    .setLongLabel("Open Media Swiper")
                    .setIcon(icon)
                    .setIntent(
                        Intent(this, MainActivity::class.java).apply {
                            action = Intent.ACTION_VIEW
                            putExtra("shortcut_action", "swiper")
                        }
                    )
                    .build(),
                ShortcutInfo.Builder(this, "appcontrol")
                    .setShortLabel("AppControl")
                    .setLongLabel("Manage Installed Apps")
                    .setIcon(icon)
                    .setIntent(
                        Intent(this, MainActivity::class.java).apply {
                            action = Intent.ACTION_VIEW
                            putExtra("shortcut_action", "appcontrol")
                        }
                    )
                    .build()
            )
            sm.dynamicShortcuts = shortcuts
        } catch (_: Throwable) {
            // Non-fatal on restricted launchers
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (::storageBridge.isInitialized && storageBridge.handleActivityResult(requestCode, resultCode, data)) {
            return
        }
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        if (::storageBridge.isInitialized &&
            storageBridge.handleRequestPermissionsResult(requestCode, permissions, grantResults)
        ) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        if (::storageBridge.isInitialized) {
            storageBridge.dispose()
        }
        super.onDestroy()
    }
}
