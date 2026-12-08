import '../features/activities/domain/cloud_drawing_model.dart';
import '../features/activities/domain/journal_entry_model.dart';
import '../features/activities/domain/reframe_entry_model.dart';
import '../services/firebase/firestore_service.dart';

/// User-isolated offline-first repository for Journals, Reframes, and Cloud Drawings.
class ReflectionRepository {
  Future<List<JournalEntry>> getJournals(String uid) async {
    if (uid.trim().isEmpty) return const [];
    final raw = await FirestoreService.getJournalEntries(uid);
    return raw.map(JournalEntry.fromMap).toList();
  }

  Future<JournalEntry> saveJournal(String uid, JournalEntry entry) async {
    final scoped = entry.copyWith(
      userId: uid,
      updatedAt: DateTime.now(),
    );
    await FirestoreService.saveJournalEntry(uid, scoped.toMap());
    return scoped;
  }

  Future<void> deleteJournal(String uid, String journalId) async {
    if (uid.trim().isEmpty || journalId.trim().isEmpty) return;
    await FirestoreService.deleteJournalEntry(uid, journalId);
  }

  Future<List<ReframeEntry>> getReframes(String uid) async {
    if (uid.trim().isEmpty) return const [];
    final raw = await FirestoreService.getReframeEntries(uid);
    return raw.map(ReframeEntry.fromMap).toList();
  }

  Future<ReframeEntry> saveReframe(String uid, ReframeEntry entry) async {
    final scoped = entry.copyWith(
      userId: uid,
      updatedAt: DateTime.now(),
    );
    await FirestoreService.saveReframeEntry(uid, scoped.toMap());
    return scoped;
  }

  Future<void> deleteReframe(String uid, String reframeId) async {
    if (uid.trim().isEmpty || reframeId.trim().isEmpty) return;
    await FirestoreService.deleteReframeEntry(uid, reframeId);
  }

  Future<List<CloudDrawingEntry>> getCloudDrawings(String uid) async {
    if (uid.trim().isEmpty) return const [];
    final raw = await FirestoreService.getCloudDrawings(uid);
    return raw.map(CloudDrawingEntry.fromMap).toList();
  }

  Future<CloudDrawingEntry> saveCloudDrawing(
    String uid,
    CloudDrawingEntry drawing,
  ) async {
    final scoped = drawing.copyWith(
      userId: uid,
      updatedAt: DateTime.now(),
    );
    await FirestoreService.saveCloudDrawing(uid, scoped.toMap());
    return scoped;
  }

  Future<void> deleteCloudDrawing(String uid, String drawingId) async {
    if (uid.trim().isEmpty || drawingId.trim().isEmpty) return;
    await FirestoreService.deleteCloudDrawing(uid, drawingId);
  }
}
