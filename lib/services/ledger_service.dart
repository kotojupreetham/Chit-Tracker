import '../models/chit_group.dart';
import '../models/member_model.dart';
import '../models/transaction_model.dart';

class MemberLedgerMonth {
  final String monthId;
  final double baseDue;

  /// Positive => pending carried in, negative => credit carried in.
  final double carryForwardIn;

  /// Effective amount due for this month after applying carry/credit.
  final double totalDue;
  final double paidThisMonth;

  /// Positive => pending carried out, negative => credit carried out.
  final double carryForwardOut;
  final double pendingAfterMonth;
  final double creditAfterMonth;

  const MemberLedgerMonth({
    required this.monthId,
    required this.baseDue,
    required this.carryForwardIn,
    required this.totalDue,
    required this.paidThisMonth,
    required this.carryForwardOut,
    required this.pendingAfterMonth,
    required this.creditAfterMonth,
  });
}

/// Transaction-first accounting helpers for monthly due and carry-forward.
class LedgerService {
  const LedgerService();

  List<MemberLedgerMonth> buildMemberLedger({
    required ChitGroup group,
    required String memberId,
    required List<Transaction> transactions,
    int participationCount = 1,
  }) {
    final rows = <MemberLedgerMonth>[];
    var carryForward = 0.0;
    final multiplier = participationCount < 1 ? 1 : participationCount;

    for (final monthId in group.months) {
      final paidThisMonth = transactions
          .where((t) => t.memberId == memberId && t.monthId == monthId)
          .fold<double>(0, (sum, t) => sum + t.amountPaid);

      final baseDue = group.monthlyContributionAmount * multiplier;
      final grossDue = baseDue + carryForward;
      final totalDue = grossDue > 0 ? grossDue : 0.0;
      final carryForwardOut = grossDue - paidThisMonth;
      final pendingAfterMonth = carryForwardOut > 0 ? carryForwardOut : 0.0;
      final creditAfterMonth = carryForwardOut < 0 ? -carryForwardOut : 0.0;

      rows.add(
        MemberLedgerMonth(
          monthId: monthId,
          baseDue: baseDue,
          carryForwardIn: carryForward,
          totalDue: totalDue,
          paidThisMonth: paidThisMonth,
          carryForwardOut: carryForwardOut,
          pendingAfterMonth: pendingAfterMonth,
          creditAfterMonth: creditAfterMonth,
        ),
      );

      carryForward = carryForwardOut;
    }

    return rows;
  }

  double pendingForMemberMonth({
    required ChitGroup group,
    required Member member,
    required String monthId,
    required List<Transaction> transactions,
  }) {
    final ledger = buildMemberLedger(
      group: group,
      memberId: member.id,
      transactions: transactions,
      participationCount: member.participationCount,
    );
    final row = ledger.where((r) => r.monthId == monthId);
    if (row.isEmpty) return 0;
    return row.first.pendingAfterMonth;
  }

  double totalPendingForMonth({
    required ChitGroup group,
    required List<Member> members,
    required String monthId,
    required List<Transaction> transactions,
  }) {
    return members.fold<double>(
      0,
      (sum, member) =>
          sum +
          pendingForMemberMonth(
            group: group,
            member: member,
            monthId: monthId,
            transactions: transactions,
          ),
    );
  }

  double creditForMemberMonth({
    required ChitGroup group,
    required Member member,
    required String monthId,
    required List<Transaction> transactions,
  }) {
    final ledger = buildMemberLedger(
      group: group,
      memberId: member.id,
      transactions: transactions,
      participationCount: member.participationCount,
    );
    final row = ledger.where((r) => r.monthId == monthId);
    if (row.isEmpty) return 0;
    return row.first.creditAfterMonth;
  }
}
