package com.siftix.siftix

import android.content.ComponentName
import android.content.Context
import android.content.ServiceConnection
import android.content.pm.PackageManager
import android.os.IBinder
import rikka.shizuku.Shizuku
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference

/**
 * Safe lifecycle manager for Shizuku 13.x UserService binding.
 * Unlocks Android/data, Android/obb, Android/media inspection & cache cleanup
 * on Android 13–16 with NO root required.
 */
class ShizukuOps(private val context: Context) {

    private val serviceRef = AtomicReference<ITuyaShizukuService?>(null)
    private var bindLatch: CountDownLatch? = null

    private val userServiceArgs: Shizuku.UserServiceArgs by lazy {
        Shizuku.UserServiceArgs(ComponentName(context, TuyaShizukuService::class.java))
            .daemon(false)
            .processNameSuffix("tuya_shizuku")
            .debuggable(false)
            .version(3)
    }

    private val connection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
            if (binder != null && binder.pingBinder()) {
                serviceRef.set(ITuyaShizukuService.Stub.asInterface(binder))
            }
            bindLatch?.countDown()
        }

        override fun onServiceDisconnected(name: ComponentName?) {
            serviceRef.set(null)
            bindLatch?.countDown()
        }
    }

    fun isRunning(): Boolean {
        return try {
            Shizuku.pingBinder()
        } catch (_: Throwable) {
            false
        }
    }

    fun hasPermission(): Boolean {
        if (!isRunning()) return false
        return try {
            if (Shizuku.isPreV11()) {
                false
            } else {
                Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED
            }
        } catch (_: Throwable) {
            false
        }
    }

    fun requestPermission(requestCode: Int = REQUEST_CODE_SHIZUKU): Boolean {
        if (!isRunning()) return false
        return try {
            if (hasPermission()) {
                true
            } else {
                Shizuku.requestPermission(requestCode)
                true
            }
        } catch (_: Throwable) {
            false
        }
    }

    fun ensureService(timeoutMs: Long = 5000L): ITuyaShizukuService? {
        if (!hasPermission()) return null
        val existing = serviceRef.get()
        if (existing != null && existing.asBinder().pingBinder()) {
            return existing
        }
        val latch = CountDownLatch(1)
        bindLatch = latch
        return try {
            Shizuku.bindUserService(userServiceArgs, connection)
            latch.await(timeoutMs, TimeUnit.MILLISECONDS)
            serviceRef.get()
        } catch (_: Throwable) {
            null
        }
    }

    fun unbind() {
        try {
            if (isRunning()) {
                Shizuku.unbindUserService(userServiceArgs, connection, true)
            }
        } catch (_: Throwable) {
            // Safe ignore during teardown
        } finally {
            serviceRef.set(null)
        }
    }

    fun statusMap(): Map<String, Any> {
        val running = isRunning()
        val granted = hasPermission()
        return mapOf(
            "installed" to PrivilegedOps.isShizukuInstalled(context),
            "running" to running,
            "permissionGranted" to granted,
            "serviceBound" to (serviceRef.get()?.asBinder()?.pingBinder() == true)
        )
    }

    companion object {
        const val REQUEST_CODE_SHIZUKU = 4102
    }
}
