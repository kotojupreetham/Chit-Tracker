import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/chit_group.dart';
import '../services/sync_service.dart';
import '../utils/number_format.dart';
import '../animations/page_transition.dart';
import 'dashboard_screen.dart';

/// Home screen — list of all chit groups with group switcher.
/// The app identity is "current active chit group", not member list.
class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  final SyncService _storage = SyncService();
  List<ChitGroup> _groups = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadGroups();
  }

  Future<void> _loadGroups() async {
    await _storage.initialize();
    final groups = await _storage.loadAllGroups();
    setState(() {
      _groups = groups;
      _loading = false;
    });
  }

  void _openGroup(ChitGroup group) {
    Navigator.push(
      context,
      createBottomUpRoute(DashboardScreen(group: group)),
    ).then((_) => _loadGroups()); // Refresh on return
  }

  Future<void> _createGroup() async {
    final result = await showDialog<ChitGroup>(
      context: context,
      builder: (context) => const _CreateGroupDialog(),
    );
    if (result != null) {
      await _storage.saveGroup(result);
      _loadGroups();
    }
  }

  Future<void> _deleteGroup(ChitGroup group) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Group"),
        content: Text(
          "Delete \"${group.name}\" and all its data?\n\nThis cannot be undone.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text("Delete"),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _storage.deleteGroup(group.id);
      _loadGroups();
    }
  }

  Future<bool> _confirmAppExit() async {
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Quit Chitty?'),
        content: const Text('Do you want to quit the app?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );
    return shouldExit ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldExit = await _confirmAppExit();
        if (shouldExit) {
          await SystemNavigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text("Chitty")),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _groups.isEmpty
                  ? _buildEmptyState()
                  : _buildGroupList(),
            ),
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _createGroup,
          icon: const Icon(Icons.add),
          label: const Text("New Group"),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.group_work_outlined,
            size: 80,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            "No Chit Groups",
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "Create your first chit group to get started",
            style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _groups.length,
      itemBuilder: (context, index) {
        final group = _groups[index];
        return _GroupCard(
          group: group,
          onTap: () => _openGroup(group),
          onDelete: () => _deleteGroup(group),
        );
      },
    );
  }
}

// ── Group Card ──────────────────────────────────────────────────

class _GroupCard extends StatelessWidget {
  final ChitGroup group;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _GroupCard({
    required this.group,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Status indicator
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: group.isActive ? Colors.green : Colors.grey,
                ),
              ),
              const SizedBox(width: 16),

              // Group info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "${formatInr(group.monthlyAmount, maxFractionDigits: 0)} / month  •  ${group.months.length} months",
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    if (!group.isActive)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          "Completed",
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Arrow + delete
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline, color: Colors.red, size: 20),
                        SizedBox(width: 8),
                        Text("Delete", style: TextStyle(color: Colors.red)),
                      ],
                    ),
                  ),
                ],
              ),

              const Icon(Icons.chevron_right, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Create Group Dialog ─────────────────────────────────────────

class _CreateGroupDialog extends StatefulWidget {
  const _CreateGroupDialog();

  @override
  State<_CreateGroupDialog> createState() => _CreateGroupDialogState();
}

class _CreateGroupDialogState extends State<_CreateGroupDialog> {
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _memberCountController = TextEditingController();
  Map<String, TextEditingController> _liftAmountControllers = {};

  int _startYear = DateTime.now().year;
  int _startMonth = DateTime.now().month;
  int _endYear = DateTime.now().year;
  int _endMonth = DateTime.now().month + 3 > 12
      ? (DateTime.now().month + 3) - 12
      : DateTime.now().month + 3;

  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _memberCountController.dispose();
    for (final controller in _liftAmountControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Default end year wraps if months overflow
    if (DateTime.now().month + 3 > 12) {
      _endYear = DateTime.now().year + 1;
    }
    _syncLiftAmountControllers();
  }

  void _syncLiftAmountControllers() {
    final months = _generateMonths();
    final previous = Map<String, TextEditingController>.from(
      _liftAmountControllers,
    );
    final next = <String, TextEditingController>{};

    for (final monthId in months) {
      final existing = previous.remove(monthId);
      next[monthId] = existing ?? TextEditingController(text: '0');
    }

    for (final controller in previous.values) {
      controller.dispose();
    }

    _liftAmountControllers = next;
  }

  List<String> _generateMonths() {
    final months = <String>[];
    var year = _startYear;
    var month = _startMonth;
    final endDate = DateTime(_endYear, _endMonth);

    while (DateTime(year, month).isBefore(endDate) ||
        (year == _endYear && month == _endMonth)) {
      months.add('$year-${month.toString().padLeft(2, '0')}');
      month++;
      if (month > 12) {
        month = 1;
        year++;
      }
      // Safety: prevent infinite loop
      if (months.length > 60) break;
    }
    return months;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("Create Chit Group"),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: "Group Name",
                  hintText: "Family Chit 2026",
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? "Required" : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _amountController,
                decoration: const InputDecoration(
                  labelText: "Monthly Amount (₹)",
                  hintText: "10000",
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return "Required";
                  if (double.tryParse(v) == null) return "Enter a number";
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _memberCountController,
                decoration: const InputDecoration(
                  labelText: "Total Members",
                  hintText: "13",
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return "Required";
                  final parsed = int.tryParse(v.trim());
                  if (parsed == null || parsed <= 0) {
                    return "Enter a valid member count";
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              Text(
                "Start Month",
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _startMonth,
                      items: List.generate(12, (i) {
                        return DropdownMenuItem(
                          value: i + 1,
                          child: Text(_monthName(i + 1)),
                        );
                      }),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _startMonth = v;
                          _syncLiftAmountControllers();
                        });
                      },
                      decoration: const InputDecoration(
                        labelText: "Month",
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _startYear,
                      items: List.generate(5, (i) {
                        final y = DateTime.now().year + i;
                        return DropdownMenuItem(value: y, child: Text("$y"));
                      }),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _startYear = v;
                          _syncLiftAmountControllers();
                        });
                      },
                      decoration: const InputDecoration(
                        labelText: "Year",
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                "End Month",
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _endMonth,
                      items: List.generate(12, (i) {
                        return DropdownMenuItem(
                          value: i + 1,
                          child: Text(_monthName(i + 1)),
                        );
                      }),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _endMonth = v;
                          _syncLiftAmountControllers();
                        });
                      },
                      decoration: const InputDecoration(
                        labelText: "Month",
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _endYear,
                      items: List.generate(5, (i) {
                        final y = DateTime.now().year + i;
                        return DropdownMenuItem(value: y, child: Text("$y"));
                      }),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _endYear = v;
                          _syncLiftAmountControllers();
                        });
                      },
                      decoration: const InputDecoration(
                        labelText: "Year",
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                "Month-wise Lift Amount",
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 8),
              if (_liftAmountControllers.isEmpty)
                Text(
                  "Choose a valid start and end month range first.",
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ..._liftAmountControllers.entries.map((entry) {
                final monthId = entry.key;
                final controller = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextFormField(
                    controller: controller,
                    decoration: InputDecoration(
                      labelText: "${formatMonth(monthId)} Lift Amount (₹)",
                      hintText: "0",
                      isDense: true,
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return "Enter amount";
                      }
                      final parsed = double.tryParse(value.trim());
                      if (parsed == null || parsed < 0) {
                        return "Enter a valid amount";
                      }
                      return null;
                    },
                  ),
                );
              }),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              final months = _generateMonths();
              if (months.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("End month must be after start month"),
                  ),
                );
                return;
              }
              final group = ChitGroup(
                name: _nameController.text.trim(),
                monthlyAmount: double.parse(_amountController.text.trim()),
                totalMembers: int.parse(_memberCountController.text.trim()),
                liftingSchedule: months
                    .map(
                      (monthId) => LiftingScheduleEntry(
                        monthId: monthId,
                        liftAmount:
                            double.tryParse(
                              _liftAmountControllers[monthId]?.text.trim() ??
                                  '0',
                            ) ??
                            0,
                      ),
                    )
                    .toList(),
                months: months,
              );
              Navigator.pop(context, group);
            }
          },
          child: const Text("Create"),
        ),
      ],
    );
  }

  String _monthName(int month) {
    const names = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return names[month];
  }
}
