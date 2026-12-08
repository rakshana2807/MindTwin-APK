class AppFailure implements Exception {
  final String message;
  final String? code;
  final dynamic details;

  const AppFailure({
    required this.message,
    this.code,
    this.details,
  });

  @override
  String toString() => message;
}

class AuthFailure extends AppFailure {
  const AuthFailure({required super.message, super.code, super.details});
}

class BleFailure extends AppFailure {
  const BleFailure({required super.message, super.code, super.details});
}

class ApiFailure extends AppFailure {
  final int? statusCode;
  const ApiFailure({
    required super.message,
    this.statusCode,
    super.code,
    super.details,
  });
}

class NetworkFailure extends AppFailure {
  const NetworkFailure({required super.message, super.code, super.details});
}

class VoiceFailure extends AppFailure {
  const VoiceFailure({required super.message, super.code, super.details});
}

