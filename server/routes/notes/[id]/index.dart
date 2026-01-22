import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:postgres/postgres.dart';
import '../../../lib/db.dart';

Future<Response> onRequest(RequestContext context, String id) async {
  if (context.request.method == HttpMethod.put) {
    return _updateNote(context, id);
  }

  if (context.request.method == HttpMethod.delete) {
    return _deleteNote(id);
  }

  return Response(statusCode: HttpStatus.methodNotAllowed);
}

Future<Response> _updateNote(RequestContext context, String id) async {
  PostgreSQLConnection? connection;

  try {
    connection = await openDb();

    final body = await context.request.json() as Map<String, dynamic>;
    final content = body['content'] as String?;

    if (content == null || content.trim().isEmpty) {
      return Response.json(
        statusCode: HttpStatus.badRequest,
        body: {'error': 'content is required'},
      );
    }

    final result = await connection.query(
      '''
      UPDATE notes
      SET content = @content
      WHERE id = @id::uuid
      RETURNING id
      ''',
      substitutionValues: {
        'id': id,
        'content': content.trim(),
      },
    );

    if (result.isEmpty) {
      return Response.json(
        statusCode: HttpStatus.notFound,
        body: {'error': 'Note not found'},
      );
    }

    return Response.json(body: {'success': true});
  } catch (e) {
    return Response.json(
      statusCode: HttpStatus.internalServerError,
      body: {'error': 'Failed to update note'},
    );
  } finally {
    await connection?.close();
  }
}

Future<Response> _deleteNote(String id) async {
  PostgreSQLConnection? connection;

  try {
    connection = await openDb();

    final result = await connection.query(
      'DELETE FROM notes WHERE id = @id::uuid RETURNING id',
      substitutionValues: {'id': id},
    );

    if (result.isEmpty) {
      return Response.json(
        statusCode: HttpStatus.notFound,
        body: {'error': 'Note not found'},
      );
    }

    return Response.json(body: {'success': true});
  } catch (e) {
    return Response.json(
      statusCode: HttpStatus.internalServerError,
      body: {'error': 'Failed to delete note'},
    );
  } finally {
    await connection?.close();
  }
}