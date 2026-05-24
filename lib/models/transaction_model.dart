import 'package:uuid/uuid.dart';

/// Atomic ledger entry for a member and month.
/// This is the source of truth for payment accounting.
class Transaction {
  final String id;
  final String groupId;
  final String memberId;
  final String monthId; // ISO month: YYYY-MM
  final double amountPaid;
  final DateTime paymentDate; // Actual payment date
  final DateTime recordedAt; // Operator entry date/time
  final String? proofPath;
  final String paymentMethod;
  final String? notes;

  Transaction({
    String? id,
    required this.groupId,
    required this.memberId,
    required this.monthId,
    required this.amountPaid,
    required this.paymentDate,
    DateTime? recordedAt,
    this.proofPath,
    this.paymentMethod = 'Cash',
    this.notes,
  })  : id = id ?? const Uuid().v4(),
        recordedAt = recordedAt ?? DateTime.now();

  factory Transaction.fromJson(Map<String, dynamic> json) {
    final paymentDateValue = json['paymentDate'] ?? json['paidDate'];
    final recordedAtValue = json['recordedAt'] ?? paymentDateValue;

    return Transaction(
      id: json['id'] as String?,
      groupId: json['groupId'] as String,
      memberId: json['memberId'] as String,
      monthId: (json['monthId'] ?? json['month']) as String,
      amountPaid: (json['amountPaid'] as num?)?.toDouble() ?? 0,
      paymentDate: _parseDateOrNow(paymentDateValue),
      recordedAt: _parseDateOrNow(recordedAtValue),
      proofPath: (json['proofPath'] ?? json['proofImagePath']) as String?,
      paymentMethod: (json['paymentMethod'] as String?) ?? 'Cash',
      notes: json['notes'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'groupId': groupId,
      'memberId': memberId,
      'monthId': monthId,
      'amountPaid': amountPaid,
      'paymentDate': paymentDate.toIso8601String(),
      'recordedAt': recordedAt.toIso8601String(),
      'proofPath': proofPath,
      'paymentMethod': paymentMethod,
      'notes': notes,
      // Legacy aliases for older builds/files.
      'month': monthId,
      'paidDate': paymentDate.toIso8601String(),
      'proofImagePath': proofPath,
      'isPaid': amountPaid > 0,
    };
  }

  Transaction copyWith({
    String? monthId,
    double? amountPaid,
    DateTime? paymentDate,
    DateTime? recordedAt,
    String? proofPath,
    String? paymentMethod,
    String? notes,
  }) {
    return Transaction(
      id: id,
      groupId: groupId,
      memberId: memberId,
      monthId: monthId ?? this.monthId,
      amountPaid: amountPaid ?? this.amountPaid,
      paymentDate: paymentDate ?? this.paymentDate,
      recordedAt: recordedAt ?? this.recordedAt,
      proofPath: proofPath ?? this.proofPath,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      notes: notes ?? this.notes,
    );
  }
}

DateTime _parseDateOrNow(dynamic value) {
  if (value is DateTime) return value;
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.parse(value);
  }
  return DateTime.now();
}
