import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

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
      home: const BleScannerPage(),
    );
  }
}

class BleScannerPage extends StatefulWidget {
  const BleScannerPage({super.key});

  @override
  State<BleScannerPage> createState() => _BleScannerPageState();
}

class _BleScannerPageState extends State<BleScannerPage> {
  bool _isScanning = false;
  String _statusMessage = 'Ready to scan';

  bool _hybridTagFound = false;
  int? _hybridTagRssi;
  BluetoothDevice? _device;
  bool _isConnected = false;
  StreamSubscription<List<ScanResult>>? _scanSubscription;

  @override
  void dispose() {
    _scanSubscription?.cancel();
    FlutterBluePlus.stopScan();
    super.dispose();
  }

  Future<void> _startScanning() async {
    setState(() {
      _hybridTagFound = false;
      _hybridTagRssi = null;
      _isScanning = true;
      _statusMessage = 'Checking permissions...';
    });

    try {
      // Request permissions for Android
      Map<Permission, PermissionStatus> statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.locationWhenInUse,
      ].request();

      if (statuses[Permission.locationWhenInUse]?.isDenied == true) {
        setState(() {
          _statusMessage = 'Location permission required for BLE scanning';
          _isScanning = false;
        });
        return;
      }

      setState(() {
        _statusMessage = 'Scanning...';
      });

      // Check Bluetooth state
      var adapterState = await FlutterBluePlus.adapterState.first;
      if (adapterState != BluetoothAdapterState.on) {
        setState(() {
          _statusMessage = 'Bluetooth is off. Please enable it.';
          _isScanning = false;
        });
        return;
      }

      _scanSubscription = FlutterBluePlus.onScanResults.listen((results) {
        for (ScanResult result in results) {
          if (result.device.platformName.toLowerCase() == 'hybrid-t') {
            // Stop scanning once found
            _scanSubscription?.cancel();
            FlutterBluePlus.stopScan();
            setState(() {
              _hybridTagFound = true;
              _hybridTagRssi = result.rssi;
              _device = result.device;
              _isScanning = false;
              _statusMessage = 'Found! Tap to connect.';
            });
            return;
          }
        }
      });
      await FlutterBluePlus.startScan(continuousUpdates: true);
    } catch (e) {
      print('$e');
      setState(() {
        _statusMessage = 'Scan error: $e';
        _isScanning = false;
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
      _isScanning = false;
      _hybridTagFound = false;
      _hybridTagRssi = null;
      _statusMessage = 'Stopped';
    });
  }

  Future<void> _toggleScanning() async {
    if (_isScanning) {
      _stopScanning();
    } else {
      await _startScanning();
    }
  }

  static const String _serviceUuid1 = '12341234-1234-5678-1234-56789abcdef0';
  static const String _serviceUuid2 = '12341236-1234-5678-1234-56789abcdef0';

  Future<void> _connect() async {
    if (_device == null) return;

    setState(() {
      _statusMessage = 'Connecting...';
    });

    try {
      await _device!.connect(
        timeout: const Duration(seconds: 30),
        mtu: null,  // Don't request MTU automatically
      );

      setState(() {
        _statusMessage = 'Connected! Discovering services...';
      });

      List<BluetoothService> services = await _device!.discoverServices();

      // Find both services
      BluetoothService? service1;
      BluetoothService? service2;
      for (var service in services) {
        String uuid = service.uuid.toString().toLowerCase();
        if (uuid == _serviceUuid1) service1 = service;
        if (uuid == _serviceUuid2) service2 = service;
      }

      if (service1 == null || service2 == null) {
        setState(() {
          _statusMessage = 'Services not found';
        });
        await _device!.disconnect();
        return;
      }

      // Find writable characteristics
      BluetoothCharacteristic? writeChar1;
      BluetoothCharacteristic? writeChar2;
      for (var char in service1.characteristics) {
        if (char.properties.write || char.properties.writeWithoutResponse) {
          writeChar1 = char;
          break;
        }
      }
      for (var char in service2.characteristics) {
        if (char.properties.write || char.properties.writeWithoutResponse) {
          writeChar2 = char;
          break;
        }
      }

      if (writeChar1 == null || writeChar2 == null) {
        setState(() {
          _statusMessage = 'Writable characteristics not found';
        });
        await _device!.disconnect();
        return;
      }

      // Write 28 bytes to service1 in 2 chunks (max 20 bytes per write)
      List<int> data1 = List.generate(28, (i) => i + 1); // 1, 2, 3, ... 28
      await writeChar1.write(data1.sublist(0, 20));
      await writeChar1.write(data1.sublist(20, 28));

      // Write 20 bytes to service2
      List<int> data2 = List.generate(20, (i) => i + 1); // 1, 2, 3, ... 20
      await writeChar2.write(data2);

      setState(() {
        _isConnected = true;
        _statusMessage = 'Connected & data written!';
      });
    } catch (e) {
      setState(() {
        _statusMessage = 'Error: $e';
      });
    }
  }

  Future<void> _disconnect() async {
    if (_device == null) return;

    try {
      await _device!.disconnect();
    } catch (_) {}

    setState(() {
      _isConnected = false;
      _statusMessage = 'Disconnected';
    });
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
              _isConnected
                  ? Icons.bluetooth_connected
                  : _isScanning
                      ? Icons.bluetooth_searching
                      : Icons.bluetooth,
              size: 80,
              color: _isConnected
                  ? Colors.green
                  : _isScanning
                      ? Colors.blue
                      : Colors.grey,
            ),
            const SizedBox(height: 24),
            Text(
              _statusMessage,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            Card(
              color: _isConnected
                  ? Colors.green.shade100
                  : _hybridTagFound
                      ? Colors.green.shade50
                      : null,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    Icon(
                      _isConnected
                          ? Icons.link
                          : _hybridTagFound
                              ? Icons.check_circle
                              : Icons.search,
                      color: _hybridTagFound || _isConnected ? Colors.green : Colors.grey,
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
                            _isConnected
                                ? 'Connected'
                                : _hybridTagFound
                                    ? 'Found (RSSI: $_hybridTagRssi dBm)'
                                    : _isScanning
                                        ? 'Scanning...'
                                        : 'Not scanning',
                            style: TextStyle(
                              color: _hybridTagFound || _isConnected ? Colors.green : Colors.grey,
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
            if (!_hybridTagFound)
              ElevatedButton.icon(
                onPressed: _toggleScanning,
                icon: Icon(_isScanning ? Icons.stop : Icons.play_arrow),
                label: Text(_isScanning ? 'Stop Scanning' : 'Start Scanning'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            if (_hybridTagFound)
              ElevatedButton.icon(
                onPressed: _isConnected ? _disconnect : _connect,
                icon: Icon(_isConnected ? Icons.link_off : Icons.link),
                label: Text(_isConnected ? 'Disconnect' : 'Connect'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: _isConnected ? Colors.red.shade100 : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
