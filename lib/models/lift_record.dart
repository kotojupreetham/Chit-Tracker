import 'package:uuid/uuid.dart';

class LiftRecord {
  final String id;
  final String groupId;
  final String monthId; // YYYY-MM
  final String liftedMemberId;
  final double liftAmount;
  final DateTime paymentDate;
  final String? proofPath;
  final String? notes;

  LiftRecord({
    String? id,
    required this.groupId,
    required this.monthId,
    required this.liftedMemberId,
    required this.liftAmount,
    required this.paymentDate,
    this.proofPath,
    this.notes,
  }) : id = id ?? const Uuid().v4();

  factory LiftRecord.fromJson(Map<String, dynamic> json) {
    return LiftRecord(
      id: json['id'] as String?,
      groupId: json['groupId'] as String,
      monthId: json['monthId'] as String,
      liftedMemberId: json['liftedMemberId'] as String,
      liftAmount: (json['liftAmount'] as num?)?.toDouble() ?? 0,
      paymentDate: DateTime.parse(json['paymentDate'] as String),
      proofPath: (json['proofPath'] ?? json['liftProofPath']) as String?,
      notes: json['notes'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'groupId': groupId,
      'monthId': monthId,
      'liftedMemberId': liftedMemberId,
      'liftAmount': liftAmount,
      'paymentDate': paymentDate.toIso8601String(),
      'proofPath': proofPath,
      'notes': notes,
      // Legacy alias
      'liftProofPath': proofPath,
    };
  }

  LiftRecord copyWith({
    String? liftedMemberId,
    double? liftAmount,
    DateTime? paymentDate,
    String? proofPath,
    String? notes,
  }) {
    return LiftRecord(
      id: id,
      groupId: groupId,
      monthId: monthId,
      liftedMemberId: liftedMemberId ?? this.liftedMemberId,
      liftAmount: liftAmount ?? this.liftAmount,
      paymentDate: paymentDate ?? this.paymentDate,
      proofPath: proofPath ?? this.proofPath,
      notes: notes ?? this.notes,
    );
  }
}

