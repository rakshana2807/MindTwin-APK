import '../features/mood_tracking/domain/mood_entry_model.dart';
import '../services/firebase/firestore_service.dart';

class MoodRepository {
  Future<void> saveMood(String userId, MoodEntry entry) =>
      FirestoreService.saveMoodEntry(userId, entry);

  Future<List<MoodEntry>> getMoods(String userId) =>
      FirestoreService.getMoodEntries(userId);

  Future<void> deleteMood(String userId, String entryId) =>
      FirestoreService.deleteMoodEntry(userId, entryId);
}

