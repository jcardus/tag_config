import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:ble_peripheral/ble_peripheral.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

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
  bool _isAdvertising = false;
  String _statusMessage = 'Initializing...';
  int _currentIndex = 0;
  Timer? _alternateTimer;
  Timer? _elapsedTimer;
  int _elapsedSeconds = 0;

  bool _hybridTagFound = false;
  int? _hybridTagRssi;
  StreamSubscription<List<ScanResult>>? _scanSubscription;

  static const List<int> manufacturerIds = [0xfff1, 0xfff2, 0xfff3];
  late final List<Uint8List> manufacturerDataList = [
    Uint8List.fromList([
      0x58, 0xf4, 0xbd, 0x44, 0x90, 0x6d, 0x1a, 0x43,
      0xcb, 0xbc, 0xcb, 0xc5, 0x06, 0x1b, 0xca, 0x92,
      0x87, 0xcc, 0x69, 0xb9
    ]),
    Uint8List.fromList([
      0x1d, 0xb1, 0xd8, 0x8f, 0xcc, 0xb0, 0x52, 0xce
    ]),
    Uint8List.fromList([
      0x34, 0xaa, 0xaf, 0xfb, 0x11, 0xe8, 0xbf, 0x85,
      0x46, 0x30, 0xbd, 0x2c, 0xe5, 0x6f, 0xa6, 0xb0,
      0x66, 0x03, 0xb2, 0x0b
    ]),
  ];

  int get _currentManufacturerId => manufacturerIds[_currentIndex];
  Uint8List get _currentData => manufacturerDataList[_currentIndex];

  @override
  void initState() {
    super.initState();
    _initBle();
  }

  @override
  void dispose() {
    _alternateTimer?.cancel();
    _elapsedTimer?.cancel();
    _scanSubscription?.cancel();
    FlutterBluePlus.stopScan();
    super.dispose();
  }

  void _startElapsedTimer() {
    _elapsedSeconds = 0;
    _elapsedTimer?.cancel();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        _elapsedSeconds++;
        _statusMessage = 'Advertising data ${_currentIndex + 1} (${_elapsedSeconds}s)';
      });
    });
  }

  Future<void> _initBle() async {
    await BlePeripheral.initialize();
    BlePeripheral.setAdvertisingStatusUpdateCallback((bool advertising, String? error) {
      if (error != null) {
        setState(() {
          _statusMessage = 'Error: $error';
        });
      }
    });
    setState(() {
      _statusMessage = 'Ready to advertise';
    });
  }

  Future<void> _startAdvertisingWithCurrentData() async {
    await BlePeripheral.startAdvertising(
      services: [],
      manufacturerData: ManufacturerData(
        manufacturerId: _currentManufacturerId,
        data: _currentData,
      ),
    );
  }

  Future<void> _startScanning() async {
    _hybridTagFound = false;
    _hybridTagRssi = null;
    try {
      _scanSubscription = FlutterBluePlus.onScanResults.listen((results) {
        for (ScanResult result in results) {
          if (result.device.platformName == 'HYBRID-TAG') {
            setState(() {
              _hybridTagFound = true;
              _hybridTagRssi = result.rssi;
            });
          } else {
            print(result.device.advName);
          }
        }
      });
      await FlutterBluePlus.startScan(continuousUpdates: true);
    } catch (e) {
      setState(() {
        _statusMessage = 'Scan error: $e';
      });
    }
  }

  void _stopScanning() {
    _scanSubscription?.cancel();
    _scanSubscription = null;
    try {
      FlutterBluePlus.stopScan();
    } catch (_) {}
    setState(() {
      _hybridTagFound = false;
      _hybridTagRssi = null;
    });
  }

  Future<void> _switchData() async {
    await BlePeripheral.stopAdvertising();
    _currentIndex = (_currentIndex + 1) % manufacturerIds.length;
    await _startAdvertisingWithCurrentData();
    _startElapsedTimer();
  }

  Future<void> _toggleAdvertising() async {
    if (_isAdvertising) {
      _alternateTimer?.cancel();
      _alternateTimer = null;
      _elapsedTimer?.cancel();
      _elapsedTimer = null;
      await BlePeripheral.stopAdvertising();
      _stopScanning();
      setState(() {
        _isAdvertising = false;
        _statusMessage = 'Stopped';
      });
    } else {
      try {
        _currentIndex = 0;
        await _startAdvertisingWithCurrentData();
        _alternateTimer = Timer.periodic(const Duration(seconds: 2), (_) => _switchData());
        _startElapsedTimer();
        _startScanning();
        setState(() {
          _isAdvertising = true;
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
                    Text('Company ID: 0x${_currentManufacturerId.toRadixString(16).toUpperCase()}'),
                    const SizedBox(height: 4),
                    Text('Payload: ${_formatBytes(_currentData)}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              color: _hybridTagFound ? Colors.green.shade50 : null,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    Icon(
                      _hybridTagFound ? Icons.check_circle : Icons.search,
                      color: _hybridTagFound ? Colors.green : Colors.grey,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'HYBRID-TAG',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            _hybridTagFound
                                ? 'Found (RSSI: $_hybridTagRssi dBm)'
                                : _isAdvertising ? 'Scanning...' : 'Not scanning',
                            style: TextStyle(
                              color: _hybridTagFound ? Colors.green : Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: _toggleAdvertising,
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
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase()).join('');
  }
}