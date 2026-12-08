import 'api_client.dart';
import '../../features/digital_twin/domain/digital_twin_model.dart';
import '../../features/wearable/domain/sensor_data_model.dart';

class FastApiDigitalTwinService {
  final ApiClient _apiClient;

  FastApiDigitalTwinService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  /// Queries FastAPI's live GET /health route and returns null when offline.
  Future<Map<String, dynamic>?> checkBackendHealth() async {
    try {
      final res = await _apiClient.checkHealth();
      final isHealthy = res['status'] == 'healthy' || res['backend'] == 'active';
      return isHealthy ? res : null;
    } catch (_) {
      return null;
    }
  }

  Future<DigitalTwinModel> getTwinProfile(String userId) async {
    final health = await checkBackendHealth();
    if (health != null) {
      final aiModel = health['ai_model']?.toString() ?? 'FastAPI Active';
      return DigitalTwinModel.demoModel(userId).copyWith(
        isBackendConnected: true,
        isDemo: true,
        syncStatus: 'FastAPI Healthy ($aiModel)',
        lastSyncTime: DateTime.now(),
      );
    }

    // Graceful fallback when FastAPI host is unreachable
    return DigitalTwinModel.demoModel(userId).copyWith(
      isBackendConnected: false,
      isDemo: true,
      syncStatus: 'Offline Baseline',
    );
  }

  Future<Map<String, dynamic>> getTwinTrends(String userId) async {
    final health = await checkBackendHealth();
    return {
      'restingHr': [68, 70, 72, 69, 71, 68, 70],
      'edaTrend': [3.8, 4.1, 3.9, 4.3, 3.6, 3.5, 3.4],
      'activityDailySteps': [6400, 7100, 5800, 8200, 7400, 6900, 8100],
      'connected': health != null,
      if (health != null) 'ai_model': health['ai_model'],
    };
  }

  /// Note: The current FastAPI backend (backend/main.py) serves /health and
  /// /api/chat without a telemetry ingestion route yet; returns false without
  /// issuing 404 requests until a telemetry endpoint is added server-side.
  Future<bool> updateTwinWithTelemetry(String userId, SensorData data) async {
    return false;
  }
}
