import '../features/activities/domain/activity_models.dart';
import '../features/digital_twin/domain/digital_twin_model.dart';
import '../services/firebase/firestore_service.dart';

class ActivityRepository {
  Future<List<ActivityCompletionRecord>> getRecentCompletions(String userId) async {
    final list = await FirestoreService.getActivityCompletions(userId);
    return list.map((m) => ActivityCompletionRecord.fromMap(m)).toList();
  }

  Future<void> logActivityCompletion(
    String userId,
    ActivityCompletionRecord record,
  ) async {
    await FirestoreService.saveActivityCompletion(userId, record.toMap());
  }

  Future<void> clearActivityHistory(String userId) async {
    await FirestoreService.clearActivityCompletions(userId);
  }

  List<ActivityItem> getRecommendedActivities(
    DigitalTwinModel? twin,
    List<ActivityCompletionRecord> history,
  ) {
    final moodState = twin?.currentEmotionalState.toLowerCase() ?? '';
    final stressLevel = twin?.stressLevel ?? 0.3;

    List<ActivityItem> prioritized;
    if (stressLevel > 0.6 ||
        moodState.contains('stress') ||
        moodState.contains('anxious') ||
        moodState.contains('low')) {
      prioritized = [
        resolveCatalogActivityById('calm-flow'),
        resolveCatalogActivityById('focus-meditation'),
        resolveCatalogActivityById('mindful-bubble-pop'),
        resolveCatalogActivityById('cloud-drawing'),
      ];
    } else if (moodState.contains('sad') || moodState.contains('tired')) {
      prioritized = [
        resolveCatalogActivityById('reflective-journaling'),
        resolveCatalogActivityById('constructive-reframe'),
        resolveCatalogActivityById('calm-flow'),
        resolveCatalogActivityById('focus-meditation'),
      ];
    } else {
      prioritized = [
        resolveCatalogActivityById('focus-meditation'),
        resolveCatalogActivityById('memory-match'),
        resolveCatalogActivityById('pattern-puzzle'),
        resolveCatalogActivityById('calm-flow'),
      ];
    }

    // Rotate items completed within the last 3 hours behind fresh suggestions
    final recentCutoff = DateTime.now().subtract(const Duration(hours: 3));
    final recentlyDoneIds = history
        .where((r) => r.completedAt.isAfter(recentCutoff))
        .map((r) => r.activityId)
        .toSet();
    final fresh =
        prioritized.where((a) => !recentlyDoneIds.contains(a.id)).toList();
    final done =
        prioritized.where((a) => recentlyDoneIds.contains(a.id)).toList();
    return [...fresh, ...done];
  }
}

