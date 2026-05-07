package com.example.kiosk_example

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import androidx.annotation.NonNull
import android.content.Context
import android.content.ComponentName
import android.app.admin.DevicePolicyManager
import android.os.Build.VERSION
import android.os.Build.VERSION_CODES
import android.util.Log

class MainActivity : FlutterActivity() {

    // Must match the channel name in your Dart code
    private val KIOSK_CHANNEL = "kioskModeLocked"

    private lateinit var mAdminComponentName: ComponentName
    private lateinit var mDevicePolicyManager: DevicePolicyManager

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            KIOSK_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "startKioskMode" -> {
                    try {
                        manageKioskMode(true)
                        result.success("Kiosk mode started")
                    } catch (e: Exception) {
                        result.error("KIOSK_ERROR", "Failed to start kiosk: ${e.message}", null)
                    }
                }
                "stopKioskMode" -> {
                    try {
                        manageKioskMode(false)
                        result.success("Kiosk mode stopped")
                    } catch (e: Exception) {
                        result.error("KIOSK_ERROR", "Failed to stop kiosk: ${e.message}", null)
                    }
                }
                "isDeviceOwner" -> {
                    val dpm = getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
                    val adminComp = MyDeviceAdminReceiver.getComponentName(this)
                    result.success(dpm.isDeviceOwnerApp(packageName))
                }
                "removeKioskAdmin" -> {
                    try {
                        removeKioskAdmin()
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("KIOSK_ERROR", "Failed to remove kiosk admin: ${e.message}", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun removeKioskAdmin() {
        val dpm = getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
        val adminComp = MyDeviceAdminReceiver.getComponentName(this)
        if (dpm.isDeviceOwnerApp(packageName)) {
            // Stop lock task before clearing owner to avoid IllegalStateException
            stopLockTask()
            dpm.clearDeviceOwnerApp(packageName)
            dpm.removeActiveAdmin(adminComp)
            Log.d("KioskMode", "Device owner cleared and admin removed")
        } else {
            throw Exception("App is not the device owner")
        }
    }

    private fun manageKioskMode(enable: Boolean) {
        if (VERSION.SDK_INT >= VERSION_CODES.LOLLIPOP) {
            mDevicePolicyManager =
                getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
            mAdminComponentName = MyDeviceAdminReceiver.getComponentName(this)

            // Allowlist this app's package so it can run in lock task mode
            mDevicePolicyManager.setLockTaskPackages(
                mAdminComponentName,
                arrayOf(packageName)
            )

            if (enable) {
                this.startLockTask()
                Log.d("KioskMode", "Lock task started")
            } else {
                this.stopLockTask()
                Log.d("KioskMode", "Lock task stopped")
            }
        }
    }
}
