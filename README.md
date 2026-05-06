# Flutter Android Kiosk Mode Example

This project is a minimal example of how to integrate Android kiosk mode in a Flutter app using:

- Android Lock Task Mode
- Android Device Owner APIs
- A Flutter `MethodChannel`
- A custom `DeviceAdminReceiver`

It is intended as a reference implementation for developers who want to copy the same pattern into another Flutter project.

## What This Example Does

The app can:

- Check whether it is the Android Device Owner
- Start kiosk mode from Flutter
- Stop kiosk mode from Flutter
- Hide the Android navigation and status bars while locked
- Register itself as a HOME launcher so it can behave like a dedicated kiosk app
- Register a device admin receiver for Android device policy APIs

## Project Structure

```text
lib/
  main.dart
  kiosk_mode_service.dart

android/app/src/main/
  AndroidManifest.xml
  kotlin/com/example/kiosk_example/MainActivity.kt
  kotlin/com/example/kiosk_example/MyDeviceAdminReceiver.kt
  res/xml/policies.xml
```

## How It Works

Flutter calls native Android code through this channel:

```dart
static const _channel = MethodChannel('kioskModeLocked');
```

The native Android side handles these method names:

```text
startKioskMode
stopKioskMode
isDeviceOwner
```

`MainActivity.kt` receives those calls and uses Android's `DevicePolicyManager` to allow this app for Lock Task Mode:

```kotlin
mDevicePolicyManager.setLockTaskPackages(
    mAdminComponentName,
    arrayOf(packageName)
)
```

Then it starts or stops Lock Task Mode:

```kotlin
startLockTask()
stopLockTask()
```

## Requirements

- Flutter 3.x
- Android device or emulator
- Android 5.0+ for Lock Task Mode
- ADB installed and available in your terminal
- A device with no Google account added before setting Device Owner

For real kiosk deployments, use a physical Android tablet or dedicated Android device.

## Important Android Files

### AndroidManifest.xml

The manifest must include:

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />
```

`INTERNET` is required for Flutter debug mode because the Dart VM service opens a local HTTP socket.

The manifest also needs Flutter v2 embedding metadata:

```xml
<meta-data
    android:name="flutterEmbedding"
    android:value="2" />
```

Register the main activity:

```xml
<activity
    android:name=".MainActivity"
    android:exported="true"
    android:launchMode="singleTop"
    android:theme="@style/LaunchTheme"
    android:configChanges="orientation|keyboardHidden|keyboard|screenSize|smallestScreenSize|locale|layoutDirection|fontScale|screenLayout|density|uiMode"
    android:hardwareAccelerated="true"
    android:windowSoftInputMode="adjustResize">
```

Register the app as a launcher:

```xml
<intent-filter>
    <action android:name="android.intent.action.MAIN" />
    <category android:name="android.intent.category.LAUNCHER" />
</intent-filter>
```

Register the app as a HOME app for kiosk-style behavior:

```xml
<intent-filter>
    <action android:name="android.intent.action.MAIN" />
    <category android:name="android.intent.category.HOME" />
    <category android:name="android.intent.category.DEFAULT" />
</intent-filter>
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

### policies.xml

Create this file:

```text
android/app/src/main/res/xml/policies.xml
```

Basic Lock Task Mode does not need extra policies:

```xml
<?xml version="1.0" encoding="utf-8"?>
<device-admin>
    <uses-policies>
        <!-- No extra policies needed for Lock Task Mode kiosk -->
    </uses-policies>
</device-admin>
```

### MainActivity.kt

Your `MainActivity` must extend the modern Flutter v2 embedding class:

```kotlin
class MainActivity : FlutterActivity()
```

Do not use the old Android v1 embedding classes:

```text
io.flutter.app.FlutterActivity
io.flutter.app.FlutterApplication
PluginRegistry.Registrar
```

## Integrating Into Another Flutter Project

Use this checklist when copying the example into your own project.

1. Copy `kiosk_mode_service.dart` into your Flutter app.
2. Add the same `MethodChannel` name on both Flutter and Android:

```text
kioskModeLocked
```

3. Copy the native Kotlin logic from `MainActivity.kt`.
4. Copy `MyDeviceAdminReceiver.kt`.
5. Add `policies.xml` under `android/app/src/main/res/xml/`.
6. Add the required manifest permissions, metadata, activity config, HOME intent, and receiver.
7. Replace the package name `com.example.kiosk_example` with your real Android package.
8. Update the ADB device-owner command with your package name.

Example:

```bash
adb shell dpm set-device-owner your.package.name/.MyDeviceAdminReceiver
```

## Running This Example

Install dependencies:

```bash
flutter pub get
```

Build a debug APK:

```bash
flutter build apk --debug
```

Install it:

```bash
adb install build/app/outputs/flutter-apk/app-debug.apk
```

## Setting Device Owner

Lock Task Mode requires the app to be the Android Device Owner.

Important: the device must not already have a Google account configured. For a clean setup, factory reset the device and skip Google sign-in.

Then run:

```bash
adb shell dpm set-device-owner com.example.kiosk_example/.MyDeviceAdminReceiver
```

Expected result:

```text
Success: Device owner set to package ComponentInfo{com.example.kiosk_example/com.example.kiosk_example.MyDeviceAdminReceiver}
Active admin set to component {com.example.kiosk_example/com.example.kiosk_example.MyDeviceAdminReceiver}
```

After that, open the app and press `START KIOSK MODE`.

## Stopping Kiosk Mode

This example exposes a `STOP KIOSK MODE` button that calls:

```dart
await KioskModeService.stopKioskMode();
```

On Android, that maps to:

```kotlin
stopLockTask()
```

In a production app, keep an admin-only exit flow. Do not expose the stop action to normal kiosk users.

## Removing Device Owner

Android does not provide a simple ADB command to remove Device Owner after it is set.

Common options:

- Factory reset the device
- Add an internal admin-only action that calls `clearDeviceOwnerApp(packageName)`

Example native call:

```kotlin
mDevicePolicyManager.clearDeviceOwnerApp(packageName)
```

Use this carefully. Removing Device Owner disables the privileged kiosk behavior.

## Troubleshooting

### Build failed due to deleted Android v1 embedding

Make sure the manifest has:

```xml
<meta-data
    android:name="flutterEmbedding"
    android:value="2" />
```

Also make sure `MainActivity.kt` imports:

```kotlin
import io.flutter.embedding.android.FlutterActivity
```

not:

```kotlin
import io.flutter.app.FlutterActivity
```

### Dart VM service SocketException on 127.0.0.1

Add this permission to `AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.INTERNET" />
```

Flutter debug mode needs this for the local Dart VM service.

### set-device-owner fails

Common causes:

- A Google account is already added to the device
- Another app is already Device Owner
- The receiver package name is wrong
- The app was not installed before running the command
- The device is managed by another MDM/profile

For testing, factory reset the device, skip account setup, install the APK, then run the ADB command again.

### startLockTask does not fully lock the device

Check that:

- `isDeviceOwner` returns true
- `setLockTaskPackages()` is called before `startLockTask()`
- The package in the ADB command matches the installed app
- You are testing on Android 5.0 or newer

## Screen Pinning vs Device Owner Lock Task

| Feature | Screen Pinning | Device Owner Lock Task |
| --- | --- | --- |
| Needs Device Owner | No | Yes |
| Can be started by app code | Limited | Yes |
| Can be stopped by app code | Limited | Yes |
| Good for production kiosk | No | Yes |
| Survives reboot/Home behavior | No | Yes, with HOME setup |

## Production Notes

Before using this pattern in production:

- Use a real package name instead of `com.example.kiosk_example`
- Sign the release APK with your production key
- Add an admin-only unlock or maintenance flow
- Decide whether the app should be the default HOME launcher
- Test boot behavior, updates, power loss, and network loss
- Consider using Android Enterprise provisioning or an MDM for fleet deployment

## Build Verification

This project has been verified with:

```bash
flutter build apk --debug
```

The output APK is generated at:

```text
build/app/outputs/flutter-apk/app-debug.apk
```
# flutter_kiosakmode
