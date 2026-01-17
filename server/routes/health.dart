import 'package:dart_frog/dart_frog.dart';
import 'package:postgres/postgres.dart';
import '../lib/db.dart';

Future<Response> onRequest(RequestContext context) async {
  PostgreSQLConnection? connection;

  try {
    connection = await openDb();
    await connection.query('SELECT 1');
    
    return Response.json(
      body: {'status': 'healthy', 'database': 'connected'},
    );
  } catch (e) {
    return Response.json(
      statusCode: 500,
      body: {'status': 'unhealthy', 'database': 'disconnected'},
    );
  } finally {
    await connection?.close();
  }
}