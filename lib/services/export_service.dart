import 'dart:io';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../models/chit_group.dart';
import '../models/member_model.dart';
import '../models/payment_model.dart';
import 'ledger_service.dart';
import 'sync_service.dart';
import '../utils/number_format.dart';

/// Service-based PDF generation and sharing.
/// Data Models → ExportService → PDF/Share
///
/// Supports:
/// 1. Group report     — full group overview with all months
/// 2. Member report    — single member payment history + proofs
/// 3. Monthly summary  — one month, all members
/// 4. Pending report   — only unpaid members for a given month
class ExportService {
  final SyncService _storage;
  final LedgerService _ledger = const LedgerService();

  ExportService(this._storage);

  // ── 1. Group Report ───────────────────────────────────────────

  /// Full group report: all members × all months.
  Future<String> generateGroupReport(ChitGroup group) async {
    final members = await _storage.loadMembers(group.id);
    final payments = await _storage.loadPayments(group.id);
    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        build: (pw.Context context) {
          return [
            _header(group.name),
            pw.SizedBox(height: 8),
            _infoLine(
              "Monthly Amount",
              _formatInrForPdf(group.monthlyAmount, maxFractionDigits: 0),
            ),
            _infoLine("Months", group.months.length.toString()),
            _infoLine("Members", members.length.toString()),
            _infoLine("Status", group.isActive ? "Active" : "Completed"),
            pw.SizedBox(height: 20),

            // Per-month tables
            ...group.months.map((month) {
              return _monthSection(month, group, members, payments);
            }),

            _footer(),
          ];
        },
      ),
    );

    return await _savePdf(pdf, group.id, 'group_report');
  }

  // ── 2. Member Report ──────────────────────────────────────────

  /// Single member report with payment history and proof images.
  Future<String> generateMemberReport({
    required ChitGroup group,
    required Member member,
  }) async {
    final payments = await _storage.loadPayments(group.id);
    final memberPayments = payments
        .where((p) => p.memberId == member.id)
        .toList();
    final pdf = pw.Document();

    // Collect proof images
    final proofWidgets = <pw.Widget>[];
    for (final payment in memberPayments) {
      if (payment.proofImagePath != null) {
        final proofFile = await _storage.getProofImage(
          group.id,
          payment.proofImagePath!,
        );
        if (proofFile != null) {
          final imageBytes = await proofFile.readAsBytes();
          final image = pw.MemoryImage(imageBytes);
          proofWidgets.add(
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  "${payment.month} — Proof",
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Image(image, width: 200, height: 150),
                pw.SizedBox(height: 12),
              ],
            ),
          );
        }
      }
    }

    pdf.addPage(
      pw.MultiPage(
        build: (pw.Context context) {
          return [
            _header("Member Report"),
            pw.SizedBox(height: 16),
            _infoLine("Name", member.name),
            _infoLine("Phone", member.phone),
            _infoLine("Group", group.name),
            pw.SizedBox(height: 20),

            pw.Text(
              "Payment History",
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),

            ...group.months.map((month) {
              final payment = memberPayments.where((p) => p.month == month);
              final isPaid = payment.isNotEmpty && payment.first.isPaid;
              final paidDate = isPaid && payment.first.paidDate != null
                  ? payment.first.paidDate.toString().substring(0, 10)
                  : "-";
              final method = isPaid ? payment.first.paymentMethod : "-";

              return pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 6),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(month),
                    pw.Text(isPaid ? "Paid ($method, $paidDate)" : "Pending"),
                  ],
                ),
              );
            }),

            if (proofWidgets.isNotEmpty) ...[
              pw.SizedBox(height: 20),
              pw.Text(
                "Payment Proofs",
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 8),
              ...proofWidgets,
            ],

            _footer(),
          ];
        },
      ),
    );

    return await _savePdf(
      pdf,
      group.id,
      '${member.name.replaceAll(' ', '_')}_report',
    );
  }

  /// Ledger-style member report using Transaction source of truth.
  /// Includes carry-forward, paymentDate, recordedAt, and proof references.
  Future<String> generateMemberLedgerReport({
    required ChitGroup group,
    required Member member,
  }) async {
    final reportMonth = _reportThroughMonth(group);

    final transactions = await _storage.loadTransactions(group.id);
    final memberTransactions =
        transactions
            .where(
              (t) =>
                  t.memberId == member.id &&
                  t.monthId.compareTo(reportMonth) <= 0,
            )
            .toList()
          ..sort((a, b) => a.paymentDate.compareTo(b.paymentDate));
    final liftRecords = await _storage.loadLiftRecords(group.id);
    final memberLiftRecords =
        liftRecords
            .where(
              (record) =>
                  record.liftedMemberId == member.id &&
                  record.monthId.compareTo(reportMonth) <= 0,
            )
            .toList()
          ..sort((a, b) => a.monthId.compareTo(b.monthId));

    final ledgerRows = _ledger
        .buildMemberLedger(
          group: group,
          memberId: member.id,
          transactions: transactions,
          participationCount: member.participationCount,
        )
        .where((row) => row.monthId.compareTo(reportMonth) <= 0)
        .toList();

    final pdf = pw.Document();
    final proofWidgets = <pw.Widget>[];
    final liftProofWidgets = <pw.Widget>[];

    for (final entry in memberTransactions.asMap().entries) {
      final serialNo = entry.key + 1;
      final tx = entry.value;
      if (tx.proofPath == null || tx.proofPath!.isEmpty) continue;
      final proofFile = await _storage.getProofImage(group.id, tx.proofPath!);
      if (proofFile == null) continue;

      final imageBytes = await proofFile.readAsBytes();
      final image = pw.MemoryImage(imageBytes);

      proofWidgets.add(
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Txn #$serialNo - ${formatMonthShort(tx.monthId)} - Paid ${_formatDate(tx.paymentDate)}',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            pw.Image(image, width: 220, height: 160),
            pw.SizedBox(height: 10),
          ],
        ),
      );
    }

    for (final record in memberLiftRecords) {
      if (record.proofPath == null || record.proofPath!.isEmpty) continue;
      final proofFile = await _storage.getProofImage(
        group.id,
        record.proofPath!,
      );
      if (proofFile == null) continue;

      final imageBytes = await proofFile.readAsBytes();
      final image = pw.MemoryImage(imageBytes);

      liftProofWidgets.add(
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              '${formatMonthShort(record.monthId)} - Lift proof',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            pw.Image(image, width: 220, height: 160),
            pw.SizedBox(height: 10),
          ],
        ),
      );
    }

    pdf.addPage(
      pw.MultiPage(
        build: (context) {
          return [
            _header('Member Ledger Statement'),
            pw.SizedBox(height: 10),
            _infoLine('Member', member.name),
            _infoLine('Period', '${group.months.first} to $reportMonth'),
            _infoLine('Generated', _formatDateTime(DateTime.now())),
            pw.SizedBox(height: 14),
            pw.Text(
              'Monthly Ledger',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.Table(
              border: pw.TableBorder.all(width: 0.5),
              columnWidths: {
                0: const pw.FlexColumnWidth(1.8),
                1: const pw.FlexColumnWidth(1.6),
                2: const pw.FlexColumnWidth(1.6),
                3: const pw.FlexColumnWidth(1.4),
              },
              children: [
                pw.TableRow(
                  children: [
                    _cell('Month', bold: true),
                    _cell('Due', bold: true),
                    _cell('Paid', bold: true),
                    _cell('Pending', bold: true),
                  ],
                ),
                ...ledgerRows.map((row) {
                  return pw.TableRow(
                    children: [
                      _cell(formatMonthShort(row.monthId)),
                      _cell(
                        _formatInrForPdf(row.totalDue, maxFractionDigits: 0),
                      ),
                      _cell(
                        _formatInrForPdf(
                          row.paidThisMonth,
                          maxFractionDigits: 0,
                        ),
                      ),
                      _cell(
                        _formatInrForPdf(
                          row.pendingAfterMonth,
                          maxFractionDigits: 0,
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
            pw.SizedBox(height: 14),
            pw.Text(
              'Lift Status',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            if (memberLiftRecords.isEmpty)
              _infoLine('Status', 'Not lifted yet'),
            if (memberLiftRecords.isNotEmpty) ...[
              _infoLine('Status', 'Lifted'),
              pw.SizedBox(height: 6),
              pw.Text(
                'Lift Transaction',
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Table(
                border: pw.TableBorder.all(width: 0.5),
                columnWidths: {
                  0: const pw.FlexColumnWidth(1.5),
                  1: const pw.FlexColumnWidth(1.8),
                  2: const pw.FlexColumnWidth(1.6),
                  3: const pw.FlexColumnWidth(2.2),
                },
                children: [
                  pw.TableRow(
                    children: [
                      _cell('Month', bold: true),
                      _cell('Amount', bold: true),
                      _cell('Lift Date', bold: true),
                      _cell('Notes', bold: true),
                    ],
                  ),
                  ...memberLiftRecords.map((record) {
                    return pw.TableRow(
                      children: [
                        _cell(formatMonthShort(record.monthId)),
                        _cell(
                          _formatInrForPdf(
                            record.liftAmount,
                            maxFractionDigits: 0,
                          ),
                        ),
                        _cell(_formatDate(record.paymentDate)),
                        _cell(
                          record.notes == null || record.notes!.trim().isEmpty
                              ? '-'
                              : record.notes!,
                        ),
                      ],
                    );
                  }),
                ],
              ),
              if (liftProofWidgets.isNotEmpty) ...[
                pw.SizedBox(height: 10),
                pw.Text(
                  'Lift Proof Images',
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 6),
                ...liftProofWidgets,
              ],
            ],
            pw.SizedBox(height: 14),
            pw.Text(
              'Transactions',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            if (memberTransactions.isEmpty)
              _infoLine('Status', 'No transactions yet'),
            if (memberTransactions.isNotEmpty)
              pw.Table(
                border: pw.TableBorder.all(width: 0.5),
                columnWidths: {
                  0: const pw.FlexColumnWidth(0.8),
                  1: const pw.FlexColumnWidth(1.4),
                  2: const pw.FlexColumnWidth(1.2),
                  3: const pw.FlexColumnWidth(1.5),
                  4: const pw.FlexColumnWidth(1.4),
                },
                children: [
                  pw.TableRow(
                    children: [
                      _cell('Txn ID', bold: true),
                      _cell('Month', bold: true),
                      _cell('Amount', bold: true),
                      _cell('Payment Date', bold: true),
                      _cell('Method', bold: true),
                    ],
                  ),
                  ...memberTransactions.asMap().entries.map((entry) {
                    final serialNo = entry.key + 1;
                    final tx = entry.value;
                    return pw.TableRow(
                      children: [
                        _cell('$serialNo'),
                        _cell(formatMonthShort(tx.monthId)),
                        _cell(
                          _formatInrForPdf(tx.amountPaid, maxFractionDigits: 0),
                        ),
                        _cell(_formatDate(tx.paymentDate)),
                        _cell(tx.paymentMethod),
                      ],
                    );
                  }),
                ],
              ),
            if (proofWidgets.isNotEmpty) ...[
              pw.SizedBox(height: 14),
              pw.Text(
                'Proof Images',
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Text(
                'Reference each image with its Txn ID from the transaction table.',
                style: const pw.TextStyle(fontSize: 11),
              ),
              pw.SizedBox(height: 6),
              ...proofWidgets,
            ],
            _footer(),
          ];
        },
      ),
    );

    return _savePdf(
      pdf,
      group.id,
      '${member.name.replaceAll(' ', '_')}_ledger_report',
    );
  }

  // ── 3. Monthly Summary ────────────────────────────────────────

  /// Summary for a single month: all members, paid/pending.
  Future<String> generateMonthlySummary({
    required ChitGroup group,
    required String month,
  }) async {
    final members = await _storage.loadMembers(group.id);
    final payments = await _storage.loadPayments(group.id);
    final pdf = pw.Document();

    final monthPayments = payments.where((p) => p.month == month).toList();
    final paidCount = monthPayments.where((p) => p.isPaid).length;
    final collected = monthPayments
        .where((p) => p.isPaid)
        .fold<double>(0, (sum, p) => sum + p.amountPaid);

    pdf.addPage(
      pw.MultiPage(
        build: (pw.Context context) {
          return [
            _header("Monthly Summary — $month"),
            pw.SizedBox(height: 8),
            _infoLine("Group", group.name),
            _infoLine("Paid", "$paidCount / ${members.length}"),
            _infoLine(
              "Collected",
              _formatInrForPdf(collected, maxFractionDigits: 0),
            ),
            _infoLine(
              "Pending",
              _formatInrForPdf(
                (members.length - paidCount) * group.monthlyAmount,
                maxFractionDigits: 0,
              ),
            ),
            pw.SizedBox(height: 16),

            _paymentTable(month, members, payments),

            _footer(),
          ];
        },
      ),
    );

    return await _savePdf(pdf, group.id, 'monthly_$month');
  }

  // ── 4. Pending Members Report ─────────────────────────────────

  /// Report showing only members who haven't paid for a specific month.
  Future<String> generatePendingReport({
    required ChitGroup group,
    required String month,
  }) async {
    final members = await _storage.loadMembers(group.id);
    final payments = await _storage.loadPayments(group.id);
    final pdf = pw.Document();

    final pendingMembers = members.where((member) {
      final payment = payments.where(
        (p) => p.memberId == member.id && p.month == month && p.isPaid,
      );
      return payment.isEmpty;
    }).toList();

    pdf.addPage(
      pw.MultiPage(
        build: (pw.Context context) {
          return [
            _header("Pending Payments — $month"),
            pw.SizedBox(height: 8),
            _infoLine("Group", group.name),
            _infoLine("Pending Members", pendingMembers.length.toString()),
            _infoLine(
              "Pending Amount",
              _formatInrForPdf(
                pendingMembers.length * group.monthlyAmount,
                maxFractionDigits: 0,
              ),
            ),
            pw.SizedBox(height: 16),

            pw.Table(
              border: pw.TableBorder.all(width: 0.5),
              columnWidths: {
                0: const pw.FlexColumnWidth(1),
                1: const pw.FlexColumnWidth(3),
                2: const pw.FlexColumnWidth(2),
              },
              children: [
                pw.TableRow(
                  children: [
                    _cell("#", bold: true),
                    _cell("Name", bold: true),
                    _cell("Phone", bold: true),
                  ],
                ),
                ...pendingMembers.asMap().entries.map((entry) {
                  return pw.TableRow(
                    children: [
                      _cell("${entry.key + 1}"),
                      _cell(entry.value.name),
                      _cell(entry.value.phone),
                    ],
                  );
                }),
              ],
            ),

            _footer(),
          ];
        },
      ),
    );

    return await _savePdf(pdf, group.id, 'pending_$month');
  }

  // ── Print / Share ─────────────────────────────────────────────

  Future<void> printPDF(String filePath) async {
    final file = File(filePath);
    final bytes = await file.readAsBytes();
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  Future<void> shareFile(String filePath, {String? subject}) async {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(filePath)], subject: subject),
    );
  }

  Future<void> shareBackup(String backupFilePath) async {
    await shareFile(
      backupFilePath,
      subject: "Chitty Backup — ${DateTime.now().toString().substring(0, 10)}",
    );
  }

  // ── Private helpers ───────────────────────────────────────────

  pw.Widget _header(String title) {
    return pw.Text(
      title,
      style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
    );
  }

  pw.Widget _infoLine(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Row(
        children: [
          pw.Text(
            "$label: ",
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(value, style: const pw.TextStyle(fontSize: 14)),
        ],
      ),
    );
  }

  pw.Widget _footer() {
    return pw.Column(
      children: [
        pw.SizedBox(height: 20),
        pw.Text(
          "Generated: ${DateTime.now().toString().substring(0, 16)}",
          style: pw.TextStyle(fontSize: 10, color: PdfColor.fromHex('#999999')),
        ),
      ],
    );
  }

  pw.Widget _cell(String text, {bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          fontSize: 11,
        ),
      ),
    );
  }

  pw.Widget _monthSection(
    String month,
    ChitGroup group,
    List<Member> members,
    List<Payment> payments,
  ) {
    final monthPayments = payments
        .where((p) => p.month == month && p.isPaid)
        .toList();
    final collected = monthPayments.fold<double>(
      0,
      (sum, p) => sum + p.amountPaid,
    );

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          month,
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
        ),
        pw.Text(
          "${monthPayments.length} / ${members.length} Paid - ${_formatInrForPdf(collected, maxFractionDigits: 0)} collected",
        ),
        pw.SizedBox(height: 6),
        _paymentTable(month, members, payments),
        pw.SizedBox(height: 16),
      ],
    );
  }

  pw.Widget _paymentTable(
    String month,
    List<Member> members,
    List<Payment> payments,
  ) {
    return pw.Table(
      border: pw.TableBorder.all(width: 0.5),
      columnWidths: {
        0: const pw.FlexColumnWidth(3),
        1: const pw.FlexColumnWidth(2),
        2: const pw.FlexColumnWidth(1.5),
        3: const pw.FlexColumnWidth(1.5),
      },
      children: [
        pw.TableRow(
          children: [
            _cell("Name", bold: true),
            _cell("Phone", bold: true),
            _cell("Status", bold: true),
            _cell("Method", bold: true),
          ],
        ),
        ...members.map((member) {
          final payment = payments.where(
            (p) => p.memberId == member.id && p.month == month,
          );
          final isPaid = payment.isNotEmpty && payment.first.isPaid;

          return pw.TableRow(
            children: [
              _cell(member.name),
              _cell(member.phone),
              _cell(isPaid ? "Paid" : "Pending"),
              _cell(isPaid ? payment.first.paymentMethod : "-"),
            ],
          );
        }),
      ],
    );
  }

  Future<String> _savePdf(pw.Document pdf, String groupId, String name) async {
    final exportsPath = await _storage.getExportsPath(groupId);
    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .substring(0, 19);
    final filePath = '$exportsPath/${name}_$timestamp.pdf';
    final file = File(filePath);
    await file.writeAsBytes(await pdf.save());
    return filePath;
  }

  String _formatDate(DateTime date) {
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    final yyyy = date.year.toString();
    return '$dd/$mm/$yyyy';
  }

  String _formatDateTime(DateTime dateTime) {
    final date = _formatDate(dateTime);
    final hh = dateTime.hour.toString().padLeft(2, '0');
    final mm = dateTime.minute.toString().padLeft(2, '0');
    return '$date $hh:$mm';
  }

  String _reportThroughMonth(ChitGroup group) {
    final current = currentIsoMonth();
    if (group.months.isEmpty) return current;
    if (group.months.contains(current)) return current;
    if (current.compareTo(group.months.first) < 0) return group.months.first;
    return group.months.last;
  }

  String _formatInrForPdf(
    num value, {
    int maxFractionDigits = 2,
    int minFractionDigits = 0,
  }) {
    final formatted = formatIndianNumber(
      value.abs(),
      maxFractionDigits: maxFractionDigits,
      minFractionDigits: minFractionDigits,
    );
    if (value < 0) return '-Rs. $formatted';
    return 'Rs. $formatted';
  }
}
