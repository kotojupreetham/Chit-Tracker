import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/chit_group.dart';
import '../models/lift_record.dart';
import '../models/member_model.dart';
import '../models/transaction_model.dart';
import '../services/export_service.dart';
import '../services/ledger_service.dart';
import '../services/sync_service.dart';
import '../utils/number_format.dart';

/// Group-specific dashboard. Receives a ChitGroup from GroupsScreen.
/// Reads locally, writes sync to Firebase automatically via SyncService.
class DashboardScreen extends StatefulWidget {
  final ChitGroup group;

  const DashboardScreen({super.key, required this.group});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final SyncService _storage = SyncService();
  final LedgerService _ledgerService = const LedgerService();
  final ImagePicker _picker = ImagePicker();
  late final ExportService _exportService;

  final TextEditingController _searchController = TextEditingController();

  List<Member> _members = [];
  List<Transaction> _transactions = [];
  List<LiftRecord> _liftRecords = [];
  Map<String, List<MemberLedgerMonth>> _ledgerByMember = {};

  bool _loading = true;
  bool _summaryCompacted = false;
  String _searchQuery = '';
  String _filter = 'All'; // All | Pending
  String _storageRootPath = '';

  ChitGroup get group => widget.group;

  String get _activeMonth {
    final current = currentIsoMonth();
    if (group.months.isEmpty) return current;
    if (group.months.contains(current)) return current;
    if (current.compareTo(group.months.first) < 0) return group.months.first;
    if (current.compareTo(group.months.last) > 0) return group.months.last;
    return group.months.first;
  }

  String get _storagePathLabel {
    if (_storageRootPath.isEmpty) return 'Loading...';
    return _storageRootPath;
  }

  Future<void> _showStoragePathDialog() async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Local Data Location'),
        content: SelectableText(_storagePathLabel),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _shareMemberLedgerReport(Member member) async {
    try {
      final filePath = await _exportService.generateMemberLedgerReport(
        group: group,
        member: member,
      );
      await _exportService.shareFile(
        filePath,
        subject: 'Chitty - ${member.name} statement',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Shared report for ${member.name}')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not generate/share report')),
      );
    }
  }

  Future<void> _showEditTransactionDialog({
    required Member member,
    required Transaction transaction,
  }) async {
    final formKey = GlobalKey<FormState>();
    final amountController = TextEditingController(
      text: _formatEditableAmount(transaction.amountPaid),
    );
    final notesController = TextEditingController(
      text: transaction.notes ?? '',
    );

    var selectedMonth = transaction.monthId;
    var selectedPaymentDate = transaction.paymentDate;
    var selectedPaymentMethod = transaction.paymentMethod;
    XFile? selectedProof;
    var saving = false;

    final updated = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            Future<void> selectDate() async {
              final picked = await showDatePicker(
                context: dialogContext,
                initialDate: selectedPaymentDate,
                firstDate: DateTime(2000),
                lastDate: DateTime.now(),
              );
              if (picked != null) {
                setDialogState(() {
                  selectedPaymentDate = picked;
                });
              }
            }

            Future<void> pickProofImage() async {
              final picked = await _picker.pickImage(
                source: ImageSource.gallery,
                imageQuality: 85,
              );
              if (picked != null) {
                setDialogState(() {
                  selectedProof = picked;
                });
              }
            }

            return AlertDialog(
              title: Text('Edit Payment - ${member.name}'),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: selectedMonth,
                        decoration: const InputDecoration(labelText: 'Month'),
                        items: group.months
                            .map(
                              (month) => DropdownMenuItem<String>(
                                value: month,
                                child: Text(formatMonth(month)),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value == null) return;
                          setDialogState(() {
                            selectedMonth = value;
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: amountController,
                        decoration: const InputDecoration(
                          labelText: 'Amount Paid (₹)',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Required';
                          }
                          final amount = double.tryParse(value.trim());
                          if (amount == null || amount <= 0) {
                            return 'Enter a valid amount';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: selectedPaymentMethod,
                        decoration: const InputDecoration(
                          labelText: 'Payment Method',
                        ),
                        items: const [
                          DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                          DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                          DropdownMenuItem(
                            value: 'Bank Transfer',
                            child: Text('Bank Transfer'),
                          ),
                          DropdownMenuItem(
                            value: 'Cheque',
                            child: Text('Cheque'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setDialogState(() {
                            selectedPaymentMethod = value;
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Payment Date: ${_formatDate(selectedPaymentDate)}',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: selectDate,
                            child: const Text('Change'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Recorded At: ${_formatDateTime(transaction.recordedAt)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: notesController,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                        ),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              selectedProof != null
                                  ? selectedProof!.name
                                  : (transaction.proofPath ??
                                        'No proof selected'),
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: pickProofImage,
                            icon: const Icon(Icons.image_outlined),
                            label: const Text('Replace'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving
                      ? null
                      : () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;

                          final amount = double.parse(
                            amountController.text.trim(),
                          );
                          final confirmed = await showDialog<bool>(
                            context: dialogContext,
                            builder: (confirmContext) => AlertDialog(
                              title: const Text('Confirm Update'),
                              content: Text(
                                'Update payment for ${member.name}?\n'
                                'Month: ${formatMonth(selectedMonth)}\n'
                                'Amount: ${_formatCurrency(amount)}\n'
                                'Payment Date: ${_formatDate(selectedPaymentDate)}',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(confirmContext, false),
                                  child: const Text('No'),
                                ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.pop(confirmContext, true),
                                  child: const Text('Yes, Update'),
                                ),
                              ],
                            ),
                          );

                          if (confirmed != true) return;
                          if (!dialogContext.mounted) return;

                          setDialogState(() {
                            saving = true;
                          });

                          try {
                            var updatedTransaction = transaction.copyWith(
                              monthId: selectedMonth,
                              amountPaid: amount,
                              paymentDate: selectedPaymentDate,
                              paymentMethod: selectedPaymentMethod,
                              notes: notesController.text.trim().isEmpty
                                  ? null
                                  : notesController.text.trim(),
                            );

                            if (selectedProof != null) {
                              final relativePath = await _storage
                                  .saveProofImage(
                                    groupId: group.id,
                                    paymentId: transaction.id,
                                    imageFile: File(selectedProof!.path),
                                  );
                              updatedTransaction = updatedTransaction.copyWith(
                                proofPath: relativePath,
                              );
                            }

                            await _storage.updateTransaction(
                              group.id,
                              updatedTransaction,
                            );

                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext, true);
                            }
                          } catch (_) {
                            if (dialogContext.mounted) {
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                const SnackBar(
                                  content: Text('Failed to update payment'),
                                ),
                              );
                            }
                            setDialogState(() {
                              saving = false;
                            });
                          }
                        },
                  child: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Update Payment'),
                ),
              ],
            );
          },
        );
      },
    );

    if (updated == true) {
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Payment updated')));
    }
  }

  LiftingScheduleEntry? get _activeLift {
    return _scheduleForMonth(_activeMonth);
  }

  LiftRecord? get _activeLiftRecord {
    return _liftRecordForMonth(_activeMonth);
  }

  LiftingScheduleEntry? _scheduleForMonth(String monthId) {
    for (final entry in group.liftingSchedule) {
      if (entry.monthId == monthId) return entry;
    }
    return null;
  }

  LiftRecord? _liftRecordForMonth(String monthId) {
    for (final record in _liftRecords) {
      if (record.monthId == monthId) return record;
    }
    return null;
  }

  List<LiftRecord> _liftRecordsForMonth(String monthId) {
    return _liftRecords.where((record) => record.monthId == monthId).toList();
  }

  double _liftPaidForMonth(String monthId) {
    return _liftRecordsForMonth(
      monthId,
    ).fold<double>(0, (sum, record) => sum + record.liftAmount);
  }

  int _liftedMonthCountForMember(String memberId) {
    return _liftRecords
        .where((record) => record.liftedMemberId == memberId)
        .map((record) => record.monthId)
        .toSet()
        .length;
  }

  String _memberNameById(String? memberId) {
    if (memberId == null) return '-';
    for (final member in _members) {
      if (member.id == memberId) return member.name;
    }
    return 'Member removed';
  }

  double _liftAmountForMonth(String monthId) {
    return _scheduleForMonth(monthId)?.liftAmount ?? 0.0;
  }

  String? _firstEligibleLiftMemberId(String monthId) {
    final currentMonthMemberId = _liftRecordForMonth(monthId)?.liftedMemberId;
    if (currentMonthMemberId != null) return currentMonthMemberId;

    for (final member in _members) {
      if (_liftedMonthCountForMember(member.id) < member.participationCount) {
        return member.id;
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _exportService = ExportService(_storage);
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final members = await _storage.loadMembers(group.id);
    final transactions = await _storage.loadTransactions(group.id);
    final liftRecords = await _storage.loadLiftRecords(group.id);
    final storageRootPath = await _storage.getStorageRootPath();
    transactions.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    liftRecords.sort((a, b) => a.monthId.compareTo(b.monthId));

    final ledgerByMember = <String, List<MemberLedgerMonth>>{};
    for (final member in members) {
      ledgerByMember[member.id] = _ledgerService.buildMemberLedger(
        group: group,
        memberId: member.id,
        transactions: transactions,
        participationCount: member.participationCount,
      );
    }

    if (!mounted) return;
    setState(() {
      _members = members;
      _transactions = transactions;
      _liftRecords = liftRecords;
      _ledgerByMember = ledgerByMember;
      _storageRootPath = storageRootPath;
      _loading = false;
    });
  }

  MemberLedgerMonth _summaryForMemberMonth(String memberId, String monthId) {
    final rows = _ledgerByMember[memberId] ?? const <MemberLedgerMonth>[];
    for (final row in rows) {
      if (row.monthId == monthId) return row;
    }

    final baseDue = group.monthlyContributionAmount;
    return MemberLedgerMonth(
      monthId: monthId,
      baseDue: baseDue,
      carryForwardIn: 0.0,
      totalDue: baseDue,
      paidThisMonth: 0.0,
      carryForwardOut: baseDue,
      pendingAfterMonth: baseDue,
      creditAfterMonth: 0.0,
    );
  }

  List<Member> get _filteredMembers {
    var result = _members;

    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      result = result.where((member) {
        return member.name.toLowerCase().contains(query) ||
            member.phone.contains(query);
      }).toList();
    }

    if (_filter == 'Pending') {
      result = result.where((member) {
        final row = _summaryForMemberMonth(member.id, _activeMonth);
        return row.pendingAfterMonth > 0.01;
      }).toList();
    }

    return result;
  }

  int get _pendingMembersCount {
    return _members.where((member) {
      return _summaryForMemberMonth(member.id, _activeMonth).pendingAfterMonth >
          0.01;
    }).length;
  }

  int get _paidSlots {
    return _members.fold<int>(0, (sum, member) {
      final pending = _summaryForMemberMonth(
        member.id,
        _activeMonth,
      ).pendingAfterMonth;
      return pending > 0.01 ? sum : sum + member.participationCount;
    });
  }

  double get _collectedThisMonth {
    return _transactions
        .where((transaction) => transaction.monthId == _activeMonth)
        .fold<double>(0, (sum, transaction) => sum + transaction.amountPaid);
  }

  double get _totalDueThisMonth {
    return _members.fold<double>(
      0,
      (sum, member) =>
          sum + _summaryForMemberMonth(member.id, _activeMonth).totalDue,
    );
  }

  double get _pendingAmountThisMonth {
    return _members.fold<double>(
      0,
      (sum, member) =>
          sum +
          _summaryForMemberMonth(member.id, _activeMonth).pendingAfterMonth,
    );
  }

  double get _totalCollected {
    return _transactions.fold<double>(
      0,
      (sum, transaction) => sum + transaction.amountPaid,
    );
  }

  int get _usedParticipationSlots {
    return _members.fold<int>(
      0,
      (sum, member) => sum + member.participationCount,
    );
  }

  int _remainingParticipationSlots({Member? excludingMember}) {
    if (group.totalMembers <= 0) return 999;
    final used = _members.fold<int>(0, (sum, member) {
      if (member.id == excludingMember?.id) return sum;
      return sum + member.participationCount;
    });
    return group.totalMembers - used;
  }

  Future<void> _addMember() async {
    if (group.totalMembers > 0 &&
        _usedParticipationSlots >= group.totalMembers) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Slot Limit Reached'),
          content: Text(
            'This chit group was created for ${group.totalMembers} lift/payment slots. '
            'All slots are already assigned.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    final notesController = TextEditingController();
    final participationController = TextEditingController(text: '1');
    final formKey = GlobalKey<FormState>();
    final availableSlots = _remainingParticipationSlots();

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add Member'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: phoneController,
                decoration: const InputDecoration(labelText: 'Phone'),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: notesController,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: participationController,
                decoration: InputDecoration(
                  labelText: 'Participation Count',
                  helperText: 'Available slots: $availableSlots',
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  final parsed = int.tryParse(value?.trim() ?? '');
                  if (parsed == null || parsed <= 0) {
                    return 'Enter a valid count';
                  }
                  if (parsed > availableSlots) {
                    return 'Only $availableSlots slot(s) available';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );

    if (result == true) {
      final member = Member(
        groupId: group.id,
        name: nameController.text.trim(),
        phone: phoneController.text.trim(),
        notes: notesController.text.trim(),
        participationCount: int.parse(participationController.text.trim()),
      );
      await _storage.addMember(group.id, member);
      await _loadData();
    }
  }

  Future<void> _deleteMember(Member member) async {
    final hasTransactions = _transactions.any(
      (transaction) => transaction.memberId == member.id,
    );
    final hasLiftRecords = _liftRecords.any(
      (record) => record.liftedMemberId == member.id,
    );

    if (hasTransactions || hasLiftRecords) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cannot delete member with payment or lift history'),
        ),
      );
      return;
    }

    await _storage.deleteMember(group.id, member.id);
    await _loadData();

    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${member.name} removed')));
  }

  Future<void> _editMember(Member member) async {
    final nameController = TextEditingController(text: member.name);
    final phoneController = TextEditingController(text: member.phone);
    final notesController = TextEditingController(text: member.notes);
    final participationController = TextEditingController(
      text: member.participationCount.toString(),
    );
    final formKey = GlobalKey<FormState>();
    final availableSlots = _remainingParticipationSlots(
      excludingMember: member,
    );
    final maxSlots = availableSlots + member.participationCount;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit Member'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: phoneController,
                  decoration: const InputDecoration(labelText: 'Phone'),
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: participationController,
                  decoration: InputDecoration(
                    labelText: 'Participation Count',
                    helperText: 'Maximum allowed: $maxSlots',
                  ),
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    final parsed = int.tryParse(value?.trim() ?? '');
                    if (parsed == null || parsed <= 0) {
                      return 'Enter a valid count';
                    }
                    if (parsed > maxSlots) {
                      return 'Only $maxSlots slot(s) allowed';
                    }
                    final liftedMonths = _liftedMonthCountForMember(member.id);
                    if (parsed < liftedMonths) {
                      return 'Already lifted $liftedMonths time(s)';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: notesController,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final updated = member.copyWith(
        name: nameController.text.trim(),
        phone: phoneController.text.trim(),
        notes: notesController.text.trim(),
        participationCount: int.parse(participationController.text.trim()),
      );
      await _storage.updateMember(group.id, updated);
      await _loadData();
    }
  }

  Future<void> _showLiftDialog() async {
    if (_members.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add members before recording a lift')),
      );
      return;
    }

    final formKey = GlobalKey<FormState>();
    final initialRecord = _liftRecordForMonth(_activeMonth);
    final initialScheduledAmount = _liftAmountForMonth(_activeMonth);
    final initialPaidAmount = _liftPaidForMonth(_activeMonth);
    final amountController = TextEditingController(
      text: _formatEditableAmount(
        (initialScheduledAmount - initialPaidAmount) > 0
            ? initialScheduledAmount - initialPaidAmount
            : initialScheduledAmount,
      ),
    );
    final notesController = TextEditingController();

    var selectedMonth = _activeMonth;
    var selectedMemberId =
        initialRecord?.liftedMemberId ??
        _firstEligibleLiftMemberId(_activeMonth);
    var selectedLiftDate = DateTime.now();
    XFile? selectedProof;
    var saving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final monthRecords = _liftRecordsForMonth(selectedMonth);
            final assignedMemberId = monthRecords.isEmpty
                ? null
                : monthRecords.first.liftedMemberId;
            final scheduledAmount = _liftAmountForMonth(selectedMonth);
            final paidAmount = _liftPaidForMonth(selectedMonth);
            final remainingAmount = scheduledAmount - paidAmount;
            final memberOptions = _members.where((member) {
              if (assignedMemberId != null) {
                return member.id == assignedMemberId;
              }
              return _liftedMonthCountForMember(member.id) <
                  member.participationCount;
            }).toList();

            if (selectedMemberId != null &&
                !memberOptions.any((member) => member.id == selectedMemberId)) {
              selectedMemberId = memberOptions.isEmpty
                  ? null
                  : memberOptions.first.id;
            }

            Future<void> selectDate() async {
              final picked = await showDatePicker(
                context: dialogContext,
                initialDate: selectedLiftDate,
                firstDate: DateTime(2000),
                lastDate: DateTime.now(),
              );
              if (picked != null) {
                setDialogState(() {
                  selectedLiftDate = picked;
                });
              }
            }

            Future<void> pickProofImage() async {
              final picked = await _picker.pickImage(
                source: ImageSource.gallery,
                imageQuality: 85,
              );
              if (picked != null) {
                setDialogState(() {
                  selectedProof = picked;
                });
              }
            }

            String? validateLiftMember(String? value) {
              if (value == null || value.isEmpty) return 'Select a member';
              final matchingMembers = _members
                  .where((item) => item.id == value)
                  .toList();
              if (matchingMembers.isEmpty) return 'Select a member';
              final member = matchingMembers.first;
              if (assignedMemberId == null &&
                  _liftedMonthCountForMember(value) >=
                      member.participationCount) {
                return 'Lift limit reached for this member';
              }
              return null;
            }

            void changeMonth(String value) {
              final monthRecord = _liftRecordForMonth(value);
              final monthScheduledAmount = _liftAmountForMonth(value);
              final monthPaidAmount = _liftPaidForMonth(value);
              final monthRemainingAmount =
                  monthScheduledAmount - monthPaidAmount;
              setDialogState(() {
                selectedMonth = value;
                selectedMemberId =
                    monthRecord?.liftedMemberId ??
                    _firstEligibleLiftMemberId(value);
                selectedLiftDate = DateTime.now();
                amountController.text = _formatEditableAmount(
                  monthRemainingAmount > 0
                      ? monthRemainingAmount
                      : monthScheduledAmount,
                );
                notesController.clear();
                selectedProof = null;
              });
            }

            return AlertDialog(
              title: const Text('Record Lift'),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'All Month Lifts',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 220),
                        child: SingleChildScrollView(
                          child: Column(
                            children: group.months.map((monthId) {
                              final records = _liftRecordsForMonth(monthId);
                              final scheduled = _liftAmountForMonth(monthId);
                              final paid = _liftPaidForMonth(monthId);
                              final liftedMember = records.isEmpty
                                  ? '-'
                                  : _memberNameById(
                                      records.first.liftedMemberId,
                                    );
                              final isSelected = monthId == selectedMonth;

                              return InkWell(
                                onTap: () => changeMonth(monthId),
                                child: Container(
                                  width: double.infinity,
                                  margin: const EdgeInsets.only(bottom: 6),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? Colors.green.shade50
                                        : Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isSelected
                                          ? Colors.green.shade300
                                          : Colors.grey.shade300,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        formatMonthShort(monthId),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Lifted: $liftedMember',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade700,
                                        ),
                                      ),
                                      Text(
                                        'Paid ${_formatCurrency(paid)} / ${_formatCurrency(scheduled)}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color:
                                              paid + 0.01 >= scheduled &&
                                                  scheduled > 0
                                              ? Colors.green.shade700
                                              : Colors.orange.shade800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        initialValue: selectedMonth,
                        decoration: const InputDecoration(labelText: 'Month'),
                        items: group.months
                            .map(
                              (month) => DropdownMenuItem<String>(
                                value: month,
                                child: Text(formatMonth(month)),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) changeMonth(value);
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: selectedMemberId,
                        decoration: const InputDecoration(
                          labelText: 'Lifted Member',
                        ),
                        items: memberOptions
                            .map(
                              (member) => DropdownMenuItem<String>(
                                value: member.id,
                                child: Text(
                                  '${member.name} (${_liftedMonthCountForMember(member.id)}/${member.participationCount})',
                                ),
                              ),
                            )
                            .toList(),
                        validator: validateLiftMember,
                        onChanged: assignedMemberId == null
                            ? (value) {
                                setDialogState(() {
                                  selectedMemberId = value;
                                });
                              }
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: amountController,
                        decoration: InputDecoration(
                          labelText: 'Lift Payment Amount (₹)',
                          helperText:
                              'Remaining: ${_formatCurrency(remainingAmount > 0 ? remainingAmount : 0)}',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Required';
                          }
                          final amount = double.tryParse(value.trim());
                          if (amount == null || amount <= 0) {
                            return 'Enter a valid amount';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Payment Date: ${_formatDate(selectedLiftDate)}',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: selectDate,
                            child: const Text('Change'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: notesController,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                        ),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              selectedProof == null
                                  ? 'No proof selected'
                                  : selectedProof!.name,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: pickProofImage,
                            icon: const Icon(Icons.image_outlined),
                            label: const Text('Attach'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving
                      ? null
                      : () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;

                          final amount = double.parse(
                            amountController.text.trim(),
                          );
                          final memberName = _memberNameById(selectedMemberId);
                          final confirmed = await showDialog<bool>(
                            context: dialogContext,
                            builder: (confirmContext) => AlertDialog(
                              title: const Text('Confirm Lift Payment'),
                              content: Text(
                                'Save lift payment?\n'
                                'Member: $memberName\n'
                                'Month: ${formatMonth(selectedMonth)}\n'
                                'Amount: ${_formatCurrency(amount)}\n'
                                'Payment Date: ${_formatDate(selectedLiftDate)}',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(confirmContext, false),
                                  child: const Text('No'),
                                ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.pop(confirmContext, true),
                                  child: const Text('Yes, Save'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed != true) return;
                          if (!dialogContext.mounted) return;

                          setDialogState(() {
                            saving = true;
                          });

                          try {
                            var record = LiftRecord(
                              groupId: group.id,
                              monthId: selectedMonth,
                              liftedMemberId: selectedMemberId!,
                              liftAmount: amount,
                              paymentDate: selectedLiftDate,
                              notes: notesController.text.trim().isEmpty
                                  ? null
                                  : notesController.text.trim(),
                            );

                            if (selectedProof != null) {
                              final relativePath = await _storage
                                  .saveProofImage(
                                    groupId: group.id,
                                    paymentId: 'lift_${record.id}',
                                    imageFile: File(selectedProof!.path),
                                  );
                              record = record.copyWith(proofPath: relativePath);
                            }

                            await _storage.upsertLiftRecord(group.id, record);

                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext, true);
                            }
                          } catch (_) {
                            if (dialogContext.mounted) {
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                const SnackBar(
                                  content: Text('Failed to save lift payment'),
                                ),
                              );
                            }
                            setDialogState(() {
                              saving = false;
                            });
                          }
                        },
                  child: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save Lift Payment'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved == true) {
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Lift payment saved')));
    }
  }

  Future<void> _showAddTransactionDialog(
    Member member, {
    String? initialMonthId,
  }) async {
    final formKey = GlobalKey<FormState>();
    final amountController = TextEditingController();
    final notesController = TextEditingController();

    var selectedMonth = initialMonthId ?? _activeMonth;
    final initialPending = _summaryForMemberMonth(
      member.id,
      selectedMonth,
    ).pendingAfterMonth;
    if (initialPending > 0.01) {
      amountController.text = _formatEditableAmount(initialPending);
    }
    var selectedPaymentDate = DateTime.now();
    var selectedPaymentMethod = 'Cash';
    XFile? selectedProof;
    var saving = false;

    final created = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final monthSummary = _summaryForMemberMonth(
              member.id,
              selectedMonth,
            );

            Future<void> selectDate() async {
              final picked = await showDatePicker(
                context: dialogContext,
                initialDate: selectedPaymentDate,
                firstDate: DateTime(2000),
                lastDate: DateTime.now(),
              );
              if (picked != null) {
                setDialogState(() {
                  selectedPaymentDate = picked;
                });
              }
            }

            Future<void> pickProofImage() async {
              final picked = await _picker.pickImage(
                source: ImageSource.gallery,
                imageQuality: 85,
              );
              if (picked != null) {
                setDialogState(() {
                  selectedProof = picked;
                });
              }
            }

            return AlertDialog(
              title: Text('Add Payment - ${member.name}'),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: selectedMonth,
                        decoration: const InputDecoration(labelText: 'Month'),
                        items: group.months
                            .map(
                              (month) => DropdownMenuItem<String>(
                                value: month,
                                child: Text(formatMonth(month)),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value == null) return;
                          setDialogState(() {
                            selectedMonth = value;
                            final pending = _summaryForMemberMonth(
                              member.id,
                              value,
                            ).pendingAfterMonth;
                            if (pending > 0.01) {
                              amountController.text = _formatEditableAmount(
                                pending,
                              );
                            } else {
                              amountController.clear();
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.blueGrey.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Due ${_formatCurrency(monthSummary.totalDue)}  •  Carry ${_formatCurrency(monthSummary.carryForwardIn)}  •  Paid ${_formatCurrency(monthSummary.paidThisMonth)}  •  Pending ${_formatCurrency(monthSummary.pendingAfterMonth)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.blueGrey.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: amountController,
                        decoration: const InputDecoration(
                          labelText: 'Amount Paid (₹)',
                          hintText: '6000',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Required';
                          }
                          final amount = double.tryParse(value.trim());
                          if (amount == null || amount <= 0) {
                            return 'Enter a valid amount';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: selectedPaymentMethod,
                        decoration: const InputDecoration(
                          labelText: 'Payment Method',
                        ),
                        items: const [
                          DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                          DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                          DropdownMenuItem(
                            value: 'Bank Transfer',
                            child: Text('Bank Transfer'),
                          ),
                          DropdownMenuItem(
                            value: 'Cheque',
                            child: Text('Cheque'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setDialogState(() {
                            selectedPaymentMethod = value;
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Payment Date: ${_formatDate(selectedPaymentDate)}',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: selectDate,
                            child: const Text('Change'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Recorded At: ${_formatDateTime(DateTime.now())}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: notesController,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                        ),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              selectedProof == null
                                  ? 'No proof selected'
                                  : selectedProof!.name,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: pickProofImage,
                            icon: const Icon(Icons.image_outlined),
                            label: const Text('Attach'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving
                      ? null
                      : () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;

                          final amount = double.parse(
                            amountController.text.trim(),
                          );
                          final confirmed = await showDialog<bool>(
                            context: dialogContext,
                            builder: (confirmContext) => AlertDialog(
                              title: const Text('Confirm Payment'),
                              content: Text(
                                'Save payment for ${member.name}?\n'
                                'Month: ${formatMonth(selectedMonth)}\n'
                                'Amount: ${_formatCurrency(amount)}\n'
                                'Payment Date: ${_formatDate(selectedPaymentDate)}',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(confirmContext, false),
                                  child: const Text('No'),
                                ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.pop(confirmContext, true),
                                  child: const Text('Yes, Save'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed != true) return;
                          if (!dialogContext.mounted) return;

                          setDialogState(() {
                            saving = true;
                          });

                          try {
                            var transaction = Transaction(
                              groupId: group.id,
                              memberId: member.id,
                              monthId: selectedMonth,
                              amountPaid: amount,
                              paymentDate: selectedPaymentDate,
                              paymentMethod: selectedPaymentMethod,
                              notes: notesController.text.trim().isEmpty
                                  ? null
                                  : notesController.text.trim(),
                            );

                            if (selectedProof != null) {
                              final relativePath = await _storage
                                  .saveProofImage(
                                    groupId: group.id,
                                    paymentId: transaction.id,
                                    imageFile: File(selectedProof!.path),
                                  );
                              transaction = transaction.copyWith(
                                proofPath: relativePath,
                              );
                            }

                            await _storage.addTransaction(
                              group.id,
                              transaction,
                            );

                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext, true);
                            }
                          } catch (_) {
                            if (dialogContext.mounted) {
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                const SnackBar(
                                  content: Text('Failed to save payment'),
                                ),
                              );
                            }
                            setDialogState(() {
                              saving = false;
                            });
                          }
                        },
                  child: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save Payment'),
                ),
              ],
            );
          },
        );
      },
    );

    if (created == true) {
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Payment saved')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(group.name),
        actions: [
          IconButton(
            tooltip: 'Record Lift',
            onPressed: _showLiftDialog,
            icon: const Icon(Icons.payments_outlined),
          ),
          IconButton(
            tooltip: 'Local Data Location',
            onPressed: _showStoragePathDialog,
            icon: const Icon(Icons.folder_open_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      _buildTodayStrip(),
                      _buildSummary(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'Search by member name or phone...',
                            prefixIcon: const Icon(Icons.search),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            isDense: true,
                          ),
                          onChanged: (value) {
                            setState(() {
                              _searchQuery = value;
                            });
                          },
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            _filterChip('All'),
                            const SizedBox(width: 8),
                            _filterChip('Pending'),
                            const Spacer(),
                            Text(
                              '${_filteredMembers.length} members  •  $_usedParticipationSlots/${group.totalMembers} slots',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: NotificationListener<ScrollNotification>(
                          onNotification: (notification) {
                            if (notification.metrics.axis != Axis.vertical) {
                              return false;
                            }
                            final shouldCompact =
                                notification.metrics.pixels > 24;
                            if (shouldCompact != _summaryCompacted) {
                              setState(() {
                                _summaryCompacted = shouldCompact;
                              });
                            }
                            return false;
                          },
                          child: _filteredMembers.isEmpty
                              ? _buildEmptyState()
                              : ListView.builder(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  itemCount: _filteredMembers.length,
                                  itemBuilder: (context, index) {
                                    final member = _filteredMembers[index];
                                    final memberLedger =
                                        _ledgerByMember[member.id] ?? [];
                                    final memberTransactions = _transactions
                                        .where(
                                          (transaction) =>
                                              transaction.memberId == member.id,
                                        )
                                        .toList();
                                    final memberLiftRecords = _liftRecords
                                        .where(
                                          (record) =>
                                              record.liftedMemberId ==
                                              member.id,
                                        )
                                        .toList();

                                    return _MemberCard(
                                      member: member,
                                      activeMonth: _activeMonth,
                                      ledgerRows: memberLedger,
                                      memberTransactions: memberTransactions,
                                      canDelete:
                                          memberTransactions.isEmpty &&
                                          memberLiftRecords.isEmpty,
                                      onEditMember: () => _editMember(member),
                                      onDelete: () => _deleteMember(member),
                                      onAddPayment: (monthId) =>
                                          _showAddTransactionDialog(
                                            member,
                                            initialMonthId: monthId,
                                          ),
                                      onEditTransaction: (transaction) =>
                                          _showEditTransactionDialog(
                                            member: member,
                                            transaction: transaction,
                                          ),
                                      onShareReport: () =>
                                          _shareMemberLedgerReport(member),
                                    );
                                  },
                                ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addMember,
        child: const Icon(Icons.person_add),
      ),
    );
  }

  Widget _buildTodayStrip() {
    final now = DateTime.now();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.green.shade100),
      ),
      child: Row(
        children: [
          Icon(Icons.today_outlined, size: 18, color: Colors.green.shade800),
          const SizedBox(width: 8),
          Text(
            'Today: ${_formatDate(now)}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Colors.green.shade900,
            ),
          ),
          const Spacer(),
          Text(
            formatMonth(_activeMonth),
            style: TextStyle(fontSize: 13, color: Colors.green.shade900),
          ),
        ],
      ),
    );
  }

  Widget _buildSummary() {
    final totalSlots = group.totalMembers > 0
        ? group.totalMembers
        : _usedParticipationSlots;
    final progress = totalSlots == 0 ? 0.0 : _paidSlots / totalSlots;
    final activeLift = _activeLift;
    final activeLiftRecord = _activeLiftRecord;
    final liftedMemberName = _memberNameById(activeLiftRecord?.liftedMemberId);
    final activeLiftPaid = _liftPaidForMonth(_activeMonth);
    final hasLiftInfo =
        activeLiftRecord != null || (activeLift?.liftAmount ?? 0) > 0;

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      child: Card(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 8),
        child: Padding(
          padding: EdgeInsets.all(_summaryCompacted ? 12 : 18),
          child: _summaryCompacted
              ? Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_formatCurrency(_collectedThisMonth)} collected',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      'Pending ${_formatCurrency(_pendingAmountThisMonth)}',
                      style: TextStyle(
                        fontSize: 13,
                        color: _pendingAmountThisMonth > 0.01
                            ? Colors.red.shade700
                            : Colors.green.shade700,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatMonth(_activeMonth),
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${_formatCurrency(_collectedThisMonth)} collected',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Due ${_formatCurrency(_totalDueThisMonth)}   Pending ${_formatCurrency(_pendingAmountThisMonth)}',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    if (hasLiftInfo) ...[
                      const SizedBox(height: 6),
                      Text(
                        activeLiftRecord == null
                            ? 'Lift Amount: ${_formatCurrency(activeLift?.liftAmount ?? 0)}'
                            : 'Lifted: $liftedMemberName  •  Paid ${_formatCurrency(activeLiftPaid)}',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      'Local data: ${_storagePathLabel.replaceAll('\\', '/')}',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _summaryPill(
                          label: 'Paid Slots',
                          value: '$_paidSlots / $totalSlots',
                          color: Colors.green.shade700,
                        ),
                        const SizedBox(width: 8),
                        _summaryPill(
                          label: 'Pending Members',
                          value: '$_pendingMembersCount',
                          color: Colors.red.shade700,
                        ),
                        const SizedBox(width: 8),
                        _summaryPill(
                          label: 'Overall Collected',
                          value: _formatCurrency(_totalCollected),
                          color: Colors.blueGrey.shade700,
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _summaryPill({
    required String label,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: color)),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String label) {
    return FilterChip(
      label: Text(label),
      selected: _filter == label,
      onSelected: (_) {
        setState(() {
          _filter = label;
        });
      },
    );
  }

  Widget _buildEmptyState() {
    final isSearching = _searchQuery.trim().isNotEmpty;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isSearching ? Icons.search_off : Icons.people_outline,
            size: 64,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 12),
          Text(
            isSearching ? 'No matching members' : 'No members yet',
            style: TextStyle(fontSize: 16, color: Colors.grey.shade700),
          ),
          if (!isSearching)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Tap + to add the first member',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
              ),
            ),
        ],
      ),
    );
  }
}

class _MemberCard extends StatefulWidget {
  final Member member;
  final String activeMonth;
  final List<MemberLedgerMonth> ledgerRows;
  final List<Transaction> memberTransactions;
  final bool canDelete;
  final ValueChanged<String> onAddPayment;
  final ValueChanged<Transaction> onEditTransaction;
  final VoidCallback onEditMember;
  final VoidCallback onShareReport;
  final VoidCallback onDelete;

  const _MemberCard({
    required this.member,
    required this.activeMonth,
    required this.ledgerRows,
    required this.memberTransactions,
    required this.canDelete,
    required this.onAddPayment,
    required this.onEditTransaction,
    required this.onEditMember,
    required this.onShareReport,
    required this.onDelete,
  });

  @override
  State<_MemberCard> createState() => _MemberCardState();
}

class _MemberCardState extends State<_MemberCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final sortedLedger = [...widget.ledgerRows]
      ..sort((a, b) => a.monthId.compareTo(b.monthId));

    final double baseDue = sortedLedger.isNotEmpty
        ? sortedLedger.first.baseDue
        : 0.0;
    final activeRow = sortedLedger.where(
      (row) => row.monthId == widget.activeMonth,
    );
    final current = activeRow.isNotEmpty
        ? activeRow.first
        : MemberLedgerMonth(
            monthId: widget.activeMonth,
            baseDue: baseDue,
            carryForwardIn: 0.0,
            totalDue: baseDue,
            paidThisMonth: 0.0,
            carryForwardOut: baseDue,
            pendingAfterMonth: baseDue,
            creditAfterMonth: 0.0,
          );

    final monthTxCount = widget.memberTransactions
        .where((transaction) => transaction.monthId == widget.activeMonth)
        .length;

    final latestTransactions = [...widget.memberTransactions]
      ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));

    return Dismissible(
      key: ValueKey(widget.member.id),
      direction: widget.canDelete
          ? DismissDirection.endToStart
          : DismissDirection.none,
      background: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.only(right: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: Colors.red.shade400,
        ),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) async => true,
      onDismissed: (_) => widget.onDelete(),
      child: Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          onTap: () {
            setState(() {
              _expanded = !_expanded;
            });
          },
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.member.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (widget.member.phone.isNotEmpty)
                            Text(
                              widget.member.phone,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          Text(
                            'Participation: ${widget.member.participationCount}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              _ledgerChip(
                                label: 'Due',
                                value: _formatCurrency(current.totalDue),
                                color: Colors.blueGrey.shade700,
                              ),
                              _ledgerChip(
                                label: 'Paid',
                                value: _formatCurrency(current.paidThisMonth),
                                color: Colors.green.shade700,
                              ),
                              _ledgerChip(
                                label: 'Pending',
                                value: _formatCurrency(
                                  current.pendingAfterMonth,
                                ),
                                color: current.pendingAfterMonth > 0.01
                                    ? Colors.red.shade700
                                    : Colors.green.shade700,
                              ),
                              _ledgerChip(
                                label: 'Credit',
                                value: _formatCurrency(
                                  current.creditAfterMonth,
                                ),
                                color: Colors.indigo.shade700,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Edit member',
                              onPressed: widget.onEditMember,
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            if (widget.canDelete)
                              IconButton(
                                tooltip: 'Delete member',
                                onPressed: widget.onDelete,
                                icon: Icon(
                                  Icons.delete_outline,
                                  color: Colors.red.shade700,
                                ),
                              ),
                          ],
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () =>
                              widget.onAddPayment(widget.activeMonth),
                          icon: const Icon(Icons.add_card),
                          label: const Text('Add Payment'),
                        ),
                        const SizedBox(height: 6),
                        OutlinedButton.icon(
                          onPressed: widget.onShareReport,
                          icon: const Icon(Icons.share_outlined, size: 18),
                          label: const Text('PDF Share'),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$monthTxCount txn',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                    Icon(
                      _expanded
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      color: Colors.grey.shade500,
                    ),
                  ],
                ),
                AnimatedCrossFade(
                  firstChild: const SizedBox.shrink(),
                  secondChild: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Divider(color: Colors.grey.shade300),
                        const SizedBox(height: 6),
                        Text(
                          'Monthly Ledger',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...sortedLedger.map((row) {
                          final isActive = row.monthId == widget.activeMonth;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isActive
                                    ? Colors.blueGrey.shade300
                                    : Colors.grey.shade300,
                              ),
                              color: isActive
                                  ? Colors.blueGrey.shade50
                                  : Colors.white,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        formatMonthShort(row.monthId),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: Colors.grey.shade800,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Due ${_formatCurrency(row.totalDue)}  •  Paid ${_formatCurrency(row.paidThisMonth)}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade700,
                                        ),
                                      ),
                                      Text(
                                        'Carry ${_formatCurrency(row.carryForwardIn)}  •  Pending ${_formatCurrency(row.pendingAfterMonth)}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: row.pendingAfterMonth > 0.01
                                              ? Colors.red.shade700
                                              : Colors.green.shade700,
                                        ),
                                      ),
                                      if (row.creditAfterMonth > 0.01)
                                        Text(
                                          'Credit ${_formatCurrency(row.creditAfterMonth)}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.indigo.shade700,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      widget.onAddPayment(row.monthId),
                                  child: const Text('Add'),
                                ),
                              ],
                            ),
                          );
                        }),
                        const SizedBox(height: 4),
                        Text(
                          'Recent Transactions',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (latestTransactions.isEmpty)
                          Text(
                            'No transactions yet',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ...latestTransactions.take(3).map((transaction) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${_formatCurrency(transaction.amountPaid)}  •  ${formatMonthShort(transaction.monthId)}  •  Paid ${_formatDate(transaction.paymentDate)}  •  Recorded ${_formatDate(transaction.recordedAt)}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                  ),
                                  tooltip: 'Edit payment',
                                  onPressed: () =>
                                      widget.onEditTransaction(transaction),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                  crossFadeState: _expanded
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  duration: const Duration(milliseconds: 220),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _ledgerChip({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        '$label $value',
        style: TextStyle(
          fontSize: 11,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

String _formatCurrency(double amount) {
  return formatInr(amount, maxFractionDigits: 2, minFractionDigits: 0);
}

String _formatEditableAmount(double amount) {
  if (amount % 1 == 0) {
    return amount.toInt().toString();
  }
  return amount.toStringAsFixed(2);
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
