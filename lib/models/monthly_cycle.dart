import 'package:uuid/uuid.dart';

class MonthlyCycle {
  final String id;
  final String groupId;
  final String monthId; // YYYY-MM
  final double monthlyDuePerMember;
  final double totalExpectedCollection;
  final double? liftAmount;
  final String? liftedMemberId;
  final DateTime? liftDate;
  final String? liftProofPath;
  final String? notes;

  MonthlyCycle({
    String? id,
    required this.groupId,
    required this.monthId,
    required this.monthlyDuePerMember,
    required this.totalExpectedCollection,
    this.liftAmount,
    this.liftedMemberId,
    this.liftDate,
    this.liftProofPath,
    this.notes,
  }) : id = id ?? const Uuid().v4();

  factory MonthlyCycle.fromJson(Map<String, dynamic> json) {
    return MonthlyCycle(
      id: json['id'] as String?,
      groupId: json['groupId'] as String,
      monthId: json['monthId'] as String,
      monthlyDuePerMember:
          (json['monthlyDuePerMember'] as num?)?.toDouble() ?? 0,
      totalExpectedCollection:
          (json['totalExpectedCollection'] as num?)?.toDouble() ?? 0,
      liftAmount: (json['liftAmount'] as num?)?.toDouble(),
      liftedMemberId: json['liftedMemberId'] as String?,
      liftDate: json['liftDate'] != null
          ? DateTime.parse(json['liftDate'] as String)
          : null,
      liftProofPath: json['liftProofPath'] as String?,
      notes: json['notes'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'groupId': groupId,
      'monthId': monthId,
      'monthlyDuePerMember': monthlyDuePerMember,
      'totalExpectedCollection': totalExpectedCollection,
      'liftAmount': liftAmount,
      'liftedMemberId': liftedMemberId,
      'liftDate': liftDate?.toIso8601String(),
      'liftProofPath': liftProofPath,
      'notes': notes,
    };
  }

  MonthlyCycle copyWith({
    double? monthlyDuePerMember,
    double? totalExpectedCollection,
    double? liftAmount,
    String? liftedMemberId,
    DateTime? liftDate,
    String? liftProofPath,
    String? notes,
  }) {
    return MonthlyCycle(
      id: id,
      groupId: groupId,
      monthId: monthId,
      monthlyDuePerMember: monthlyDuePerMember ?? this.monthlyDuePerMember,
      totalExpectedCollection:
          totalExpectedCollection ?? this.totalExpectedCollection,
      liftAmount: liftAmount ?? this.liftAmount,
      liftedMemberId: liftedMemberId ?? this.liftedMemberId,
      liftDate: liftDate ?? this.liftDate,
      liftProofPath: liftProofPath ?? this.liftProofPath,
      notes: notes ?? this.notes,
    );
  }
}

