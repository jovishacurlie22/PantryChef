// PantryChef - API Service
// Server URL is saved in SharedPreferences so users can change it
// without recompiling the app.

import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

// ── Default URLs per platform ────────────────────────────────────
// Android emulator → host machine is 10.0.2.2
// iOS simulator    → host machine is localhost / 127.0.0.1
// Physical device  → must be the LAN IP of the machine running the backend
//                    e.g. 192.168.1.42  (run `ipconfig` / `ifconfig` to find it)
const String _kDefaultUrl = 'http://10.0.2.2:8000';
const String _kPrefKey    = 'pantrychef_server_url';

class ApiService {
  static const Duration _timeout = Duration(seconds: 120);
  static const Duration _healthTimeout = Duration(seconds: 6);

  // ── Server URL (runtime-configurable) ──────────────────────────

  static String _serverUrl = _kDefaultUrl;

  static Future<void> loadSavedUrl() async {
    final prefs = await SharedPreferences.getInstance();
    _serverUrl = prefs.getString(_kPrefKey) ?? _kDefaultUrl;
  }

  static Future<void> saveUrl(String url) async {
    // Trim trailing slash
    url = url.trimRight().replaceAll(RegExp(r'/+$'), '');
    _serverUrl = url;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPrefKey, url);
  }

  static String get serverUrl => _serverUrl;
  String get _base => '$_serverUrl/api/v1';

  // ── Health check ───────────────────────────────────────────────

  Future<HealthResult> checkHealth() async {
    final url = '$_serverUrl/health';
    try {
      final response = await http
          .get(Uri.parse(url))
          .timeout(_healthTimeout);
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        return HealthResult.ok(body['version']?.toString() ?? '?');
      }
      return HealthResult.fail(
          'Server returned HTTP ${response.statusCode}');
    } on SocketException catch (e) {
      return HealthResult.fail(
          'Cannot reach $url\n\nHint: ${_connectionHint(e)}');
    } on TimeoutException {
      return HealthResult.fail(
          'Server at $url did not respond in ${_healthTimeout.inSeconds}s');
    } catch (e) {
      return HealthResult.fail(e.toString());
    }
  }

  // ── Main analysis call ─────────────────────────────────────────

  Future<PantryAnalysisResponse> analyzePantry({
    required File imageFile,
    required UserPreferences preferences,
    int maxRecipes = 3,
    bool generateAudio = true,
  }) async {
    final uri = Uri.parse('$_base/analyze');
    final request = http.MultipartRequest('POST', uri);

    final imageBytes = await imageFile.readAsBytes();
    final ext = imageFile.path.split('.').last.toLowerCase();
    final mimeType = ext == 'png' ? 'image/png' : 'image/jpeg';

    request.files.add(http.MultipartFile.fromBytes(
      'image',
      imageBytes,
      filename: 'pantry.$ext',
      contentType: MediaType.parse(mimeType),
    ));

    request.fields['preferences_json'] = jsonEncode(preferences.toJson());
    request.fields['max_recipes']      = maxRecipes.toString();
    request.fields['generate_audio']   = generateAudio ? 'true' : 'false';

    try {
      final streamed = await request.send().timeout(_timeout);
      final response = await http.Response.fromStream(streamed);

      if (response.statusCode == 200) {
        return PantryAnalysisResponse.fromJson(
            jsonDecode(response.body) as Map<String, dynamic>);
      }
      final err = _tryParseDetail(response.body);
      throw ApiException(statusCode: response.statusCode, message: err);
    } on SocketException catch (e) {
      throw ApiException(
          statusCode: 0,
          message: 'Could not connect to $_serverUrl\n\n${_connectionHint(e)}');
    } on TimeoutException {
      throw ApiException(
          statusCode: 0,
          message: 'Request timed out after ${_timeout.inSeconds}s.\n'
              'The AI model may still be loading — try again in a moment.');
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException(statusCode: 0, message: e.toString());
    }
  }

  // ── Audio URL helper ───────────────────────────────────────────

  /// Converts a relative audio path (e.g. /api/v1/audio/file.mp3)
  /// to an absolute URL using the currently configured server.
  String resolveAudioUrl(String rawUrl) {
    if (rawUrl.startsWith('http')) return rawUrl;
    return '$_serverUrl$rawUrl';
  }

  // ── Helpers ────────────────────────────────────────────────────

  String _tryParseDetail(String body) {
    try {
      final m = jsonDecode(body) as Map<String, dynamic>;
      return m['detail']?.toString() ?? 'HTTP error';
    } catch (_) {
      return 'HTTP error';
    }
  }

  String _connectionHint(SocketException e) {
    if (Platform.isAndroid) {
      return 'On Android emulator use 10.0.2.2 as the host.\n'
          'On a physical device use your PC\'s LAN IP '
          '(e.g. 192.168.x.x).\n\nTap ⚙ to change the server address.';
    }
    if (Platform.isIOS) {
      return 'On iOS simulator use localhost or 127.0.0.1.\n'
          'On a physical device use your Mac\'s LAN IP.\n\n'
          'Tap ⚙ to change the server address.';
    }
    return 'Make sure the backend is running and the IP is correct.\n'
        'Tap ⚙ to change the server address.';
  }
}

// ── HealthResult ───────────────────────────────────────────────
class HealthResult {
  final bool ok;
  final String? version;
  final String? error;

  const HealthResult._({required this.ok, this.version, this.error});
  factory HealthResult.ok(String version) =>
      HealthResult._(ok: true, version: version);
  factory HealthResult.fail(String error) =>
      HealthResult._(ok: false, error: error);
}

// ── ApiException ───────────────────────────────────────────────
class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException({required this.statusCode, required this.message});

  @override
  String toString() => message;

  bool get isNetworkError => statusCode == 0;
  bool get isServerError  => statusCode >= 500;
  bool get isClientError  => statusCode >= 400 && statusCode < 500;
}