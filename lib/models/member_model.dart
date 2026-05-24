import 'package:uuid/uuid.dart';

/// A member belongs to a specific ChitGroup (group-scoped).
/// The same person can exist in multiple groups as separate Member records.
class Member {
  final String id;
  final String groupId;
  final String name;
  final String phone;
  final String notes;
  final int participationCount;
  final DateTime createdAt;

  Member({
    String? id,
    required this.groupId,
    required this.name,
    required this.phone,
    this.notes = '',
    this.participationCount = 1,
    DateTime? createdAt,
  }) : id = id ?? const Uuid().v4(),
       createdAt = createdAt ?? DateTime.now();

  /// Legacy alias kept for backward compatibility.
  DateTime get joinedAt => createdAt;

  factory Member.fromJson(Map<String, dynamic> json) {
    return Member(
      id: json['id'] as String,
      groupId: json['groupId'] as String,
      name: json['name'] as String,
      phone: (json['phone'] as String?) ?? '',
      notes: (json['notes'] as String?) ?? '',
      participationCount:
          (json['participationCount'] as int?) ??
          (json['slotCount'] as int?) ??
          1,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : (json['joinedAt'] != null
                ? DateTime.parse(json['joinedAt'] as String)
                : DateTime.now()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'groupId': groupId,
      'name': name,
      'phone': phone,
      'notes': notes,
      'participationCount': participationCount,
      // Legacy-friendly alias if the UI language changes to slots later.
      'slotCount': participationCount,
      'createdAt': createdAt.toIso8601String(),
      // Legacy alias for older app builds.
      'joinedAt': createdAt.toIso8601String(),
    };
  }

  Member copyWith({
    String? name,
    String? phone,
    String? notes,
    int? participationCount,
  }) {
    return Member(
      id: id,
      groupId: groupId,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      notes: notes ?? this.notes,
      participationCount: participationCount ?? this.participationCount,
      createdAt: createdAt,
    );
  }
}
