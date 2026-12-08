class Validators {
  static String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email is required';
    }
    final emailRegex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    );
    if (!emailRegex.hasMatch(value.trim())) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < 6) {
      return 'Password must be at least 6 characters long';
    }
    return null;
  }

  static String? validateRequired(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    return null;
  }

  static String? validateAge(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Age is required';
    }
    final age = int.tryParse(value.trim());
    if (age == null || age < 12 || age > 120) {
      return 'Please enter a realistic age (12 - 120)';
    }
    return null;
  }

  static String? validateDateOfBirth(DateTime? dob, {DateTime? now}) {
    if (dob == null) {
      return 'Please select your date of birth';
    }
    final reference = now ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);
    final birthDay = DateTime(dob.year, dob.month, dob.day);
    if (birthDay.isAfter(today)) {
      return 'Date of birth cannot be in the future';
    }
    int age = today.year - birthDay.year;
    if (today.month < birthDay.month ||
        (today.month == birthDay.month && today.day < birthDay.day)) {
      age--;
    }
    if (age < 12 || age > 120) {
      return 'Age must be between 12 and 120 years';
    }
    return null;
  }

  static String? validateConfirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password';
    }
    if (value != password) {
      return 'Passwords do not match';
    }
    return null;
  }
}

