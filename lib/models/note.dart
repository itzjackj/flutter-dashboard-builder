import 'package:flutter/foundation.dart';

@immutable
class Note {
  final String id;
  final String dashboardId;
  final String content;
  final DateTime createdAt;

  const Note({
    required this.id,
    required this.dashboardId,
    required this.content,
    required this.createdAt,
  });

  factory Note.fromJson(Map<String, dynamic> json) {
    return Note(
      id: json['id'] as String,
      dashboardId: json['dashboard_id'] as String,
      content: json['content'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'dashboard_id': dashboardId,
      'content': content,
      'created_at': createdAt.toIso8601String(),
    };
  }

  Note copyWith({
    String? id,
    String? dashboardId,
    String? content,
    DateTime? createdAt,
  }) {
    return Note(
      id: id ?? this.id,
      dashboardId: dashboardId ?? this.dashboardId,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}