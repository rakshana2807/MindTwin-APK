import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../../features/wearable/domain/sensor_data_model.dart';

class BleProtocolHandler {
  Future<String> getServiceUuid() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(AppConstants.keyBleServiceUuid) ??
        AppConstants.defaultBleServiceUuid;
  }

  Future<void> setServiceUuid(String uuid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.keyBleServiceUuid, uuid);
  }

  Future<String> getCharacteristicUuid() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(AppConstants.keyBleCharUuid) ??
        AppConstants.defaultBleCharacteristicUuid;
  }

  Future<void> setCharacteristicUuid(String uuid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.keyBleCharUuid, uuid);
  }

  Future<String> getDeviceNamePrefix() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(AppConstants.keyBlePrefix) ??
        AppConstants.defaultDeviceNamePrefix;
  }

  Future<void> setDeviceNamePrefix(String prefix) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.keyBlePrefix, prefix);
  }

  /// Parses bytes received from characteristic notify
  SensorData parsePacket(List<int> bytes) {
    if (bytes.isEmpty) {
      return SensorData(timestamp: DateTime.now(), isSimulated: false);
    }

    try {
      final text = String.fromCharCodes(bytes);
      return SensorData.fromBlePayload(text);
    } catch (_) {
      return SensorData(timestamp: DateTime.now(), isSimulated: false);
    }
  }
}

