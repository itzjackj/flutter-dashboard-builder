import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:postgres/postgres.dart';
import 'package:uuid/uuid.dart';
import '../../lib/db.dart';

const _uuid = Uuid();

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method == HttpMethod.post) {
    return _createNote(context);
  }

  if (context.request.method == HttpMethod.get) {
    return _listNotes(context);
  }

  return Response(statusCode: HttpStatus.methodNotAllowed);
}

Future<Response> _createNote(RequestContext context) async {
  PostgreSQLConnection? connection;

  try {
    connection = await openDb();

    final body = await context.request.json() as Map<String, dynamic>;
    final dashboardId = body['dashboard_id'] as String?;
    final content = body['content'] as String?;

    if (dashboardId == null || dashboardId.isEmpty) {
      return Response.json(
        statusCode: HttpStatus.badRequest,
        body: {'error': 'dashboard_id is required'},
      );
    }

    if (content == null || content.trim().isEmpty) {
      return Response.json(
        statusCode: HttpStatus.badRequest,
        body: {'error': 'content is required'},
      );
    }

    final id = _uuid.v4();

    await connection.query(
      '''
      INSERT INTO notes (id, dashboard_id, content)
      VALUES (@id, @dashboard_id, @content)
      ''',
      substitutionValues: {
        'id': id,
        'dashboard_id': dashboardId,
        'content': content.trim(),
      },
    );

    return Response.json(
      statusCode: HttpStatus.created,
      body: {'id': id},
    );
  } catch (e) {
    return Response.json(
      statusCode: HttpStatus.internalServerError,
      body: {'error': 'Failed to create note'},
    );
  } finally {
    await connection?.close();
  }
}

Future<Response> _listNotes(RequestContext context) async {
  PostgreSQLConnection? connection;

  try {
    connection = await openDb();

    final dashboardId = context.request.uri.queryParameters['dashboard_id'];

    if (dashboardId == null || dashboardId.isEmpty) {
      return Response.json(
        statusCode: HttpStatus.badRequest,
        body: {'error': 'dashboard_id is required'},
      );
    }

    final result = await connection.query(
      '''
      SELECT id, dashboard_id, content, created_at
      FROM notes
      WHERE dashboard_id = @dashboard_id
      ORDER BY created_at DESC
      ''',
      substitutionValues: {'dashboard_id': dashboardId},
    );

    final notes = result.map((row) {
      return {
        'id': row[0].toString(),
        'dashboard_id': row[1].toString(),
        'content': row[2] as String,
        'created_at': (row[3] as DateTime).toIso8601String(),
      };
    }).toList();

    return Response.json(body: notes);
  } catch (e) {
    return Response.json(
      statusCode: HttpStatus.internalServerError,
      body: {'error': 'Failed to retrieve notes'},
    );
  } finally {
    await connection?.close();
  }
}