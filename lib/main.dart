import 'package:flutter/material.dart';
import 'kiosk_mode_service.dart';

void main() {
  runApp(const KioskApp());
}

class KioskApp extends StatelessWidget {
  const KioskApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kiosk Mode Example',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1A237E)),
        useMaterial3: true,
      ),
      home: const KioskHomePage(),
    );
  }
}

class KioskHomePage extends StatefulWidget {
  const KioskHomePage({super.key});

  @override
  State<KioskHomePage> createState() => _KioskHomePageState();
}

class _KioskHomePageState extends State<KioskHomePage> {
  bool _isKioskActive = false;
  bool _isDeviceOwner = false;
  String _statusMessage = 'Kiosk mode is OFF';

  @override
  void initState() {
    super.initState();
    _checkDeviceOwner();
  }

  Future<void> _checkDeviceOwner() async {
    final owner = await KioskModeService.isDeviceOwner();
    setState(() {
      _isDeviceOwner = owner;
      if (!owner) {
        _statusMessage =
            '⚠️ Not Device Owner.\nRun the ADB command below first.';
      }
    });
  }

  Future<void> _startKiosk() async {
    try {
      await KioskModeService.startKioskMode();
      setState(() {
        _isKioskActive = true;
        _statusMessage = '🔒 Kiosk mode is ACTIVE\nStatus bar & nav hidden.';
      });
    } catch (e) {
      _showSnack('Error: $e');
    }
  }

  Future<void> _stopKiosk() async {
    try {
      await KioskModeService.stopKioskMode();
      setState(() {
        _isKioskActive = false;
        _statusMessage = '🔓 Kiosk mode is OFF';
      });
    } catch (e) {
      _showSnack('Error: $e');
    }
  }

  Future<void> _removeKioskAdmin() async {
    try {
      await KioskModeService.removeKioskAdmin();
      setState(() {
        _isDeviceOwner = false;
        _isKioskActive = false;
        _statusMessage = '⚠️ Device Owner cleared. Kiosk disabled.';
      });
      _showSnack('Device Owner removed successfully');
    } catch (e) {
      _showSnack('Error removing Device Owner: $e');
    }
  }

  Future<void> _confirmAndRemoveAdmin() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Device Owner'),
        content: const Text(
            'This will clear the app as Device Owner and remove admin privileges.\n\nYou will need to re-provision the app via ADB to re-enable kiosk mode. Continue?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child:
                const Text('Remove', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _removeKioskAdmin();
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1B2A),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Header ──────────────────────────────────────
              const SizedBox(height: 32),
              Icon(
                _isKioskActive ? Icons.lock : Icons.lock_open,
                size: 72,
                color: _isKioskActive ? Colors.redAccent : Colors.greenAccent,
              ),
              const SizedBox(height: 16),
              Text(
                'Flutter Kiosk Mode',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),

              // ── Status Card ─────────────────────────────────
              Container(
                margin: const EdgeInsets.symmetric(vertical: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _isKioskActive
                      ? Colors.red.withOpacity(0.15)
                      : Colors.green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color:
                        _isKioskActive ? Colors.redAccent : Colors.greenAccent,
                    width: 1.5,
                  ),
                ),
                child: Text(
                  _statusMessage,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 15,
                    height: 1.5,
                  ),
                ),
              ),

              // ── Device Owner Badge ──────────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _isDeviceOwner ? Icons.verified : Icons.warning_amber,
                    size: 16,
                    color: _isDeviceOwner
                        ? Colors.greenAccent
                        : Colors.orangeAccent,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _isDeviceOwner
                        ? 'Device Owner ✓'
                        : 'Not Device Owner — ADB setup required',
                    style: TextStyle(
                      color: _isDeviceOwner
                          ? Colors.greenAccent
                          : Colors.orangeAccent,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),

              const Spacer(),

              // ── Action Buttons ──────────────────────────────
              ElevatedButton.icon(
                onPressed:
                    _isKioskActive || !_isDeviceOwner ? null : _startKiosk,
                icon: const Icon(Icons.lock),
                label: const Text('START KIOSK MODE'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.greenAccent,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: !_isKioskActive ? null : _stopKiosk,
                icon: const Icon(Icons.lock_open),
                label: const Text('STOP KIOSK MODE'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),

              const SizedBox(height: 12),
              if (_isDeviceOwner) ...[
                ElevatedButton.icon(
                  onPressed: _confirmAndRemoveAdmin,
                  icon: const Icon(Icons.admin_panel_settings),
                  label: const Text('REMOVE DEVICE OWNER'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black54,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // ── ADB Command Helper ──────────────────────────
              if (!_isDeviceOwner) ...[
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Run this ADB command once:',
                        style: TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                      const SizedBox(height: 6),
                      const SelectableText(
                        'adb shell dpm set-device-owner '
                        'com.example.kiosk_example/.MyDeviceAdminReceiver',
                        style: TextStyle(
                          color: Colors.cyanAccent,
                          fontSize: 11,
                          fontFamily: 'monospace',
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _checkDeviceOwner,
                        child: const Text(
                          'Re-check Device Owner status',
                          style: TextStyle(color: Colors.white38, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
