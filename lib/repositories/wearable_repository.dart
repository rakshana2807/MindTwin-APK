import '../features/wearable/domain/ble_device_model.dart';
import '../features/wearable/domain/sensor_data_model.dart';
import '../services/ble/ble_protocol_handler.dart';
import '../services/ble/ble_scanner_service.dart';
import '../services/firebase/firestore_service.dart';

class WearableRepository {
  final BleScannerService _bleService;
  final BleProtocolHandler _protocolHandler;

  WearableRepository({
    BleScannerService? bleService,
    BleProtocolHandler? protocolHandler,
  })  : _bleService = bleService ?? BleScannerService(),
        _protocolHandler = protocolHandler ?? BleProtocolHandler();

  Stream<List<BleDeviceInfo>> get discoveredDevices =>
      _bleService.deviceListStream;

  Stream<SensorData> get telemetryStream => _bleService.telemetryStream;

  Stream<bool> get connectionStateStream => _bleService.connectionStateStream;

  bool get isConnected => _bleService.isConnected;
  bool get isDemoActive => _bleService.isDemoActive;

  Future<void> startScan({bool includeDemoDevice = false}) =>
      _bleService.startScan(includeDemoDevice: includeDemoDevice);
  Future<void> stopScan() => _bleService.stopScan();
  Future<void> connect(BleDeviceInfo device) => _bleService.connect(device);
  Future<void> disconnect() => _bleService.disconnect();

  Future<void> saveReading(String userId, SensorData reading) =>
      FirestoreService.saveSensorReading(userId, reading);

  Future<List<SensorData>> getRecentReadings(String userId) =>
      FirestoreService.getRecentSensorReadings(userId);

  Future<void> saveDeviceConnection(
    String userId, {
    required BleDeviceInfo device,
    required bool connected,
  }) =>
      FirestoreService.saveDeviceConnection(
        userId,
        deviceId: device.id,
        deviceName: device.name,
        rssi: device.rssi,
        connected: connected,
      );

  Future<List<Map<String, dynamic>>> getDeviceConnections(String userId) =>
      FirestoreService.getDeviceConnections(userId);

  Future<String> getServiceUuid() => _protocolHandler.getServiceUuid();
  Future<void> setServiceUuid(String uuid) => _protocolHandler.setServiceUuid(uuid);

  Future<String> getCharacteristicUuid() => _protocolHandler.getCharacteristicUuid();
  Future<void> setCharacteristicUuid(String uuid) =>
      _protocolHandler.setCharacteristicUuid(uuid);

  Future<String> getDeviceNamePrefix() => _protocolHandler.getDeviceNamePrefix();
  Future<void> setDeviceNamePrefix(String prefix) =>
      _protocolHandler.setDeviceNamePrefix(prefix);
}
