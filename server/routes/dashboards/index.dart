import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:postgres/postgres.dart';
import '../../lib/db.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method == HttpMethod.get) {
    return _listDashboards(context);
  }

  if (context.request.method == HttpMethod.post) {
    return _createDashboard(context);
  }

  return Response(statusCode: HttpStatus.methodNotAllowed);
}

Future<Response> _listDashboards(RequestContext context) async {
  PostgreSQLConnection? connection;

  try {
    connection = await openDb();

    final results = await connection.query(
      'SELECT id, name, created_at FROM dashboards ORDER BY created_at DESC',
    );

    final dashboards = results.map((row) {
      return {
        'id': row[0].toString(),
        'name': row[1] as String,
        'created_at': (row[2] as DateTime).toIso8601String(),
      };
    }).toList();

    return Response.json(body: {'dashboards': dashboards});
  } catch (e) {
    return Response.json(
      statusCode: HttpStatus.internalServerError,
      body: {'error': 'Failed to retrieve dashboards'},
    );
  } finally {
    await connection?.close();
  }
}

Future<Response> _createDashboard(RequestContext context) async {
  PostgreSQLConnection? connection;

  try {
    connection = await openDb();

    final body = await context.request.json() as Map<String, dynamic>;
    final name = body['name'] as String?;

    if (name == null || name.trim().isEmpty) {
      return Response.json(
        statusCode: HttpStatus.badRequest,
        body: {'error': 'Dashboard name is required'},
      );
    }

    final result = await connection.query(
      'INSERT INTO dashboards (name) VALUES (@name) RETURNING id, name, created_at',
      substitutionValues: {'name': name.trim()},
    );

    final row = result.first;
    return Response.json(
      statusCode: HttpStatus.created,
      body: {
        'id': row[0].toString(),
        'name': row[1] as String,
        'created_at': (row[2] as DateTime).toIso8601String(),
      },
    );
  } catch (e) {
    return Response.json(
      statusCode: HttpStatus.internalServerError,
      body: {'error': 'Failed to create dashboard'},
    );
  } finally {
    await connection?.close();
  }
}