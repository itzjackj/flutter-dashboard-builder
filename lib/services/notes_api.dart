import 'dart:convert';
import 'package:http/http.dart' as http;
import '../api/api_service.dart';
import '../models/note.dart';

/// Notes API service.
/// Handles all note-related operations with the backend.
class NotesApi {
  static const String baseUrl = ApiService.baseUrl;

  static Future<List<Note>> fetchNotes(String dashboardId) async {
    if (dashboardId.isEmpty) {
      return [];
    }

    final uri = Uri.parse('$baseUrl/notes?dashboard_id=$dashboardId');

    final response = await http.get(uri);

    if (response.statusCode != 200) {
      throw Exception('Failed to load notes (${response.statusCode})');
    }

    final List data = json.decode(response.body);
    return data.map((e) => Note.fromJson(e)).toList();
  }

  static Future<void> createNote(String dashboardId, String content) async {
    final uri = Uri.parse('$baseUrl/notes');

    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'dashboard_id': dashboardId,
        'content': content,
      }),
    );

    if (response.statusCode != 201 && response.statusCode != 200) {
      throw Exception('Failed to create note (${response.statusCode})');
    }
  }

  static Future<void> updateNote(String noteId, String content) async {
    final uri = Uri.parse('$baseUrl/notes/$noteId');

    final response = await http.put(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'content': content}),
    );

    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception('Failed to update note (${response.statusCode})');
    }
  }

  static Future<void> deleteNote(String noteId) async {
    final uri = Uri.parse('$baseUrl/notes/$noteId');

    final response = await http.delete(uri);

    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception('Failed to delete note (${response.statusCode})');
    }
  }
}