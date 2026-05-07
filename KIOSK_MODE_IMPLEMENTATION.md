# Kiosk Mode Implementation Guide - Android Native Code

**Objective**: Implement a password-protected kiosk mode that restricts device functionality to a single app while providing an admin interface to enable/disable the mode.

---

## Table of Contents

1. [Overview](#overview)
2. [What is Kiosk Mode?](#what-is-kiosk-mode)
3. [Why Use Kiosk Mode?](#why-use-kiosk-mode)
4. [Architecture](#architecture)
5. [Android Implementation Steps](#android-implementation-steps)
6. [Password Protection Implementation](#password-protection-implementation)
7. [Home Screen UI Changes](#home-screen-ui-changes)
8. [Code Examples](#code-examples)
9. [Testing & Verification](#testing--verification)
10. [Troubleshooting](#troubleshooting)

---

## Overview

This guide provides a complete implementation of **Android Kiosk Mode** with password protection in a Flutter app. The kiosk mode restricts the device to run only the specified app, hiding system UI elements (navigation bar, status bar), and preventing users from accessing other apps or device settings.

**Key Features to Implement**:
- ✅ Kiosk mode toggle button on the home screen
- ✅ Password protection (MD5/SHA256 hashed)
- ✅ Persistent password storage (SharedPreferences/EncryptedSharedPreferences)
- ✅ Admin panel for password setup/change
- ✅ Lock Task Mode implementation
- ✅ Device Owner validation
- ✅ System UI hiding (status bar & navigation bar)
- ✅ Home launcher configuration

---

## What is Kiosk Mode?

Kiosk mode is an **Android Device Owner mode** that:

1. **Locks the device** to a single app (Lock Task Mode)
2. **Hides system navigation** (back, home, recent apps buttons)
3. **Disables access** to Settings, other apps, notifications
4. **Provides app-only experience** - perfect for public displays, ATMs, information kiosks, point-of-sale systems
5. **Survives reboots** when configured as the default HOME launcher

### Lock Task Mode vs Screen Pinning

| Feature | Screen Pinning | Lock Task Mode (Device Owner) |
| --- | --- | --- |
| Requires Device Owner | ❌ No | ✅ Yes |
| App can start it | ⚠️ Limited | ✅ Yes |
| Hides navigation bar | ⚠️ Limited | ✅ Yes |
| Survives reboot | ❌ No | ✅ Yes |
| Production ready | ❌ No | ✅ Yes |
| Security level | Low | High |

---

## Why Use Kiosk Mode?

### Use Cases

1. **Retail POS Systems** - Restrict device to payment app only
2. **Public Information Kiosks** - Lock to info display app
3. **Hospital Check-in** - Single app for patient registration
4. **Museum Audio Guides** - Control device access
5. **Digital Signage** - Prevent tampering with content
6. **Classroom Devices** - Control student device access
7. **ATM/Payment Terminals** - High security requirement

### Security Benefits

- Prevents accidental app access
- Hides sensitive system settings
- Disables ADB and USB debugging (when properly configured)
- App state protected from user interference
- Audit trail of who started/stopped kiosk mode

---

## Architecture

### Component Diagram

```
┌─────────────────────────────────────────────────────────┐
│                    Flutter Layer                        │
├─────────────────────────────────────────────────────────┤
│  - KioskModeService (Dart/Flutter)                      │
│  - UI: Home Screen with Kiosk Mode Button               │
│  - PasswordDialog for Admin Entry                       │
└──────────────────────┬──────────────────────────────────┘
                       │ MethodChannel
                       ↓
┌─────────────────────────────────────────────────────────┐
│                  Android Native Layer                   │
├─────────────────────────────────────────────────────────┤
│  MainActivity.kt                                        │
│  ├─ MethodChannelHandler (receives Flutter calls)       │
│  ├─ KioskManager (business logic)                       │
│  └─ PasswordManager (password validation)               │
│                                                         │
│  MyDeviceAdminReceiver.kt                              │
│  └─ Handles Device Policy Manager callbacks            │
│                                                         │
│  Storage                                               │
│  ├─ SharedPreferences (password hash)                  │
│  ├─ EncryptedSharedPreferences (sensitive data)        │
│  └─ AndroidKeyStore (encryption keys)                 │
└─────────────────────────────────────────────────────────┘
```

### Method Channel Communication

```
Flutter Side:
  await methodChannel.invokeMethod('startKioskMode', {'password': 'admin123'})

  ↓↓↓ Via MethodChannel ↓↓↓

Android Side:
  override fun onMethodCall(call: MethodCall, result: Result) {
    when (call.method) {
      "startKioskMode" -> {
        val password = call.argument<String>("password")
        if (validatePassword(password)) {
          startKioskMode()
        }
      }
    }
  }
```

---

## Android Implementation Steps

### Step 1: Update AndroidManifest.xml

Add required permissions and register components:

```xml
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    package="com.example.kiosk_example">

    <!-- Required Permissions -->
    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />
    <uses-permission android:name="android.permission.BIND_DEVICE_ADMIN" />
    <uses-permission android:name="android.permission.DISABLE_KEYGUARD" />
    <uses-permission android:name="android.permission.REORDER_TASKS" />

    <application
        android:allowBackup="false"
        android:label="@string/app_name"
        android:theme="@style/Theme.KioskExample">

        <!-- Flutter v2 Embedding Metadata -->
        <meta-data
            android:name="flutterEmbedding"
            android:value="2" />

        <!-- Main Activity -->
        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:launchMode="singleTop"
            android:theme="@style/LaunchTheme"
            android:configChanges="orientation|keyboardHidden|keyboard|screenSize|smallestScreenSize|locale|layoutDirection|fontScale|screenLayout|density|uiMode"
            android:hardwareAccelerated="true"
            android:windowSoftInputMode="adjustResize">

            <!-- App Launcher Intent -->
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>

            <!-- Home Launcher Intent (for Kiosk) -->
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.HOME" />
                <category android:name="android.intent.category.DEFAULT" />
            </intent-filter>
        </activity>

        <!-- Device Admin Receiver -->
        <receiver
            android:name=".MyDeviceAdminReceiver"
            android:label="@string/app_name"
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

    </application>

</manifest>
```

---

### Step 2: Create Device Admin Policies (policies.xml)

Create file: `android/app/src/main/res/xml/policies.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<device-admin>
    <uses-policies>
        <!-- Lock Task Mode doesn't require specific policies -->
        <!-- But you can add more if needed:
        <limit-password />
        <force-lock />
        <reset-password />
        -->
    </uses-policies>
</device-admin>
```

---

### Step 3: Implement Device Admin Receiver

Create file: `android/app/src/main/kotlin/com/example/kiosk_example/MyDeviceAdminReceiver.kt`

```kotlin
package com.example.kiosk_example

import android.app.admin.DeviceAdminReceiver
import android.content.ComponentName
import android.content.Context

class MyDeviceAdminReceiver : DeviceAdminReceiver() {
    
    companion object {
        fun getComponentName(context: Context): ComponentName {
            return ComponentName(context, MyDeviceAdminReceiver::class.java)
        }
    }

    override fun onEnabled(context: Context, intent: android.content.Intent) {
        super.onEnabled(context, intent)
        // Called when device admin is enabled
        android.util.Log.d("DeviceAdminReceiver", "Device admin enabled")
    }

    override fun onDisabled(context: Context, intent: android.content.Intent) {
        super.onDisabled(context, intent)
        // Called when device admin is disabled
        android.util.Log.d("DeviceAdminReceiver", "Device admin disabled")
    }

    override fun onBoot(context: Context, intent: android.content.Intent) {
        super.onBoot(context, intent)
        // Called on device boot
        android.util.Log.d("DeviceAdminReceiver", "Device boot completed")
    }
}
```

---

### Step 4: Implement MainActivity with Kiosk Mode Logic

Create/Update: `android/app/src/main/kotlin/com/example/kiosk_example/MainActivity.kt`

```kotlin
package com.example.kiosk_example

import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest

class MainActivity : FlutterActivity() {

    companion object {
        private const val CHANNEL = "com.example.kiosk_example/kiosk"
        private const val PREFS_NAME = "kiosk_prefs"
        private const val PASSWORD_HASH_KEY = "password_hash"
        private const val KIOSK_ENABLED_KEY = "kiosk_enabled"
    }

    private lateinit var mDevicePolicyManager: DevicePolicyManager
    private lateinit var mAdminComponentName: ComponentName
    private lateinit var mSharedPreferences: SharedPreferences

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Initialize Device Policy Manager
        mDevicePolicyManager = getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
        mAdminComponentName = MyDeviceAdminReceiver.getComponentName(this)

        // Initialize SharedPreferences
        mSharedPreferences = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

        // Setup Method Channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startKioskMode" -> {
                    val password = call.argument<String>("password") ?: ""
                    val success = startKioskMode(password)
                    result.success(success)
                }
                "stopKioskMode" -> {
                    val password = call.argument<String>("password") ?: ""
                    val success = stopKioskMode(password)
                    result.success(success)
                }
                "isKioskModeActive" -> {
                    result.success(isKioskModeActive())
                }
                "isDeviceOwner" -> {
                    result.success(isDeviceOwner())
                }
                "setPassword" -> {
                    val oldPassword = call.argument<String>("oldPassword") ?: ""
                    val newPassword = call.argument<String>("newPassword") ?: ""
                    val success = setPassword(oldPassword, newPassword)
                    result.success(success)
                }
                "hasPassword" -> {
                    result.success(hasPassword())
                }
                else -> result.notImplemented()
            }
        }
    }

    /**
     * Start Kiosk Mode (with password verification)
     */
    private fun startKioskMode(password: String): Boolean {
        // Validate password
        if (!validatePassword(password)) {
            android.util.Log.e("KioskMode", "Invalid password provided")
            return false
        }

        // Check if device is owner
        if (!isDeviceOwner()) {
            android.util.Log.e("KioskMode", "App is not device owner")
            return false
        }

        try {
            // Allow this package for Lock Task Mode
            val allowedPackages = arrayOf(packageName)
            mDevicePolicyManager.setLockTaskPackages(mAdminComponentName, allowedPackages)

            // Start Lock Task Mode
            startLockTask()

            // Hide system UI
            hideSystemUI()

            // Save state
            mSharedPreferences.edit().putBoolean(KIOSK_ENABLED_KEY, true).apply()

            android.util.Log.d("KioskMode", "Kiosk mode started successfully")
            return true
        } catch (e: Exception) {
            android.util.Log.e("KioskMode", "Error starting kiosk mode: ${e.message}")
            return false
        }
    }

    /**
     * Stop Kiosk Mode (with password verification)
     */
    private fun stopKioskMode(password: String): Boolean {
        // Validate password - only admin can stop
        if (!validatePassword(password)) {
            android.util.Log.e("KioskMode", "Invalid password for stop action")
            return false
        }

        try {
            // Stop Lock Task Mode
            stopLockTask()

            // Show system UI
            showSystemUI()

            // Clear lock task packages
            mDevicePolicyManager.setLockTaskPackages(mAdminComponentName, arrayOf())

            // Save state
            mSharedPreferences.edit().putBoolean(KIOSK_ENABLED_KEY, false).apply()

            android.util.Log.d("KioskMode", "Kiosk mode stopped successfully")
            return true
        } catch (e: Exception) {
            android.util.Log.e("KioskMode", "Error stopping kiosk mode: ${e.message}")
            return false
        }
    }

    /**
     * Hide System UI (Navigation Bar & Status Bar)
     */
    private fun hideSystemUI() {
        val decorView = window.decorView
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            // Android 11+
            val insetsController = decorView.windowInsetsController
            if (insetsController != null) {
                insetsController.hide(WindowInsets.Type.systemBars())
                insetsController.systemBarsBehavior = WindowInsetsController.BEHAVIOR_SHOW_BARGES_BY_SWIPE
            }
        } else {
            // Below Android 11
            decorView.systemUiVisibility = (
                    View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                            or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                            or View.SYSTEM_UI_FLAG_FULLSCREEN
                    )
        }
    }

    /**
     * Show System UI (Navigation Bar & Status Bar)
     */
    private fun showSystemUI() {
        val decorView = window.decorView
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            // Android 11+
            val insetsController = decorView.windowInsetsController
            if (insetsController != null) {
                insetsController.show(WindowInsets.Type.systemBars())
            }
        } else {
            // Below Android 11
            decorView.systemUiVisibility = View.SYSTEM_UI_FLAG_VISIBLE
        }
    }

    /**
     * Check if this app is the device owner
     */
    private fun isDeviceOwner(): Boolean {
        return mDevicePolicyManager.isDeviceOwnerApp(packageName)
    }

    /**
     * Check if kiosk mode is currently active
     */
    private fun isKioskModeActive(): Boolean {
        return mSharedPreferences.getBoolean(KIOSK_ENABLED_KEY, false)
    }

    /**
     * Validate password against stored hash
     */
    private fun validatePassword(password: String): Boolean {
        if (password.isEmpty()) return false

        val storedHash = mSharedPreferences.getString(PASSWORD_HASH_KEY, null) ?: return false
        val inputHash = hashPassword(password)
        return storedHash == inputHash
    }

    /**
     * Set or update the admin password
     */
    private fun setPassword(oldPassword: String, newPassword: String): Boolean {
        // If no password exists, allow setting initial password
        if (!hasPassword()) {
            if (oldPassword.isNotEmpty()) return false // Old password should be empty
            
            if (newPassword.isEmpty()) return false
            val hash = hashPassword(newPassword)
            mSharedPreferences.edit().putString(PASSWORD_HASH_KEY, hash).apply()
            android.util.Log.d("KioskMode", "Password set successfully")
            return true
        }

        // Validate old password
        if (!validatePassword(oldPassword)) {
            android.util.Log.e("KioskMode", "Invalid old password")
            return false
        }

        if (newPassword.isEmpty()) return false
        val hash = hashPassword(newPassword)
        mSharedPreferences.edit().putString(PASSWORD_HASH_KEY, hash).apply()
        android.util.Log.d("KioskMode", "Password changed successfully")
        return true
    }

    /**
     * Check if password is set
     */
    private fun hasPassword(): Boolean {
        return mSharedPreferences.getString(PASSWORD_HASH_KEY, null) != null
    }

    /**
     * Hash password using SHA256
     */
    private fun hashPassword(password: String): String {
        val digest = MessageDigest.getInstance("SHA-256")
        val hash = digest.digest(password.toByteArray(Charsets.UTF_8))
        return hash.joinToString("") { "%02x".format(it) }
    }
}
```

---

### Step 5: Implement Flutter Kiosk Mode Service

Create file: `lib/services/kiosk_mode_service.dart`

```dart
import 'package:flutter/services.dart';

class KioskModeService {
  static const platform = MethodChannel('com.example.kiosk_example/kiosk');

  /// Start kiosk mode with password verification
  static Future<bool> startKioskMode(String password) async {
    try {
      final bool result = await platform.invokeMethod(
        'startKioskMode',
        {'password': password},
      );
      return result;
    } on PlatformException catch (e) {
      print('Error starting kiosk mode: ${e.message}');
      return false;
    }
  }

  /// Stop kiosk mode with password verification
  static Future<bool> stopKioskMode(String password) async {
    try {
      final bool result = await platform.invokeMethod(
        'stopKioskMode',
        {'password': password},
      );
      return result;
    } on PlatformException catch (e) {
      print('Error stopping kiosk mode: ${e.message}');
      return false;
    }
  }

  /// Check if kiosk mode is currently active
  static Future<bool> isKioskModeActive() async {
    try {
      final bool result = await platform.invokeMethod('isKioskModeActive');
      return result;
    } on PlatformException catch (e) {
      print('Error checking kiosk mode status: ${e.message}');
      return false;
    }
  }

  /// Check if app is device owner
  static Future<bool> isDeviceOwner() async {
    try {
      final bool result = await platform.invokeMethod('isDeviceOwner');
      return result;
    } on PlatformException catch (e) {
      print('Error checking device owner status: ${e.message}');
      return false;
    }
  }

  /// Set or update the admin password
  static Future<bool> setPassword(String oldPassword, String newPassword) async {
    try {
      final bool result = await platform.invokeMethod(
        'setPassword',
        {'oldPassword': oldPassword, 'newPassword': newPassword},
      );
      return result;
    } on PlatformException catch (e) {
      print('Error setting password: ${e.message}');
      return false;
    }
  }

  /// Check if password is already set
  static Future<bool> hasPassword() async {
    try {
      final bool result = await platform.invokeMethod('hasPassword');
      return result;
    } on PlatformException catch (e) {
      print('Error checking password status: ${e.message}');
      return false;
    }
  }
}
```

---

### Step 6: Create Home Screen UI with Kiosk Mode Button

Create/Update: `lib/screens/home_screen.dart`

```dart
import 'package:flutter/material.dart';
import '../services/kiosk_mode_service.dart';

class HomeScreen extends StatefulWidget {
  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isKioskModeActive = false;
  bool _isDeviceOwner = false;
  bool _hasPassword = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _checkKioskStatus();
  }

  /// Check current kiosk mode status
  Future<void> _checkKioskStatus() async {
    final isActive = await KioskModeService.isKioskModeActive();
    final isOwner = await KioskModeService.isDeviceOwner();
    final hasPassword = await KioskModeService.hasPassword();

    setState(() {
      _isKioskModeActive = isActive;
      _isDeviceOwner = isOwner;
      _hasPassword = hasPassword;
    });
  }

  /// Show password dialog for kiosk mode toggle
  void _showPasswordDialog({required bool isStarting}) {
    final passwordController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isStarting ? 'Enable Kiosk Mode' : 'Disable Kiosk Mode'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(isStarting
                ? 'Enter admin password to enable kiosk mode'
                : 'Enter admin password to disable kiosk mode'),
            const SizedBox(height: 16),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'Admin Password',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _toggleKioskMode(passwordController.text, isStarting);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  /// Show password setup dialog for first-time setup
  void _showSetPasswordDialog() {
    final passwordController = TextEditingController();
    final confirmController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Set Admin Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Set a secure admin password to control kiosk mode'),
            const SizedBox(height: 16),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'New Password',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: confirmController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'Confirm Password',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (passwordController.text != confirmController.text) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Passwords do not match')),
                );
                return;
              }

              Navigator.pop(context);
              await _setPassword('', passwordController.text);
            },
            child: const Text('SET PASSWORD'),
          ),
        ],
      ),
    );
  }

  /// Toggle kiosk mode
  Future<void> _toggleKioskMode(String password, bool isStarting) async {
    setState(() => _isLoading = true);

    final bool success = isStarting
        ? await KioskModeService.startKioskMode(password)
        : await KioskModeService.stopKioskMode(password);

    setState(() => _isLoading = false);

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isStarting
                ? 'Kiosk mode enabled successfully'
                : 'Kiosk mode disabled successfully',
          ),
        ),
      );
      await _checkKioskStatus();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed: Invalid password or device is not owner'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// Set admin password
  Future<void> _setPassword(String oldPassword, String newPassword) async {
    setState(() => _isLoading = true);

    final bool success =
        await KioskModeService.setPassword(oldPassword, newPassword);

    setState(() => _isLoading = false);

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password set successfully')),
      );
      await _checkKioskStatus();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to set password'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kiosk Mode Control'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Status Cards
              _buildStatusCard(
                title: 'Device Owner',
                status: _isDeviceOwner ? 'YES' : 'NO',
                color: _isDeviceOwner ? Colors.green : Colors.red,
              ),
              const SizedBox(height: 12),
              _buildStatusCard(
                title: 'Kiosk Mode Status',
                status: _isKioskModeActive ? 'ACTIVE' : 'INACTIVE',
                color: _isKioskModeActive ? Colors.orange : Colors.blue,
              ),
              const SizedBox(height: 12),
              _buildStatusCard(
                title: 'Admin Password',
                status: _hasPassword ? 'SET' : 'NOT SET',
                color: _hasPassword ? Colors.green : Colors.orange,
              ),
              const SizedBox(height: 32),

              // Main Kiosk Mode Button
              if (_isDeviceOwner)
                ElevatedButton.icon(
                  onPressed: _isLoading
                      ? null
                      : () => _showPasswordDialog(
                          isStarting: !_isKioskModeActive),
                  icon: Icon(_isKioskModeActive ? Icons.lock : Icons.lock_open),
                  label: Text(
                    _isKioskModeActive
                        ? 'DISABLE KIOSK MODE'
                        : 'ENABLE KIOSK MODE',
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: _isKioskModeActive
                        ? Colors.red
                        : Colors.green,
                    foregroundColor: Colors.white,
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              else
                Card(
                  color: Colors.red.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        const Icon(Icons.warning, color: Colors.red, size: 32),
                        const SizedBox(height: 8),
                        const Text(
                          'Device Owner Required',
                          style: TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'This app must be set as device owner to use kiosk mode.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.red),
                        ),
                      ],
                    ),
                  ),
                ),

              const SizedBox(height: 24),

              // Admin Password Setup
              if (!_hasPassword && _isDeviceOwner)
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _showSetPasswordDialog,
                  icon: const Icon(Icons.lock_outline),
                  label: const Text('SET ADMIN PASSWORD'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                  ),
                ),

              const SizedBox(height: 32),

              // Instructions
              _buildInformationCard(),
            ],
          ),
        ),
      ),
    );
  }

  /// Build status card widget
  Widget _buildStatusCard({
    required String title,
    required String status,
    required Color color,
  }) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                status,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Build information card
  Widget _buildInformationCard() {
    return Card(
      color: Colors.blue.shade50,
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'ℹ️ Kiosk Mode Information',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.blue,
              ),
            ),
            const SizedBox(height: 12),
            _buildInfoItem(
              '1. Set Admin Password',
              'Click "SET ADMIN PASSWORD" to create a secure password',
            ),
            _buildInfoItem(
              '2. Enable Kiosk Mode',
              'Enter your admin password to lock the device',
            ),
            _buildInfoItem(
              '3. Device Locked',
              'Only this app will be accessible; system UI is hidden',
            ),
            _buildInfoItem(
              '4. Disable Kiosk Mode',
              'Click the button and enter password to unlock',
            ),
          ],
        ),
      ),
    );
  }

  /// Build info item widget
  Widget _buildInfoItem(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 12,
              color: Colors.blue,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }
}
```

---

## Password Protection Implementation

### Security Best Practices

1. **Hashing Algorithm**: Use SHA-256 (not MD5)
   ```kotlin
   MessageDigest.getInstance("SHA-256")
   ```

2. **Password Storage**:
   - ✅ Store only the hash, never the plaintext password
   - ✅ Use EncryptedSharedPreferences for additional security
   - ❌ Never hardcode passwords

3. **Salt** (Optional enhancement):
   ```kotlin
   private fun hashPasswordWithSalt(password: String, salt: String): String {
       val digest = MessageDigest.getInstance("SHA-256")
       return digest.digest((password + salt).toByteArray(Charsets.UTF_8))
           .joinToString("") { "%02x".format(it) }
   }
   ```

4. **Rate Limiting** (Recommended):
   ```kotlin
   private var failedAttempts = 0
   private var lastFailTime = 0L
   
   private fun validatePasswordWithRateLimit(password: String): Boolean {
       val currentTime = System.currentTimeMillis()
       
       // Lock after 5 failed attempts for 30 seconds
       if (failedAttempts >= 5 && (currentTime - lastFailTime) < 30000) {
           return false
       }
       
       if (!validatePassword(password)) {
           failedAttempts++
           lastFailTime = currentTime
           return false
       }
       
       failedAttempts = 0
       return true
   }
   ```

---

## Home Screen UI Changes

### Layout Structure

```
┌─────────────────────────────────────┐
│  Kiosk Mode Control        (AppBar) │
├─────────────────────────────────────┤
│                                     │
│  ┌─────────────────────────────────┐│
│  │ Device Owner: YES              ││
│  └─────────────────────────────────┘│
│                                     │
│  ┌─────────────────────────────────┐│
│  │ Kiosk Status: INACTIVE         ││
│  └─────────────────────────────────┘│
│                                     │
│  ┌─────────────────────────────────┐│
│  │ Admin Password: SET            ││
│  └─────────────────────────────────┘│
│                                     │
│  ┌─────────────────────────────────┐│
│  │ 🔓 ENABLE KIOSK MODE          ││
│  └─────────────────────────────────┘│
│                                     │
│  ℹ️ Kiosk Mode Information         │
│  ├─ Step 1: Set Admin Password     │
│  ├─ Step 2: Enable Kiosk Mode      │
│  ├─ Step 3: Device Locked          │
│  └─ Step 4: Disable to Unlock      │
│                                     │
└─────────────────────────────────────┘
```

---

## Code Examples

### Example 1: Custom Password Validator with Retry Limit

```kotlin
class PasswordManager(private val context: Context) {
    private val prefs = context.getSharedPreferences("kiosk_prefs", Context.MODE_PRIVATE)
    private var failedAttempts = 0
    private var lockoutEndTime = 0L
    
    companion object {
        private const val MAX_ATTEMPTS = 5
        private const val LOCKOUT_DURATION_MS = 30000 // 30 seconds
    }
    
    fun isLockedOut(): Boolean {
        return System.currentTimeMillis() < lockoutEndTime
    }
    
    fun validatePassword(password: String): Boolean {
        if (isLockedOut()) {
            return false
        }
        
        if (!checkPassword(password)) {
            failedAttempts++
            if (failedAttempts >= MAX_ATTEMPTS) {
                lockoutEndTime = System.currentTimeMillis() + LOCKOUT_DURATION_MS
            }
            return false
        }
        
        failedAttempts = 0
        lockoutEndTime = 0
        return true
    }
    
    private fun checkPassword(password: String): Boolean {
        val storedHash = prefs.getString("password_hash", null) ?: return false
        val inputHash = hashPassword(password)
        return storedHash == inputHash
    }
    
    private fun hashPassword(password: String): String {
        val digest = MessageDigest.getInstance("SHA-256")
        val hash = digest.digest(password.toByteArray(Charsets.UTF_8))
        return hash.joinToString("") { "%02x".format(it) }
    }
}
```

### Example 2: Biometric Authentication (Optional)

```kotlin
// In MainActivity.kt
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat

private fun showBiometricPrompt() {
    val executor = ContextCompat.getMainExecutor(this)
    val biometricPrompt = BiometricPrompt(this, executor, object : BiometricPrompt.AuthenticationCallback() {
        override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
            super.onAuthenticationSucceeded(result)
            // User authenticated, allow kiosk mode toggle
            startKioskMode("")
        }
        
        override fun onAuthenticationFailed() {
            super.onAuthenticationFailed()
            // Authentication failed
        }
    })
    
    val promptInfo = BiometricPrompt.PromptInfo.Builder()
        .setTitle("Authenticate to toggle Kiosk Mode")
        .setNegativeButtonText("Cancel")
        .build()
    
    biometricPrompt.authenticate(promptInfo)
}
```

---

## Testing & Verification

### Pre-requisites for Testing

1. **Android Device/Emulator**:
   - Android 5.0 or higher
   - No existing Google account
   - No other Device Owner app

2. **ADB Setup**:
   ```bash
   adb devices  # List connected devices
   adb shell    # Open device shell
   ```

### Step-by-Step Testing Procedure

#### 1. Build and Install App

```bash
cd /path/to/project
flutter clean
flutter pub get
flutter build apk --debug
adb install build/app/outputs/flutter-apk/app-debug.apk
```

#### 2. Set as Device Owner

```bash
adb shell dpm set-device-owner com.example.kiosk_example/.MyDeviceAdminReceiver
```

**Expected output**:
```
Success: Device owner set to package ComponentInfo{com.example.kiosk_example/com.example.kiosk_example.MyDeviceAdminReceiver}
Active admin set to component {com.example.kiosk_example/com.example.kiosk_example.MyDeviceAdminReceiver}
```

#### 3. Verify Device Owner Status

```bash
adb shell dpm list-owners
```

**Expected output**:
```
ActiveAdmins:
  Package name: com.example.kiosk_example
  Administrator: com.example.kiosk_example/.MyDeviceAdminReceiver
```

#### 4. Test in App

1. Open app → Should show "Device Owner: YES"
2. Click "SET ADMIN PASSWORD" → Set password "admin123"
3. Click "ENABLE KIOSK MODE" → Enter password
4. Verify:
   - Navigation bar is hidden
   - Status bar is hidden
   - Cannot press back button
   - Cannot access other apps
5. Click "DISABLE KIOSK MODE" → Enter password
6. Verify:
   - System UI reappears
   - Can access other apps

### Verification Checklist

- [ ] App shows "Device Owner: YES"
- [ ] Password can be set and confirmed
- [ ] Kiosk mode enables without errors
- [ ] Navigation/status bars hide correctly
- [ ] Back button doesn't work
- [ ] Home button doesn't work
- [ ] Cannot access other apps
- [ ] Kiosk mode disables with correct password
- [ ] System UI shows after disabling
- [ ] Logcat shows no errors

### Logcat Debugging

```bash
adb logcat | grep "KioskMode"
adb logcat | grep "DeviceAdminReceiver"
```

---

## Troubleshooting

### Issue: "Device Owner: NO"

**Cause**: Device owner not set or set incorrectly

**Solution**:
```bash
adb shell dpm set-device-owner com.example.kiosk_example/.MyDeviceAdminReceiver
```

Ensure:
- Device has no Google account
- Package name matches installed app
- Receiver class path is correct

### Issue: Kiosk Mode Not Starting

**Cause**: Missing permissions or device owner not set

**Check**:
```bash
adb shell dpm list-owners
adb logcat | grep "KioskMode"
```

**Solution**:
- Verify device owner status
- Check logcat for specific error messages
- Verify `setLockTaskPackages()` is called before `startLockTask()`

### Issue: Cannot Remove Device Owner

**Cause**: Android security restriction

**Solutions**:
1. Factory reset device
2. Or add code to clear device owner:
   ```kotlin
   mDevicePolicyManager.clearDeviceOwnerApp(packageName)
   ```

### Issue: "SocketException on 127.0.0.1"

**Cause**: Missing INTERNET permission in debug mode

**Solution**: Add to `AndroidManifest.xml`:
```xml
<uses-permission android:name="android.permission.INTERNET" />
```

---

## Summary for Agent Implementation

### Key Tasks for Agent:

1. ✅ **Create `MyDeviceAdminReceiver.kt`** - Device admin receiver for Android policies
2. ✅ **Update `MainActivity.kt`** - Add method channel handlers, kiosk logic, password validation
3. ✅ **Create `kiosk_mode_service.dart`** - Flutter service for calling native methods
4. ✅ **Create `home_screen.dart`** - UI with kiosk mode button and password dialogs
5. ✅ **Update `AndroidManifest.xml`** - Add permissions, intent filters, receiver registration
6. ✅ **Create `policies.xml`** - Device admin policy configuration
7. ✅ **Build & Test** - APK build, device owner setup, functional testing

### Agent Implementation Checklist:

- [ ] Review existing kiosk example project
- [ ] Implement password hashing (SHA-256)
- [ ] Add password storage to SharedPreferences
- [ ] Create method channel with 6 methods
- [ ] Implement `startKioskMode()` with password check
- [ ] Implement `stopKioskMode()` with password check
- [ ] Add system UI hiding logic (Android 5.0+ compatible)
- [ ] Create home screen with status cards
- [ ] Add password setup dialog
- [ ] Add kiosk mode toggle dialog
- [ ] Test on device/emulator
- [ ] Verify device owner functionality

---

## References

- [Android DevicePolicyManager](https://developer.android.com/reference/android/app/admin/DevicePolicyManager)
- [Android Lock Task Mode](https://developer.android.com/work/dpm/dedicated-devices/lock-task-mode)
- [Flutter Method Channel](https://flutter.dev/docs/development/platform-integration/platform-channels)
- [Android Device Owner Guide](https://source.android.com/docs/core/OTA/device_owner)
- [Android Enterprise Documentation](https://source.android.com/docs/core/config/device-owner-setup)

---

**Document Version**: 1.0  
**Last Updated**: 2026-05-07  
**Project**: Kiosk Mode Example (Flutter + Android Native)
