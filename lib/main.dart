import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:ble_peripheral/ble_peripheral.dart';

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

  static const List<int> manufacturerIds = [0xfff1, 0xfff2, 0xfff3];
  late final List<Uint8List> manufacturerDataList = [
    Uint8List.fromList([
      0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07,
      0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07
    ]),
    Uint8List.fromList([
      0x10, 0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17,
      0x10, 0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17
    ]),
    Uint8List.fromList([
      0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07,
      0x08, 0x09, 0x10, 0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x17, 0x18, 0x19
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
      setState(() {
        _isAdvertising = false;
        _statusMessage = 'Stopped';
      });
    } else {
      try {
        _currentIndex = 0;
        await _startAdvertisingWithCurrentData();
        _alternateTimer = Timer.periodic(const Duration(seconds: 3), (_) => _switchData());
        _startElapsedTimer();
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