import 'package:uuid/uuid.dart';

class ChitGroup {
  final String id;
  final String name;
  final DateTime startDate;
  final DateTime endDate;
  final int durationMonths;
  final double monthlyContributionAmount;
  final int totalMembers;
  final List<LiftingScheduleEntry> liftingSchedule;
  final List<String> months; // ISO format: "2026-06", "2026-07", etc.
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? completedAt;

  factory ChitGroup({
    String? id,
    required String name,
    DateTime? startDate,
    DateTime? endDate,
    int? durationMonths,
    double? monthlyContributionAmount,
    double? monthlyAmount, // Legacy alias
    int? totalMembers,
    List<LiftingScheduleEntry>? liftingSchedule,
    List<String>? months, // Legacy-compatible creation path
    bool isActive = true,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? completedAt,
  }) {
    final resolvedMonths = _resolveMonths(
      explicitMonths: months,
      startDate: startDate,
      endDate: endDate,
      durationMonths: durationMonths,
    );

    if (resolvedMonths.isEmpty) {
      throw ArgumentError('ChitGroup requires at least one month.');
    }

    final resolvedStartDate = startDate ?? monthIdToDate(resolvedMonths.first);
    final resolvedEndDate = endDate ?? monthIdToDate(resolvedMonths.last);

    return ChitGroup._internal(
      id: id ?? const Uuid().v4(),
      name: name,
      startDate: resolvedStartDate,
      endDate: resolvedEndDate,
      durationMonths: durationMonths ?? resolvedMonths.length,
      monthlyContributionAmount:
          monthlyContributionAmount ?? monthlyAmount ?? 0,
      totalMembers: totalMembers ?? 0,
      liftingSchedule: liftingSchedule ?? const [],
      months: resolvedMonths,
      isActive: isActive,
      createdAt: createdAt ?? DateTime.now(),
      updatedAt: updatedAt ?? DateTime.now(),
      completedAt: completedAt,
    );
  }

  ChitGroup._internal({
    required this.id,
    required this.name,
    required this.startDate,
    required this.endDate,
    required this.durationMonths,
    required this.monthlyContributionAmount,
    required this.totalMembers,
    required this.liftingSchedule,
    required this.months,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    required this.completedAt,
  });

  /// Legacy alias kept while UI migrates.
  double get monthlyAmount => monthlyContributionAmount;

  factory ChitGroup.fromJson(Map<String, dynamic> json) {
    final rawMonths = (json['months'] as List?)
            ?.map((m) => m.toString())
            .toList() ??
        const <String>[];

    final schedule = (json['liftingSchedule'] as List?)
            ?.map((e) =>
                LiftingScheduleEntry.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const <LiftingScheduleEntry>[];

    return ChitGroup(
      id: json['id'] as String,
      name: json['name'] as String,
      startDate: json['startDate'] != null
          ? DateTime.parse(json['startDate'] as String)
          : (rawMonths.isNotEmpty ? monthIdToDate(rawMonths.first) : null),
      endDate: json['endDate'] != null
          ? DateTime.parse(json['endDate'] as String)
          : (rawMonths.isNotEmpty ? monthIdToDate(rawMonths.last) : null),
      durationMonths: json['durationMonths'] as int?,
      monthlyContributionAmount:
          (json['monthlyContributionAmount'] as num?)?.toDouble(),
      monthlyAmount: (json['monthlyAmount'] as num?)?.toDouble(),
      totalMembers: json['totalMembers'] as int? ?? 0,
      liftingSchedule: schedule,
      months: rawMonths,
      isActive: json['isActive'] as bool? ?? true,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : (json['createdAt'] != null
              ? DateTime.parse(json['createdAt'] as String)
              : DateTime.now()),
      completedAt: json['completedAt'] != null
          ? DateTime.parse(json['completedAt'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'durationMonths': durationMonths,
      'monthlyContributionAmount': monthlyContributionAmount,
      'totalMembers': totalMembers,
      'liftingSchedule': liftingSchedule.map((e) => e.toJson()).toList(),
      // Backward-compatible aliases
      'monthlyAmount': monthlyAmount,
      'months': months,
      'isActive': isActive,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'completedAt': completedAt?.toIso8601String(),
    };
  }

  ChitGroup copyWith({
    String? name,
    DateTime? startDate,
    DateTime? endDate,
    int? durationMonths,
    double? monthlyContributionAmount,
    double? monthlyAmount,
    int? totalMembers,
    List<LiftingScheduleEntry>? liftingSchedule,
    List<String>? months,
    bool? isActive,
    DateTime? updatedAt,
    DateTime? completedAt,
  }) {
    return ChitGroup(
      id: id,
      name: name ?? this.name,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      durationMonths: durationMonths ?? this.durationMonths,
      monthlyContributionAmount: monthlyContributionAmount ??
          monthlyAmount ??
          this.monthlyContributionAmount,
      totalMembers: totalMembers ?? this.totalMembers,
      liftingSchedule: liftingSchedule ?? this.liftingSchedule,
      months: months ?? this.months,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
      completedAt: completedAt ?? this.completedAt,
    );
  }

  /// Total expected collection across all months and members.
  double totalExpected(int memberCount) {
    return monthlyContributionAmount * durationMonths * memberCount;
  }
}

class LiftingScheduleEntry {
  final String monthId;
  final double liftAmount;
  final String? liftedMemberId;

  const LiftingScheduleEntry({
    required this.monthId,
    required this.liftAmount,
    this.liftedMemberId,
  });

  factory LiftingScheduleEntry.fromJson(Map<String, dynamic> json) {
    return LiftingScheduleEntry(
      monthId: json['monthId'] as String,
      liftAmount: (json['liftAmount'] as num?)?.toDouble() ?? 0,
      liftedMemberId: json['liftedMemberId'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'monthId': monthId,
      'liftAmount': liftAmount,
      'liftedMemberId': liftedMemberId,
    };
  }
}

// ── Month formatting helpers ──────────────────────────────────

const _monthNames = [
  '', 'January', 'February', 'March', 'April',
  'May', 'June', 'July', 'August', 'September',
  'October', 'November', 'December',
];

const _monthShortNames = [
  '', 'Jan', 'Feb', 'Mar', 'Apr',
  'May', 'Jun', 'Jul', 'Aug', 'Sep',
  'Oct', 'Nov', 'Dec',
];

/// Formats ISO month "2026-06" → "June 2026"
String formatMonth(String isoMonth) {
  final parts = isoMonth.split('-');
  if (parts.length != 2) return isoMonth;
  final year = parts[0];
  final month = int.tryParse(parts[1]) ?? 0;
  if (month < 1 || month > 12) return isoMonth;
  return '${_monthNames[month]} $year';
}

/// Formats ISO month "2026-06" → "Jun 2026"
String formatMonthShort(String isoMonth) {
  final parts = isoMonth.split('-');
  if (parts.length != 2) return isoMonth;
  final year = parts[0];
  final month = int.tryParse(parts[1]) ?? 0;
  if (month < 1 || month > 12) return isoMonth;
  return '${_monthShortNames[month]} $year';
}

/// Returns the current month in ISO format: "2026-05"
String currentIsoMonth() {
  final now = DateTime.now();
  return '${now.year}-${now.month.toString().padLeft(2, '0')}';
}

/// Generates a list of ISO months from start to end (inclusive).
/// Example: generateMonths(2026, 6, 2026, 9) → ["2026-06", ..., "2026-09"]
List<String> generateMonths(int startYear, int startMonth, int endYear, int endMonth) {
  final months = <String>[];
  var year = startYear;
  var month = startMonth;
  while (year < endYear || (year == endYear && month <= endMonth)) {
    months.add('$year-${month.toString().padLeft(2, '0')}');
    month++;
    if (month > 12) {
      month = 1;
      year++;
    }
  }
  return months;
}

DateTime monthIdToDate(String monthId) {
  final parts = monthId.split('-');
  if (parts.length != 2) return DateTime.now();
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  if (year == null || month == null || month < 1 || month > 12) {
    return DateTime.now();
  }
  return DateTime(year, month);
}

List<String> _resolveMonths({
  required List<String>? explicitMonths,
  required DateTime? startDate,
  required DateTime? endDate,
  required int? durationMonths,
}) {
  if (explicitMonths != null && explicitMonths.isNotEmpty) {
    return explicitMonths;
  }

  if (startDate != null && durationMonths != null && durationMonths > 0) {
    final end = DateTime(startDate.year, startDate.month + durationMonths - 1);
    return generateMonths(startDate.year, startDate.month, end.year, end.month);
  }

  if (startDate != null && endDate != null) {
    return generateMonths(startDate.year, startDate.month, endDate.year, endDate.month);
  }

  return <String>[currentIsoMonth()];
}
