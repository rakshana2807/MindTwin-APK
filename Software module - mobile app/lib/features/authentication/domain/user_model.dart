import '../../gamification/domain/gamification_models.dart';
import 'age_category.dart';

enum UserGender {
  female,
  male;

  String get label => this == UserGender.female ? 'Female' : 'Male';

  String get twinLabel =>
      this == UserGender.female ? 'Female Digital Twin' : 'Male Digital Twin';

  static UserGender? tryParse(dynamic raw) {
    if (raw == null) return null;
    final clean = raw.toString().trim().toLowerCase();
    if (clean == 'female') return UserGender.female;
    if (clean == 'male') return UserGender.male;
    return null;
  }
}

class UserModel {
  final String id;
  final String email;
  final String fullName;
  final int _storedAge;
  final DateTime? dateOfBirth;
  final UserGender? gender;
  final String? digitalTwinType;
  final Map<String, dynamic> profilePreferences;
  final String preferredLanguage;
  final bool isDemoMode;
  final bool notificationsEnabled;
  final DateTime createdAt;

  const UserModel({
    required this.id,
    required this.email,
    required this.fullName,
    int? age,
    this.dateOfBirth,
    this.gender,
    String? digitalTwinType,
    this.profilePreferences = const {},
    this.preferredLanguage = 'English',
    this.isDemoMode = false,
    this.notificationsEnabled = true,
    required this.createdAt,
  })  : _storedAge = age ?? 21,
        digitalTwinType = gender != null
            ? (gender == UserGender.female ? 'female' : 'male')
            : digitalTwinType;

  /// Dynamically calculates age from [dateOfBirth] whenever present;
  /// falls back to the stored Version 1 integer age only for legacy profiles
  /// awaiting one-time completion.
  int get age =>
      dateOfBirth != null ? calculateAge(dateOfBirth!) : _storedAge;

  bool get needsProfileCompletion =>
      !isDemoMode && (dateOfBirth == null || gender == null);

  CharacterAppearancePreference get resolvedTwinAppearance {
    if (gender == UserGender.female || digitalTwinType == 'female') {
      return CharacterAppearancePreference.female;
    }
    if (gender == UserGender.male || digitalTwinType == 'male') {
      return CharacterAppearancePreference.male;
    }
    return CharacterAppearancePreference.neutral;
  }

  static int calculateAge(DateTime dob, {DateTime? now}) {
    final reference = now ?? DateTime.now();
    int years = reference.year - dob.year;
    if (reference.month < dob.month ||
        (reference.month == dob.month && reference.day < dob.day)) {
      years--;
    }
    return years < 0 ? 0 : years;
  }

  /// Note: [gender] and [digitalTwinType] are intentionally NOT editable via
  /// [copyWith] once set during registration or one-time V1 completion.
  UserModel copyWith({
    String? id,
    String? email,
    String? fullName,
    int? age,
    DateTime? dateOfBirth,
    Map<String, dynamic>? profilePreferences,
    String? preferredLanguage,
    bool? isDemoMode,
    bool? notificationsEnabled,
    DateTime? createdAt,
  }) {
    final nextDob = dateOfBirth ?? this.dateOfBirth;
    return UserModel(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      age: nextDob != null ? calculateAge(nextDob) : (age ?? _storedAge),
      dateOfBirth: nextDob,
      gender: gender,
      digitalTwinType: digitalTwinType,
      profilePreferences: profilePreferences ?? this.profilePreferences,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
      isDemoMode: isDemoMode ?? this.isDemoMode,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// One-time completion/migration helper that preserves an already-fixed gender
  /// if present and never mutates existing wellness/gamification progress.
  UserModel withCompletedProfile({
    DateTime? dateOfBirth,
    UserGender? gender,
  }) {
    final resolvedDob = this.dateOfBirth ?? dateOfBirth;
    final resolvedGender = this.gender ?? gender;
    return UserModel(
      id: id,
      email: email,
      fullName: fullName,
      age: resolvedDob != null ? calculateAge(resolvedDob) : _storedAge,
      dateOfBirth: resolvedDob,
      gender: resolvedGender,
      digitalTwinType: resolvedGender?.name ?? digitalTwinType,
      profilePreferences: profilePreferences,
      preferredLanguage: preferredLanguage,
      isDemoMode: isDemoMode,
      notificationsEnabled: notificationsEnabled,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'email': email,
      'fullName': fullName,
      'age': age,
      if (dateOfBirth != null)
        'dateOfBirth': dateOfBirth!.toIso8601String().substring(0, 10),
      'ageCategory': resolveAgeCategory(this).name,
      if (gender != null) 'gender': gender!.name,
      if (digitalTwinType != null) 'digitalTwinType': digitalTwinType,
      'profilePreferences': profilePreferences,
      'preferredLanguage': preferredLanguage,
      'isDemoMode': isDemoMode,
      'notificationsEnabled': notificationsEnabled,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    final parsedDob = _parseDateOnly(map['dateOfBirth']);
    final parsedGender = UserGender.tryParse(map['gender']) ??
        UserGender.tryParse(map['digitalTwinType']);
    final rawAge = (map['age'] as num?)?.toInt();
    final computedAge =
        parsedDob != null ? calculateAge(parsedDob) : (rawAge ?? 21);

    final rawPrefs = map['profilePreferences'];
    final prefsMap = rawPrefs is Map
        ? Map<String, dynamic>.from(rawPrefs)
        : const <String, dynamic>{};

    return UserModel(
      id: map['id']?.toString() ?? '',
      email: map['email']?.toString() ?? '',
      fullName: map['fullName']?.toString() ?? '',
      age: computedAge,
      dateOfBirth: parsedDob,
      gender: parsedGender,
      digitalTwinType: parsedGender?.name ?? map['digitalTwinType']?.toString(),
      profilePreferences: prefsMap,
      preferredLanguage: map['preferredLanguage']?.toString() ?? 'English',
      isDemoMode: map['isDemoMode'] == true,
      notificationsEnabled: map['notificationsEnabled'] ?? true,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  static DateTime? _parseDateOnly(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) {
      return DateTime(raw.year, raw.month, raw.day);
    }
    final parsed = DateTime.tryParse(raw.toString());
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  static UserModel demoUser() {
    final now = DateTime.now();
    final demoDob = DateTime(now.year - 22, now.month, now.day);
    return UserModel(
      id: 'demo_user_001',
      email: 'alex.wellness@mindtwin.ai',
      fullName: 'Alex Vance',
      age: 22,
      dateOfBirth: demoDob,
      gender: UserGender.male,
      digitalTwinType: 'male',
      preferredLanguage: 'English',
      isDemoMode: true,
      notificationsEnabled: true,
      createdAt: now.subtract(const Duration(days: 30)),
    );
  }
}
