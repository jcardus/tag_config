import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_ble_peripheral/flutter_ble_peripheral.dart';

void main() {
  runApp(const TagConfigApp());
}

class TagConfigApp extends StatelessWidget {
  const TagConfigApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tag Config',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const BleAdvertiserPage(),
    );
  }
}

class BleAdvertiserPage extends StatefulWidget {
  const BleAdvertiserPage({super.key});

  @override
  State<BleAdvertiserPage> createState() => _BleAdvertiserPageState();
}

class _BleAdvertiserPageState extends State<BleAdvertiserPage> {
  final FlutterBlePeripheral _blePeripheral = FlutterBlePeripheral();
  bool _isAdvertising = false;
  bool _isSupported = false;
  String _statusMessage = 'Initializing...';

  // Placeholder manufacturer data - customize these values
  // Company ID: 0xFFFF (reserved for testing)
  // Payload: example bytes
  static const int manufacturerId = 0x1234;
  final Uint8List manufacturerData = Uint8List.fromList([
    0x01, 0x02, 0x03, 0x04, // Your custom payload bytes here
    0x05, 0x06, 0x07, 0x08,
  ]);

  @override
  void initState() {
    super.initState();
    _initBle();
  }

  Future<void> _initBle() async {
    final supported = await _blePeripheral.isSupported;
    setState(() {
      _isSupported = supported;
      _statusMessage = supported
          ? 'Ready to advertise'
          : 'BLE peripheral not supported';
    });
  }

  Future<void> _toggleAdvertising() async {
    if (_isAdvertising) {
      await _blePeripheral.stop();
      setState(() {
        _isAdvertising = false;
        _statusMessage = 'Stopped';
      });
    } else {
      final advertiseData = AdvertiseData(
        manufacturerId: manufacturerId,
        manufacturerData: manufacturerData,
      );

      final advertiseSettings = AdvertiseSettings(
        advertiseMode: AdvertiseMode.advertiseModeBalanced,
        txPowerLevel: AdvertiseTxPower.advertiseTxPowerMedium,
        connectable: false,
        timeout: 0,
      );

      try {
        await _blePeripheral.start(
          advertiseData: advertiseData,
          advertiseSettings: advertiseSettings,
        );
        setState(() {
          _isAdvertising = true;
          _statusMessage = 'Advertising...';
        });
      } catch (e) {
        setState(() {
          _statusMessage = 'Error: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: const Text('Tag Config'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              _isAdvertising ? Icons.bluetooth_connected : Icons.bluetooth,
              size: 80,
              color: _isAdvertising ? Colors.blue : Colors.grey,
            ),
            const SizedBox(height: 24),
            Text(
              _statusMessage,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Manufacturer Data',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text('Company ID: 0x${manufacturerId.toRadixString(16).toUpperCase()}'),
                    const SizedBox(height: 4),
                    Text('Payload: ${_formatBytes(manufacturerData)}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: _isSupported ? _toggleAdvertising : null,
              icon: Icon(_isAdvertising ? Icons.stop : Icons.play_arrow),
              label: Text(_isAdvertising ? 'Stop Advertising' : 'Start Advertising'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatBytes(Uint8List bytes) {
    return bytes.map((b) => '0x${b.toRadixString(16).padLeft(2, '0').toUpperCase()}').join(' ');
  }
}
