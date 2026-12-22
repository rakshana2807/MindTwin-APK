import 'user_model.dart';

enum AgeCategory {
  ineligible,
  child,
  adult,
  senior,
}

/// Strictly derives the user's dashboard category from their verified
/// [UserModel.dateOfBirth] (or stored legacy age when DOB is absent in demo).
///
/// Rules:
/// - Age <= 5 (or invalid future DOB) -> [AgeCategory.ineligible]
/// - 5 < Age <= 14 (6..14) -> [AgeCategory.child]
/// - 14 < Age <= 45 (15..45) -> [AgeCategory.adult]
/// - Age > 45 (46+) -> [AgeCategory.senior]
AgeCategory resolveAgeCategory(UserModel? user, {DateTime? now}) {
  if (user == null) return AgeCategory.adult;

  final refNow = now ?? DateTime.now();
  final dob = user.dateOfBirth;
  if (dob != null) {
    if (dob.isAfter(refNow)) {
      return AgeCategory.ineligible;
    }
    final computedAge = UserModel.calculateAge(dob, now: refNow);
    return categoryForAge(computedAge);
  }

  // Fallback for demo mode or pre-completion legacy profiles
  return categoryForAge(user.age);
}

AgeCategory categoryForAge(int age) {
  if (age <= 5) return AgeCategory.ineligible;
  if (age <= 14) return AgeCategory.child;
  if (age <= 45) return AgeCategory.adult;
  return AgeCategory.senior;
}
