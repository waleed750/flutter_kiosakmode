# Flutter Android Kiosk Mode Example

## Description

Kiosk mode locks an Android device into one app. When kiosk mode is active, the user cannot freely leave the app, open other apps, or use the device like a normal tablet.

This project explains how to implement kiosk mode in Flutter using:

- Android Lock Task Mode
- Android Device Owner permission
- Android `DevicePolicyManager`
- Flutter `MethodChannel`

The flow is:

```text
Flutter app
  -> MethodChannel
  -> Native Android Kotlin code
  -> DevicePolicyManager
  -> startLockTask()
```

## 1. Requirements For Kiosk Mode

To make kiosk mode work, you need:

- A Flutter Android project
- Android 5.0 or newer
- A physical Android device or emulator
- ADB installed
- The app installed on the device
- The app set as Android Device Owner
- A `DeviceAdminReceiver` registered in `AndroidManifest.xml`
- Lock Task Mode started from native Android code

Important: the app cannot make itself Device Owner from inside Flutter or Android code.

For ADB testing, the device must not already have a Google account added. If needed, factory reset the device, skip Google sign-in, install the app, then run:

```bash
adb shell dpm set-device-owner com.example.kiosk_example/.MyDeviceAdminReceiver
```

Replace `com.example.kiosk_example` with your real package name.

## 2. How To Implement In Code

### Step 1: Update `AndroidManifest.xml`

The manifest is the first required Android file because it registers the permissions, Flutter embedding, activity, and device admin receiver.

Add these permissions above `<application>`:

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />
```

Add Flutter v2 embedding metadata inside `<application>`:

```xml
<meta-data
    android:name="flutterEmbedding"
    android:value="2" />
```

Register `MainActivity`:

```xml
<activity
    android:name=".MainActivity"
    android:exported="true"
    android:launchMode="singleTop"
    android:theme="@style/LaunchTheme"
    android:configChanges="orientation|keyboardHidden|keyboard|screenSize|smallestScreenSize|locale|layoutDirection|fontScale|screenLayout|density|uiMode"
    android:hardwareAccelerated="true"
    android:windowSoftInputMode="adjustResize">

    <meta-data
        android:name="io.flutter.embedding.android.NormalTheme"
        android:resource="@style/NormalTheme" />

    <intent-filter>
        <action android:name="android.intent.action.MAIN" />
        <category android:name="android.intent.category.LAUNCHER" />
    </intent-filter>

    <intent-filter>
        <action android:name="android.intent.action.MAIN" />
        <category android:name="android.intent.category.HOME" />
        <category android:name="android.intent.category.DEFAULT" />
    </intent-filter>
</activity>
```

Register the device admin receiver:

```xml
<receiver
    android:name=".MyDeviceAdminReceiver"
    android:label="KioskExample"
    android:permission="android.permission.BIND_DEVICE_ADMIN"
    android:exported="true">

    <meta-data
        android:name="android.app.device_admin"
        android:resource="@xml/policies" />

    <intent-filter>
        <action android:name="android.app.action.DEVICE_ADMIN_ENABLED" />
        <action android:name="android.app.action.PROFILE_PROVISIONING_COMPLETE" />
        <action android:name="android.intent.action.BOOT_COMPLETED" />
    </intent-filter>
</receiver>
```

### Step 2: Add `policies.xml`

Create:

```text
android/app/src/main/res/xml/policies.xml
```

Add:

```xml
<?xml version="1.0" encoding="utf-8"?>
<device-admin>
    <uses-policies>
        <!-- No extra policies required for basic Lock Task Mode -->
    </uses-policies>
</device-admin>
```

### Step 3: Add `MyDeviceAdminReceiver.kt`

Create:

```text
android/app/src/main/kotlin/com/example/kiosk_example/MyDeviceAdminReceiver.kt
```

Add:

```kotlin
package com.example.kiosk_example

import android.app.admin.DeviceAdminReceiver
import android.content.ComponentName
import android.content.Context

class MyDeviceAdminReceiver : DeviceAdminReceiver() {
    companion object {
        fun getComponentName(context: Context): ComponentName {
            return ComponentName(
                context.applicationContext,
                MyDeviceAdminReceiver::class.java
            )
        }
    }
}
```

Replace `com.example.kiosk_example` with your app package name.

### Step 4: Update `MainActivity.kt`

`MainActivity.kt` receives Flutter calls and starts or stops Lock Task Mode:

```kotlin
package com.example.kiosk_example

import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.os.Build.VERSION
import android.os.Build.VERSION_CODES
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val kioskChannel = "kioskModeLocked"

    private lateinit var adminComponentName: ComponentName
    private lateinit var devicePolicyManager: DevicePolicyManager

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            kioskChannel
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "startKioskMode" -> {
                    try {
                        manageKioskMode(true)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("KIOSK_ERROR", e.message, null)
                    }
                }

                "stopKioskMode" -> {
                    try {
                        manageKioskMode(false)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("KIOSK_ERROR", e.message, null)
                    }
                }

                "isDeviceOwner" -> {
                    val dpm = getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
                    result.success(dpm.isDeviceOwnerApp(packageName))
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun manageKioskMode(enable: Boolean) {
        if (VERSION.SDK_INT >= VERSION_CODES.LOLLIPOP) {
            devicePolicyManager =
                getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
            adminComponentName = MyDeviceAdminReceiver.getComponentName(this)

            devicePolicyManager.setLockTaskPackages(
                adminComponentName,
                arrayOf(packageName)
            )

            if (enable) {
                startLockTask()
            } else {
                stopLockTask()
            }
        }
    }
}
```

Make sure you use:

```kotlin
import io.flutter.embedding.android.FlutterActivity
```

Do not use the deleted v1 embedding:

```kotlin
import io.flutter.app.FlutterActivity
```

### Step 5: Add The Flutter MethodChannel Service

Create:

```text
lib/kiosk_mode_service.dart
```

Add:

```dart
import 'package:flutter/services.dart';

class KioskModeService {
  static const _channel = MethodChannel('kioskModeLocked');

  static Future<void> startKioskMode() async {
    await _channel.invokeMethod('startKioskMode');
  }

  static Future<void> stopKioskMode() async {
    await _channel.invokeMethod('stopKioskMode');
  }

  static Future<bool> isDeviceOwner() async {
    final result = await _channel.invokeMethod<bool>('isDeviceOwner');
    return result ?? false;
  }
}
```

Start kiosk mode from Flutter:

```dart
final isOwner = await KioskModeService.isDeviceOwner();

if (isOwner) {
  await KioskModeService.startKioskMode();
}
```

Stop kiosk mode from Flutter:

```dart
await KioskModeService.stopKioskMode();
```

In production, protect the stop action behind an admin-only screen, PIN, password, or hidden maintenance flow.

### Step 6: Add Android Styles If Missing

Create:

```text
android/app/src/main/res/values/styles.xml
```

Add:

```xml
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="LaunchTheme" parent="@android:style/Theme.Material.Light.NoActionBar">
        <item name="android:windowBackground">@android:color/white</item>
    </style>

    <style name="NormalTheme" parent="@android:style/Theme.Material.Light.NoActionBar">
        <item name="android:windowBackground">@android:color/white</item>
    </style>
</resources>
```

## 3. Files That Need To Be Added Or Updated

### `android/app/src/main/AndroidManifest.xml`

Registers permissions, Flutter v2 embedding, `MainActivity`, HOME launcher behavior, and `MyDeviceAdminReceiver`.

### `android/app/src/main/res/xml/policies.xml`

Declares device admin policies for `MyDeviceAdminReceiver`.

### `android/app/src/main/kotlin/.../MyDeviceAdminReceiver.kt`

Defines the Android `DeviceAdminReceiver` used by `DevicePolicyManager`.

### `android/app/src/main/kotlin/.../MainActivity.kt`

Receives calls from Flutter, checks Device Owner status, calls `setLockTaskPackages()`, `startLockTask()`, and `stopLockTask()`.

### `lib/kiosk_mode_service.dart`

Contains the Flutter `MethodChannel` wrapper for:

```text
startKioskMode()
stopKioskMode()
isDeviceOwner()
```

### `android/app/src/main/res/values/styles.xml`

Defines `LaunchTheme` and `NormalTheme` if your project does not already have them.

## Run The Project

Build and install:

```bash
flutter pub get
flutter build apk --debug
adb install build/app/outputs/flutter-apk/app-debug.apk
```

Set Device Owner:

```bash
adb shell dpm set-device-owner com.example.kiosk_example/.MyDeviceAdminReceiver
```

Open the app, check that `isDeviceOwner()` returns `true`, then call:

```dart
await KioskModeService.startKioskMode();
```
# flutter_kiosakmode
