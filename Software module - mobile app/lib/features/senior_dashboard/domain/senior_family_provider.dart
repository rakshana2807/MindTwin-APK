import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../../providers/app_providers.dart';

class SeniorFamilyContact {
  final String id;
  final String name;
  final String relationship;
  final String phoneNumber;
  final DateTime updatedAt;

  const SeniorFamilyContact({
    required this.id,
    required this.name,
    required this.relationship,
    required this.phoneNumber,
    required this.updatedAt,
  });

  SeniorFamilyContact copyWith({
    String? name,
    String? relationship,
    String? phoneNumber,
    DateTime? updatedAt,
  }) {
    return SeniorFamilyContact(
      id: id,
      name: name ?? this.name,
      relationship: relationship ?? this.relationship,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'relationship': relationship,
        'phoneNumber': phoneNumber,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory SeniorFamilyContact.fromMap(Map<String, dynamic> map) {
    return SeniorFamilyContact(
      id: map['id']?.toString() ?? const Uuid().v4(),
      name: map['name']?.toString() ?? '',
      relationship: map['relationship']?.toString() ?? 'Family',
      phoneNumber: map['phoneNumber']?.toString() ?? '',
      updatedAt: DateTime.tryParse(map['updatedAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

final seniorFamilyContactsProvider =
    StateNotifierProvider<SeniorFamilyContactsNotifier, List<SeniorFamilyContact>>(
        (ref) {
  final userId = ref.watch(currentUserIdProvider);
  final user = ref.watch(currentUserProvider);
  return SeniorFamilyContactsNotifier(
    userId: userId,
    isDemoMode: user?.isDemoMode ?? false,
  );
});

class SeniorFamilyContactsNotifier
    extends StateNotifier<List<SeniorFamilyContact>> {
  final String userId;
  final bool isDemoMode;

  SeniorFamilyContactsNotifier({
    required this.userId,
    required this.isDemoMode,
  }) : super(const []) {
    _load();
  }

  String get _storageKey => 'senior_family_contacts_$userId';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.trim().isNotEmpty) {
        final list = jsonDecode(raw) as List<dynamic>;
        if (mounted) {
          state = list
              .whereType<Map<String, dynamic>>()
              .map(SeniorFamilyContact.fromMap)
              .toList();
        }
      }
      if (!isDemoMode && userId != 'default_user') {
        final snap = await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('family_contacts')
            .orderBy('updatedAt', descending: true)
            .get();
        if (snap.docs.isNotEmpty && mounted) {
          final remote = snap.docs
              .map((d) => SeniorFamilyContact.fromMap(d.data()))
              .toList();
          state = remote;
          await _saveLocal(remote);
        }
      }
    } catch (_) {}
  }

  Future<void> _saveLocal(List<SeniorFamilyContact> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(items.map((e) => e.toMap()).toList()),
    );
  }

  Future<void> addContact({
    required String name,
    required String relationship,
    required String phoneNumber,
  }) async {
    final c = SeniorFamilyContact(
      id: const Uuid().v4(),
      name: name.trim(),
      relationship: relationship.trim(),
      phoneNumber: phoneNumber.trim(),
      updatedAt: DateTime.now(),
    );
    final updated = [c, ...state];
    state = updated;
    await _saveLocal(updated);
    if (!isDemoMode && userId != 'default_user') {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('family_contacts')
            .doc(c.id)
            .set(c.toMap());
      } catch (_) {}
    }
  }

  Future<void> updateContact(SeniorFamilyContact contact) async {
    final next = contact.copyWith(updatedAt: DateTime.now());
    final updated =
        state.map((c) => c.id == next.id ? next : c).toList(growable: false);
    state = updated;
    await _saveLocal(updated);
    if (!isDemoMode && userId != 'default_user') {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('family_contacts')
            .doc(next.id)
            .set(next.toMap());
      } catch (_) {}
    }
  }

  Future<void> deleteContact(String id) async {
    final updated = state.where((c) => c.id != id).toList(growable: false);
    state = updated;
    await _saveLocal(updated);
    if (!isDemoMode && userId != 'default_user') {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('family_contacts')
            .doc(id)
            .delete();
      } catch (_) {}
    }
  }
}
