import 'dart:convert';
import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:postgres/postgres.dart';
import '../../../lib/db.dart';

Future<Response> onRequest(RequestContext context, String id) async {
  if (context.request.method == HttpMethod.get) {
    return _getDashboard(id);
  }

  if (context.request.method == HttpMethod.put) {
    return _updateDashboard(context, id);
  }

  if (context.request.method == HttpMethod.delete) {
    return _deleteDashboard(id);
  }

  return Response(statusCode: HttpStatus.methodNotAllowed);
}

Future<Response> _getDashboard(String id) async {
  PostgreSQLConnection? connection;

  try {
    connection = await openDb();

    final result = await connection.query(
      'SELECT id, name, created_at, layout FROM dashboards WHERE id = @id::uuid',
      substitutionValues: {'id': id},
    );

    if (result.isEmpty) {
      return Response.json(
        statusCode: HttpStatus.notFound,
        body: {'error': 'Dashboard not found'},
      );
    }

    final row = result.first;
    final widgets = _parseLayout(row[3]);

    return Response.json(
      body: {
        'id': row[0].toString(),
        'name': row[1] as String,
        'created_at': (row[2] as DateTime).toIso8601String(),
        'widgets': widgets,
      },
    );
  } catch (e) {
    return Response.json(
      statusCode: HttpStatus.internalServerError,
      body: {'error': 'Failed to load dashboard'},
    );
  } finally {
    await connection?.close();
  }
}

Future<Response> _updateDashboard(RequestContext context, String id) async {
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
      'UPDATE dashboards SET name = @name WHERE id = @id::uuid RETURNING id',
      substitutionValues: {'id': id, 'name': name.trim()},
    );

    if (result.isEmpty) {
      return Response.json(
        statusCode: HttpStatus.notFound,
        body: {'error': 'Dashboard not found'},
      );
    }

    return Response.json(body: {'success': true, 'name': name.trim()});
  } catch (e) {
    return Response.json(
      statusCode: HttpStatus.internalServerError,
      body: {'error': 'Failed to update dashboard'},
    );
  } finally {
    await connection?.close();
  }
}

Future<Response> _deleteDashboard(String id) async {
  PostgreSQLConnection? connection;

  try {
    connection = await openDb();

    final result = await connection.query(
      'DELETE FROM dashboards WHERE id = @id::uuid RETURNING id',
      substitutionValues: {'id': id},
    );

    if (result.isEmpty) {
      return Response.json(
        statusCode: HttpStatus.notFound,
        body: {'error': 'Dashboard not found'},
      );
    }

    return Response.json(body: {'success': true});
  } catch (e) {
    return Response.json(
      statusCode: HttpStatus.internalServerError,
      body: {'error': 'Failed to delete dashboard'},
    );
  } finally {
    await connection?.close();
  }
}

/// Parses layout column which can be null, JSON string, or list.
List<dynamic> _parseLayout(dynamic layoutValue) {
  if (layoutValue == null) return [];
  
  if (layoutValue is List) return layoutValue;
  
  if (layoutValue is String && layoutValue.isNotEmpty) {
    try {
      return jsonDecode(layoutValue) as List;
    } catch (_) {
      return [];
    }
  }
  
  return [];
}