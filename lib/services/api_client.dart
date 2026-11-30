import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:myportofolio_mobile/config.dart';
import 'package:myportofolio_mobile/models/experience.dart';
import 'package:myportofolio_mobile/models/project.dart';

/// Dilempar saat API membalas dengan status di luar 2xx.
class ApiException implements Exception {
  const ApiException(this.statusCode, this.message);

  final int statusCode;

  /// Body respons mentah dari server (bisa JSON, bisa halaman HTML error).
  final String message;

  /// Pesan singkat yang aman ditampilkan ke pengguna, tanpa membocorkan
  /// halaman error HTML atau stack trace dari server.
  String get userMessage {
    if (statusCode == 400) {
      final details = _validationDetails();
      if (details != null) return details;
      return 'Data yang dikirim tidak valid.';
    }
    if (statusCode == 401) return 'Sesi login habis. Silakan login lagi.';
    if (statusCode == 403) return 'Akun ini tidak punya izin untuk aksi ini.';
    if (statusCode == 404) return 'Data tidak ditemukan.';
    return 'Terjadi kesalahan di server ($statusCode).';
  }

  /// Mengubah `{"title": ["..."]}` dari DRF menjadi "title: ...".
  String? _validationDetails() {
    try {
      final decoded = jsonDecode(message);
      if (decoded is! Map<String, dynamic>) return null;
      return decoded.entries
          .map((entry) {
            final value = entry.value;
            final text = value is List ? value.join(' ') : '$value';
            return '${entry.key}: $text';
          })
          .join('\n');
    } on FormatException {
      return null;
    }
  }

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// HTTP client untuk backend Django REST Framework MyPortfolio.
///
/// Header ditulis sebagai string biasa (bukan `HttpHeaders` dari `dart:io`)
/// supaya tetap bisa di-build untuk Flutter Web.
class ApiClient {
  ApiClient({http.Client? client, this.baseUrl = apiBaseUrl})
    : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Map<String, String> _headers({String? token, bool hasBody = false}) => {
    'Accept': 'application/json',
    if (hasBody) 'Content-Type': 'application/json; charset=UTF-8',
    if (token != null) 'Authorization': 'Token $token',
  };

  // ---------------------------------------------------------------- Projects

  Future<List<Project>> getProjects() async {
    final response = await _client.get(
      _uri('/api/v1/projects/'),
      headers: _headers(),
    );
    return _decodeList(response).map(Project.fromJson).toList();
  }

  Future<Project> createProject(
    Project project, {
    required String token,
  }) async {
    final response = await _client.post(
      _uri('/api/v1/projects/'),
      headers: _headers(token: token, hasBody: true),
      body: jsonEncode(project.toJson()),
    );
    return Project.fromJson(_decodeObject(response));
  }

  // ------------------------------------------------------------- Experiences

  /// Daftar experience (publik). [title] dipakai sebagai filter pencarian
  /// `?title=` yang sudah disediakan API Tugas 6.
  Future<List<Experience>> getExperiences({String? title}) async {
    final query = title?.trim() ?? '';
    final uri = _uri('/api/v1/experiences/');
    final response = await _client.get(
      query.isEmpty ? uri : uri.replace(queryParameters: {'title': query}),
      headers: _headers(),
    );
    return _decodeList(response).map(Experience.fromJson).toList();
  }

  /// Menambah experience (butuh token superuser di backend).
  Future<Experience> createExperience(
    Experience experience, {
    required String token,
  }) async {
    final response = await _client.post(
      _uri('/api/v1/experiences/'),
      headers: _headers(token: token, hasBody: true),
      body: jsonEncode(experience.toJson()),
    );
    return Experience.fromJson(_decodeObject(response));
  }

  /// Menghapus experience (butuh token superuser, server membalas 204).
  Future<void> deleteExperience(String id, {required String token}) async {
    final response = await _client.delete(
      _uri('/api/v1/experiences/$id/'),
      headers: _headers(token: token),
    );
    _ensureSuccess(response);
  }

  // -------------------------------------------------------------------- Auth

  Future<String> obtainToken(String username, String password) async {
    final response = await _client.post(
      _uri('/api/v1/auth/token/'),
      headers: _headers(hasBody: true),
      body: jsonEncode({'username': username, 'password': password}),
    );
    return _decodeObject(response)['token'] as String;
  }

  Future<void> logout({required String token}) async {
    final response = await _client.post(
      _uri('/api/v1/auth/logout/'),
      headers: _headers(token: token),
    );
    _ensureSuccess(response);
  }

  // ----------------------------------------------------------------- Helpers

  List<Map<String, dynamic>> _decodeList(http.Response response) {
    _ensureSuccess(response);
    final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as List;
    return decoded.cast<Map<String, dynamic>>();
  }

  Map<String, dynamic> _decodeObject(http.Response response) {
    _ensureSuccess(response);
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }

  void _ensureSuccess(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    throw ApiException(response.statusCode, response.body);
  }
}
