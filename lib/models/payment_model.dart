import 'package:uuid/uuid.dart';

/// A single payment record for a member in a specific month.
/// Proof image is optional — only the file path is stored, never binary data.
class Payment {
  final String id;
  final String groupId;
  final String memberId;
  final String month; // ISO format: "2026-06"
  final bool isPaid;
  final double amountPaid; // Actual amount paid (usually equals group.monthlyAmount)
  final DateTime? paidDate;
  final String paymentMethod; // "Cash", "UPI", "Bank Transfer", etc.
  final String? proofImagePath; // Relative path within group's proofs/ folder
  final String? notes;

  Payment({
    String? id,
    required this.groupId,
    required this.memberId,
    required this.month,
    this.isPaid = false,
    required this.amountPaid,
    this.paidDate,
    this.paymentMethod = 'Cash',
    this.proofImagePath,
    this.notes,
  }) : id = id ?? const Uuid().v4();

  factory Payment.fromJson(Map<String, dynamic> json) {
    return Payment(
      id: json['id'] as String,
      groupId: json['groupId'] as String,
      memberId: json['memberId'] as String,
      month: json['month'] as String,
      isPaid: json['isPaid'] as bool? ?? false,
      amountPaid: (json['amountPaid'] as num).toDouble(),
      paidDate: json['paidDate'] != null
          ? DateTime.parse(json['paidDate'] as String)
          : null,
      paymentMethod: json['paymentMethod'] as String? ?? 'Cash',
      proofImagePath: json['proofImagePath'] as String?,
      notes: json['notes'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'groupId': groupId,
      'memberId': memberId,
      'month': month,
      'isPaid': isPaid,
      'amountPaid': amountPaid,
      'paidDate': paidDate?.toIso8601String(),
      'paymentMethod': paymentMethod,
      'proofImagePath': proofImagePath,
      'notes': notes,
    };
  }

  Payment copyWith({
    bool? isPaid,
    double? amountPaid,
    DateTime? paidDate,
    String? paymentMethod,
    String? proofImagePath,
    String? notes,
  }) {
    return Payment(
      id: id,
      groupId: groupId,
      memberId: memberId,
      month: month,
      isPaid: isPaid ?? this.isPaid,
      amountPaid: amountPaid ?? this.amountPaid,
      paidDate: paidDate ?? this.paidDate,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      proofImagePath: proofImagePath ?? this.proofImagePath,
      notes: notes ?? this.notes,
    );
  }
}
