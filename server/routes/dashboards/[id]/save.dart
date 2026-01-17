import 'dart:convert';
import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:postgres/postgres.dart';
import '../../../lib/db.dart';

Future<Response> onRequest(RequestContext context, String id) async {
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }

  PostgreSQLConnection? connection;

  try {
    connection = await openDb();

    final body = await context.request.json() as Map<String, dynamic>;
    final widgets = body['widgets'] ?? body['layout'];

    if (widgets == null) {
      return Response.json(
        statusCode: HttpStatus.badRequest,
        body: {'error': 'widgets field is required'},
      );
    }

    if (widgets is! List) {
      return Response.json(
        statusCode: HttpStatus.badRequest,
        body: {'error': 'widgets must be an array'},
      );
    }

    final result = await connection.query(
      '''
      UPDATE dashboards
      SET layout = @layout::jsonb
      WHERE id = @id::uuid
      RETURNING id
      ''',
      substitutionValues: {
        'id': id,
        'layout': jsonEncode(widgets),
      },
    );

    if (result.isEmpty) {
      return Response.json(
        statusCode: HttpStatus.notFound,
        body: {'error': 'Dashboard not found'},
      );
    }

    return Response.json(
      body: {'success': true, 'widgets_saved': widgets.length},
    );
  } catch (e) {
    return Response.json(
      statusCode: HttpStatus.internalServerError,
      body: {'error': 'Failed to save dashboard'},
    );
  } finally {
    await connection?.close();
  }
}