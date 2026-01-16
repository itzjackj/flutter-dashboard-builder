import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Central API service for backend communication.
/// Handles authentication, request formatting, and error handling.
class ApiService {
  /// Backend URL - defaults to Android emulator localhost.
  /// Override with environment variable API_BASE_URL for production.
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080',
  );

  static const Duration timeout = Duration(seconds: 30);

  final _storage = const FlutterSecureStorage();

  Future<String?> getToken() async {
    try {
      return await _storage.read(key: 'jwt');
    } catch (e) {
      return null;
    }
  }

  Future<void> saveToken(String token) async {
    await _storage.write(key: 'jwt', value: token);
  }

  Future<void> deleteToken() async {
    await _storage.delete(key: 'jwt');
  }

  Map<String, String> _buildHeaders({bool auth = false, String? token}) {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (auth && token != null) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Future<Map<String, dynamic>> post(
      String path,
      Map<String, dynamic> body, {
        bool auth = false,
      }) async {
    final token = auth ? await getToken() : null;
    final headers = _buildHeaders(auth: auth, token: token);

    try {
      final response = await http
          .post(
        Uri.parse('$baseUrl/$path'),
        headers: headers,
        body: jsonEncode(body),
      )
          .timeout(timeout);

      return {
        'status': response.statusCode,
        'body': response.body.isNotEmpty ? jsonDecode(response.body) : {},
      };
    } on TimeoutException {
      throw Exception('Request timed out');
    } on SocketException {
      throw Exception('No internet connection');
    } on FormatException {
      throw Exception('Invalid response format');
    }
  }

  Future<Map<String, dynamic>> get(
      String path, {
        Map<String, String>? queryParameters,
        bool auth = false,
      }) async {
    final token = auth ? await getToken() : null;
    final headers = _buildHeaders(auth: auth, token: token);

    var uri = Uri.parse('$baseUrl/$path');
    if (queryParameters != null) {
      uri = uri.replace(queryParameters: queryParameters);
    }

    try {
      final response = await http
          .get(uri, headers: headers)
          .timeout(timeout);

      return {
        'status': response.statusCode,
        'body': response.body.isNotEmpty ? jsonDecode(response.body) : {},
      };
    } on TimeoutException {
      throw Exception('Request timed out');
    } on SocketException {
      throw Exception('No internet connection');
    } on FormatException {
      throw Exception('Invalid response format');
    }
  }

  Future<Map<String, dynamic>> put(
      String path,
      Map<String, dynamic> body, {
        bool auth = false,
      }) async {
    final token = auth ? await getToken() : null;
    final headers = _buildHeaders(auth: auth, token: token);

    try {
      final response = await http
          .put(
        Uri.parse('$baseUrl/$path'),
        headers: headers,
        body: jsonEncode(body),
      )
          .timeout(timeout);

      return {
        'status': response.statusCode,
        'body': response.body.isNotEmpty ? jsonDecode(response.body) : {},
      };
    } on TimeoutException {
      throw Exception('Request timed out');
    } on SocketException {
      throw Exception('No internet connection');
    } on FormatException {
      throw Exception('Invalid response format');
    }
  }

  Future<Map<String, dynamic>> delete(
      String path, {
        bool auth = false,
      }) async {
    final token = auth ? await getToken() : null;
    final headers = _buildHeaders(auth: auth, token: token);

    try {
      final response = await http
          .delete(Uri.parse('$baseUrl/$path'), headers: headers)
          .timeout(timeout);

      return {
        'status': response.statusCode,
        'body': response.body.isNotEmpty ? jsonDecode(response.body) : {},
      };
    } on TimeoutException {
      throw Exception('Request timed out');
    } on SocketException {
      throw Exception('No internet connection');
    } on FormatException {
      throw Exception('Invalid response format');
    }
  }
}