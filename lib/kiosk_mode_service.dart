import 'package:flutter/services.dart';

/// Service that bridges Flutter to the native Android kiosk (Lock Task) mode.
///
/// Uses a [MethodChannel] to call:
///   - [startKioskMode]  → pins the app, hides status/nav bars
///   - [stopKioskMode]   → unpins the app (only works if device owner is set)
///   - [isDeviceOwner]   → checks whether the app is the device owner
class KioskModeService {
  static const _channel = MethodChannel('kioskModeLocked');

  /// Locks the device into this app only.
  /// Requires the app to be set as Device Owner first via ADB:
  ///   adb shell dpm set-device-owner com.example.kiosk_example/.MyDeviceAdminReceiver
  static Future<void> startKioskMode() async {
    try {
      await _channel.invokeMethod('startKioskMode');
    } on PlatformException catch (e) {
      throw Exception('startKioskMode failed: ${e.message}');
    }
  }

  /// Unlocks the device from kiosk mode.
  /// Only works if the app is the Device Owner.
  static Future<void> stopKioskMode() async {
    try {
      await _channel.invokeMethod('stopKioskMode');
    } on PlatformException catch (e) {
      throw Exception('stopKioskMode failed: ${e.message}');
    }
  }

  /// Returns true if this app is currently the Android Device Owner.
  /// Use this to show/hide the admin exit button.
  static Future<bool> isDeviceOwner() async {
    try {
      final result = await _channel.invokeMethod<bool>('isDeviceOwner');
      return result ?? false;
    } on PlatformException {
      return false;
    }
  }

  /// Removes this app as Device Owner and clears its active admin status.
  /// After this call, kiosk mode can no longer be started until the app
  /// is re-provisioned as Device Owner via ADB.
  static Future<void> removeKioskAdmin() async {
    try {
      await _channel.invokeMethod('removeKioskAdmin');
    } on PlatformException catch (e) {
      throw Exception('removeKioskAdmin failed: ${e.message}');
    }
  }
}
