import 'dart:io';
import 'package:postgres/postgres.dart';

class DatabaseConfig {
  static String get host => Platform.environment['DB_HOST'] ?? 'localhost';
  static int get port => int.parse(Platform.environment['DB_PORT'] ?? '5432');
  static String get database => Platform.environment['DB_NAME'] ?? 'dashboard_db';
  static String get username => Platform.environment['DB_USER'] ?? 'admin';
  static String get password => Platform.environment['DB_PASSWORD'] ?? 'admin';
}

/// Creates a new PostgreSQL connection.
/// Caller is responsible for closing the connection.
Future<PostgreSQLConnection> openDb() async {
  final connection = PostgreSQLConnection(
    DatabaseConfig.host,
    DatabaseConfig.port,
    DatabaseConfig.database,
    username: DatabaseConfig.username,
    password: DatabaseConfig.password,
  );

  await connection.open();
  return connection;
}