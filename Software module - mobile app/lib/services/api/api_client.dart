import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';

class ApiClient {
  final http.Client _client;
  final Future<String?> Function()? _authTokenProvider;

  ApiClient({
    http.Client? client,
    Future<String?> Function()? authTokenProvider,
  })  : _client = client ?? http.Client(),
        _authTokenProvider = authTokenProvider;

  static bool get hasConfiguredProductionBackend =>
      AppConstants.productionApiBaseUrl.trim().isNotEmpty;

  /// Platform-appropriate default FastAPI host URL.
  /// Uses MINDTWIN_API_BASE_URL when configured for production; otherwise
  /// falls back to local emulator/desktop dev endpoints.
  static String get platformDefaultBaseUrl {
    if (hasConfiguredProductionBackend) {
      return normalizeBaseUrl(AppConstants.productionApiBaseUrl) ??
          AppConstants.productionApiBaseUrl.trim();
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return AppConstants.defaultApiBaseUrl;
    }
    return AppConstants.defaultWebOrDesktopApiBaseUrl;
  }

  /// Validates and normalizes a user-provided backend URL (trims whitespace,
  /// defaults missing scheme to http://, and removes trailing slashes).
  static String? normalizeBaseUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;

    String candidate = trimmed;
    if (!candidate.contains('://')) {
      candidate = 'http://$candidate';
    }

    final uri = Uri.tryParse(candidate);
    if (uri == null) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    if (uri.host.trim().isEmpty) return null;

    // Strip any query/fragment and trailing slashes on path.
    final cleanUri = uri.replace(
      path: uri.path.replaceAll(RegExp(r'/+$'), ''),
      query: null,
      fragment: null,
    );
    return cleanUri.toString().replaceAll(RegExp(r'/+$'), '');
  }

  Future<String> getBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(AppConstants.keyApiBaseUrl);
    if (stored != null && stored.trim().isNotEmpty) {
      final normalized = normalizeBaseUrl(stored);
      if (normalized != null) return normalized;
    }
    return platformDefaultBaseUrl;
  }

  /// Persists a normalized base URL, or resets to platform default when blank.
  Future<String> setBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    if (url.trim().isEmpty) {
      await prefs.remove(AppConstants.keyApiBaseUrl);
      return platformDefaultBaseUrl;
    }

    final normalized = normalizeBaseUrl(url);
    if (normalized == null) {
      throw const FormatException(
        'Enter a valid HTTP/HTTPS URL (e.g., http://10.0.2.2:8000 or http://192.168.1.10:8000).',
      );
    }

    await prefs.setString(AppConstants.keyApiBaseUrl, normalized);
    return normalized;
  }

  Future<void> resetBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.keyApiBaseUrl);
  }

  Uri _buildUri(String baseUrl, String endpoint) {
    final cleanBase = baseUrl.replaceAll(RegExp(r'/+$'), '');
    final cleanPath = endpoint.startsWith('/') ? endpoint : '/$endpoint';
    return Uri.parse('$cleanBase$cleanPath');
  }

  Map<String, dynamic> _decodeJsonObject(http.Response response, Uri uri) {
    final bodyText = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (bodyText.trim().isEmpty) {
        return <String, dynamic>{};
      }
      final decoded = jsonDecode(bodyText);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      throw ApiFailure(
        message: 'Unexpected response format from $uri',
        statusCode: response.statusCode,
      );
    }
    throw ApiFailure(
      message: 'Server error (${response.statusCode}) at ${uri.path}',
      statusCode: response.statusCode,
      details: bodyText,
    );
  }

  Future<String?> _resolveAuthToken() async {
    if (_authTokenProvider != null) {
      try {
        return await _authTokenProvider!();
      } catch (_) {
        return null;
      }
    }
    try {
      if (Firebase.apps.isEmpty) return null;
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;
      return await user.getIdToken(false).timeout(const Duration(seconds: 3));
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> get(
    String endpoint, {
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final baseUrl = await getBaseUrl();
    final uri = _buildUri(baseUrl, endpoint);
    try {
      final response = await _client.get(
        uri,
        headers: const {
          'Accept': 'application/json',
        },
      ).timeout(timeout);

      return _decodeJsonObject(response, uri);
    } on ApiFailure {
      rethrow;
    } on TimeoutException catch (e) {
      throw NetworkFailure(
        message: 'Backend request timed out after ${timeout.inSeconds}s ($uri).',
        details: e,
      );
    } on FormatException catch (e) {
      throw ApiFailure(
        message: 'Invalid JSON response from backend ($uri).',
        details: e,
      );
    } catch (e) {
      throw NetworkFailure(
        message: 'Could not connect to MindTwin backend ($uri): $e',
        details: e,
      );
    }
  }

  Future<Map<String, dynamic>> post(
    String endpoint,
    Map<String, dynamic> body, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final baseUrl = await getBaseUrl();
    final uri = _buildUri(baseUrl, endpoint);
    final token = await _resolveAuthToken();
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
      'Accept': 'application/json',
      if (token != null && token.trim().isNotEmpty)
        'Authorization': 'Bearer ${token.trim()}',
    };
    try {
      final response = await _client
          .post(
            uri,
            headers: headers,
            body: utf8.encode(jsonEncode(body)),
          )
          .timeout(timeout);

      return _decodeJsonObject(response, uri);
    } on ApiFailure {
      rethrow;
    } on TimeoutException catch (e) {
      throw NetworkFailure(
        message: 'Backend request timed out after ${timeout.inSeconds}s ($uri).',
        details: e,
      );
    } on FormatException catch (e) {
      throw ApiFailure(
        message: 'Invalid JSON response from backend ($uri).',
        details: e,
      );
    } catch (e) {
      throw NetworkFailure(
        message: 'Could not post to MindTwin backend ($uri): $e',
        details: e,
      );
    }
  }

  Future<Map<String, dynamic>> checkHealth({
    Duration timeout = const Duration(seconds: 4),
  }) {
    return get(AppConstants.endpointHealth, timeout: timeout);
  }
}
