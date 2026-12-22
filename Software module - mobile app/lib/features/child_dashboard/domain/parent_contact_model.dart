import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../../providers/app_providers.dart';

class ParentContact {
  final String id;
  final String name;
  final String relationship;
  final String phoneNumber;
  final DateTime updatedAt;

  const ParentContact({
    required this.id,
    required this.name,
    required this.relationship,
    required this.phoneNumber,
    required this.updatedAt,
  });

  ParentContact copyWith({
    String? name,
    String? relationship,
    String? phoneNumber,
    DateTime? updatedAt,
  }) {
    return ParentContact(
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

  factory ParentContact.fromMap(Map<String, dynamic> map) {
    return ParentContact(
      id: map['id']?.toString() ?? const Uuid().v4(),
      name: map['name']?.toString() ?? '',
      relationship: map['relationship']?.toString() ?? 'Parent',
      phoneNumber: map['phoneNumber']?.toString() ?? '',
      updatedAt: DateTime.tryParse(map['updatedAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

final parentContactsProvider =
    StateNotifierProvider<ParentContactsNotifier, List<ParentContact>>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  final user = ref.watch(currentUserProvider);
  return ParentContactsNotifier(
    userId: userId,
    isDemoMode: user?.isDemoMode ?? false,
  );
});

class ParentContactsNotifier extends StateNotifier<List<ParentContact>> {
  final String userId;
  final bool isDemoMode;

  ParentContactsNotifier({
    required this.userId,
    required this.isDemoMode,
  }) : super(const []) {
    _load();
  }

  String get _storageKey => 'child_parent_contacts_$userId';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.trim().isNotEmpty) {
        final list = jsonDecode(raw) as List<dynamic>;
        if (mounted) {
          state = list
              .whereType<Map<String, dynamic>>()
              .map(ParentContact.fromMap)
              .toList();
        }
      }
      if (!isDemoMode && userId != 'default_user') {
        final snap = await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('parent_contacts')
            .orderBy('updatedAt', descending: true)
            .get();
        if (snap.docs.isNotEmpty && mounted) {
          final remote = snap.docs
              .map((d) => ParentContact.fromMap(d.data()))
              .toList();
          state = remote;
          await _saveLocal(remote);
        }
      }
    } catch (_) {
      // Offline-safe: keep local contacts if Firestore is unavailable
    }
  }

  Future<void> _saveLocal(List<ParentContact> items) async {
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
    final contact = ParentContact(
      id: const Uuid().v4(),
      name: name.trim(),
      relationship: relationship.trim(),
      phoneNumber: phoneNumber.trim(),
      updatedAt: DateTime.now(),
    );
    final updated = [contact, ...state];
    state = updated;
    await _saveLocal(updated);
    if (!isDemoMode && userId != 'default_user') {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('parent_contacts')
            .doc(contact.id)
            .set(contact.toMap());
      } catch (_) {}
    }
  }

  Future<void> updateContact(ParentContact updatedContact) async {
    final next = updatedContact.copyWith(updatedAt: DateTime.now());
    final list =
        state.map((c) => c.id == next.id ? next : c).toList(growable: false);
    state = list;
    await _saveLocal(list);
    if (!isDemoMode && userId != 'default_user') {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('parent_contacts')
            .doc(next.id)
            .set(next.toMap());
      } catch (_) {}
    }
  }

  Future<void> deleteContact(String id) async {
    final list = state.where((c) => c.id != id).toList(growable: false);
    state = list;
    await _saveLocal(list);
    if (!isDemoMode && userId != 'default_user') {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('parent_contacts')
            .doc(id)
            .delete();
      } catch (_) {}
    }
  }
}
