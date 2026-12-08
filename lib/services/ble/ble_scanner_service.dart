import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'ble_protocol_handler.dart';
import '../../core/errors/failures.dart';
import '../../features/wearable/domain/ble_device_model.dart';
import '../../features/wearable/domain/sensor_data_model.dart';

class BleScannerService {
  final BleProtocolHandler _protocolHandler;
  BluetoothDevice? _connectedDevice;
  StreamSubscription? _scanSubscription;
  StreamSubscription? _telemetrySubscription;
  StreamSubscription? _deviceConnectionSubscription;
  Timer? _demoTimer;

  final _deviceListController = StreamController<List<BleDeviceInfo>>.broadcast();
  Stream<List<BleDeviceInfo>> get deviceListStream => _deviceListController.stream;

  final _telemetryController = StreamController<SensorData>.broadcast();
  Stream<SensorData> get telemetryStream => _telemetryController.stream;

  final _connectionStateController = StreamController<bool>.broadcast();
  Stream<bool> get connectionStateStream => _connectionStateController.stream;

  bool _isConnected = false;
  bool get isConnected => _isConnected;

  bool _isDemoActive = false;
  bool get isDemoActive => _isDemoActive;

  BleScannerService({BleProtocolHandler? protocolHandler})
      : _protocolHandler = protocolHandler ?? BleProtocolHandler();

  Future<bool> requestPermissions() async {
    if (kIsWeb) return true;

    try {
      final statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.locationWhenInUse,
      ].request();

      final allGranted = statuses.values.every(
        (status) => status.isGranted || status.isLimited,
      );
      return allGranted;
    } catch (_) {
      return false;
    }
  }

  Future<void> startScan({
    int timeoutSeconds = 12,
    bool includeDemoDevice = false,
  }) async {
    await requestPermissions();

    final List<BleDeviceInfo> discovered = [];

    // Only include Demo ESP32 device when Demo Mode is explicitly enabled
    if (includeDemoDevice) {
      discovered.add(
        const BleDeviceInfo(
          id: 'DEMO:ESP32:MINDTWIN:01',
          name: 'MindTwin ESP32 Band (Demo)',
          rssi: -52,
        ),
      );
    }
    _deviceListController.add(List.from(discovered));

    try {
      await FlutterBluePlus.startScan(
        timeout: Duration(seconds: timeoutSeconds),
      );

      _scanSubscription?.cancel();
      _scanSubscription = FlutterBluePlus.scanResults.listen((results) async {
        final prefix = await _protocolHandler.getDeviceNamePrefix();
        for (final r in results) {
          final deviceName = r.advertisementData.advName.isNotEmpty
              ? r.advertisementData.advName
              : r.device.platformName;

          if (deviceName.toLowerCase().contains(prefix.toLowerCase()) ||
              deviceName.toLowerCase().contains('mindtwin') ||
              deviceName.toLowerCase().contains('esp32')) {
            final exists = discovered.any((d) => d.id == r.device.remoteId.str);
            if (!exists) {
              discovered.add(
                BleDeviceInfo(
                  id: r.device.remoteId.str,
                  name: deviceName.isNotEmpty ? deviceName : 'ESP32 Device',
                  rssi: r.rssi,
                ),
              );
              _deviceListController.add(List.from(discovered));
            }
          }
        }
      });
    } catch (e) {
      debugPrint('BLE Scan notice: $e');
      _deviceListController.add(List.from(discovered));
      if (!includeDemoDevice) {
        throw const BleFailure(
          message:
              'Bluetooth hardware unavailable or turned off. Enable Bluetooth to scan for ESP32 devices.',
        );
      }
    }
  }

  Future<void> stopScan() async {
    try {
      await FlutterBluePlus.stopScan();
      _scanSubscription?.cancel();
    } catch (_) {}
  }

  Future<void> connect(BleDeviceInfo device) async {
    await stopScan();
    _demoTimer?.cancel();
    _telemetrySubscription?.cancel();
    _deviceConnectionSubscription?.cancel();

    if (_connectedDevice != null) {
      try {
        await _connectedDevice!.disconnect();
      } catch (_) {}
      _connectedDevice = null;
    }

    if (device.id.startsWith('DEMO:')) {
      _isDemoActive = true;
      _isConnected = true;
      _connectionStateController.add(true);
      _startDemoTelemetry();
      return;
    }

    try {
      final bleDevice = BluetoothDevice.fromId(device.id);
      _connectedDevice = bleDevice;

      await bleDevice.connect(
        timeout: const Duration(seconds: 15),
        autoConnect: false,
      );

      _isConnected = true;
      _isDemoActive = false;
      _connectionStateController.add(true);

      final services = await bleDevice.discoverServices();
      final targetServiceUuid = await _protocolHandler.getServiceUuid();
      final targetCharUuid = await _protocolHandler.getCharacteristicUuid();

      for (final s in services) {
        if (s.uuid.str.toLowerCase() == targetServiceUuid.toLowerCase()) {
          for (final c in s.characteristics) {
            if (c.uuid.str.toLowerCase() == targetCharUuid.toLowerCase()) {
              await c.setNotifyValue(true);
              _telemetrySubscription?.cancel();
              _telemetrySubscription = c.onValueReceived.listen((bytes) {
                final reading = _protocolHandler.parsePacket(bytes);
                _telemetryController.add(reading);
              });
            }
          }
        }
      }

      _deviceConnectionSubscription?.cancel();
      _deviceConnectionSubscription = bleDevice.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected) {
          _telemetrySubscription?.cancel();
          _isConnected = false;
          _isDemoActive = false;
          _connectedDevice = null;
          _connectionStateController.add(false);
        }
      });
    } catch (e) {
      _isConnected = false;
      _connectionStateController.add(false);
      throw BleFailure(message: 'Failed to connect to BLE device: $e');
    }
  }

  void _startDemoTelemetry() {
    _demoTimer?.cancel();
    final random = Random();
    int stepCounter = 4280;

    _demoTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (!_isConnected || !_isDemoActive) {
        timer.cancel();
        return;
      }
      stepCounter += random.nextInt(6);
      final simulated = SensorData(
        heartRate: 70.0 + random.nextInt(8),
        spo2: 97.8 + (random.nextDouble() * 1.5),
        eda: 3.2 + (random.nextDouble() * 0.9),
        activity: random.nextBool() ? 'Resting / Calm' : 'Light Activity',
        steps: stepCounter,
        skinTemperature: 34.2 + (random.nextDouble() * 0.6),
        batteryPercent: 88,
        timestamp: DateTime.now(),
        isSimulated: true, // MUST clearly state demo
      );
      _telemetryController.add(simulated);
    });
  }

  Future<void> disconnect() async {
    _demoTimer?.cancel();
    _telemetrySubscription?.cancel();
    _deviceConnectionSubscription?.cancel();

    if (_connectedDevice != null) {
      try {
        await _connectedDevice!.disconnect();
      } catch (_) {}
      _connectedDevice = null;
    }

    _isConnected = false;
    _isDemoActive = false;
    _connectionStateController.add(false);
  }

  void dispose() {
    _demoTimer?.cancel();
    _scanSubscription?.cancel();
    _telemetrySubscription?.cancel();
    _deviceConnectionSubscription?.cancel();
    _deviceListController.close();
    _telemetryController.close();
    _connectionStateController.close();
  }
}

