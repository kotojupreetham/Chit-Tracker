import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path_provider/path_provider.dart';

import '../models/app_config.dart';
import '../models/chit_group.dart';
import '../models/lift_record.dart';
import '../models/member_model.dart';
import '../models/monthly_cycle.dart';
import '../models/payment_model.dart';
import '../models/transaction_model.dart';

/// Primary data layer. All reads/writes go through local JSON files.
/// Firebase is optional and not used here.
///
/// Storage layout:
/// {appDocDir}/chitty/
/// ├── app_config.json
/// ├── groups/
/// │   └── {groupId}/
/// │       ├── group.json
/// │       ├── members.json
/// │       ├── transactions.json
/// │       ├── monthly_cycles.json
/// │       ├── lift_records.json
/// │       ├── payments.json (legacy compatibility)
/// │       ├── proofs/
/// │       └── exports/
/// └── backups/
class LocalStorageService {
  Future<String> get _rootPath async {
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}/chitty';
  }

  Future<String> getStorageRootPath() async {
    return _rootPath;
  }

  // ── Directory helpers ─────────────────────────────────────────

  Future<Directory> _ensureDir(String path) async {
    final dir = Directory(path);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<String> _groupDir(String groupId) async {
    final root = await _rootPath;
    final path = '$root/groups/$groupId';
    await _ensureDir(path);
    return path;
  }

  Future<String> _proofsDir(String groupId) async {
    final groupPath = await _groupDir(groupId);
    final path = '$groupPath/proofs';
    await _ensureDir(path);
    return path;
  }

  Future<String> _exportsDir(String groupId) async {
    final groupPath = await _groupDir(groupId);
    final path = '$groupPath/exports';
    await _ensureDir(path);
    return path;
  }

  Future<String> _backupsDir() async {
    final root = await _rootPath;
    final path = '$root/backups';
    await _ensureDir(path);
    return path;
  }

  /// Initialize root directories on first launch.
  Future<void> initialize() async {
    final root = await _rootPath;
    await _ensureDir(root);
    await _ensureDir('$root/groups');
    await _ensureDir('$root/backups');
  }

  // ── Generic JSON read/write ───────────────────────────────────

  Future<void> _writeJson(String filePath, dynamic data) async {
    final file = File(filePath);
    final jsonString = const JsonEncoder.withIndent('  ').convert(data);
    await file.writeAsString(jsonString);
  }

  Future<dynamic> _readJson(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) return null;
    final contents = await file.readAsString();
    if (contents.trim().isEmpty) return null;
    return jsonDecode(contents);
  }

  // ── ChitGroup CRUD ────────────────────────────────────────────

  Future<void> saveGroup(ChitGroup group) async {
    final dir = await _groupDir(group.id);
    await _writeJson('$dir/group.json', group.toJson());
  }

  Future<ChitGroup?> loadGroup(String groupId) async {
    final dir = await _groupDir(groupId);
    final data = await _readJson('$dir/group.json');
    if (data == null) return null;
    return ChitGroup.fromJson(data as Map<String, dynamic>);
  }

  Future<List<ChitGroup>> loadAllGroups() async {
    final root = await _rootPath;
    final groupsDir = Directory('$root/groups');
    if (!await groupsDir.exists()) return [];

    final groups = <ChitGroup>[];
    await for (final entity in groupsDir.list()) {
      if (entity is Directory) {
        final groupFile = File('${entity.path}/group.json');
        if (await groupFile.exists()) {
          final data = jsonDecode(await groupFile.readAsString());
          groups.add(ChitGroup.fromJson(data as Map<String, dynamic>));
        }
      }
    }

    groups.sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return groups;
  }

  Future<void> deleteGroup(String groupId) async {
    final root = await _rootPath;
    final dir = Directory('$root/groups/$groupId');
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  // ── Member CRUD ───────────────────────────────────────────────

  Future<void> saveMembers(String groupId, List<Member> members) async {
    final dir = await _groupDir(groupId);
    final jsonList = members.map((m) => m.toJson()).toList();
    await _writeJson('$dir/members.json', jsonList);
  }

  Future<List<Member>> loadMembers(String groupId) async {
    final dir = await _groupDir(groupId);
    final data = await _readJson('$dir/members.json');
    if (data == null) return [];
    return (data as List)
        .map((m) => Member.fromJson(m as Map<String, dynamic>))
        .toList();
  }

  Future<void> addMember(String groupId, Member member) async {
    final members = await loadMembers(groupId);
    members.add(member);
    await saveMembers(groupId, members);
  }

  Future<void> updateMember(String groupId, Member updated) async {
    final members = await loadMembers(groupId);
    final index = members.indexWhere((m) => m.id == updated.id);
    if (index != -1) {
      members[index] = updated;
      await saveMembers(groupId, members);
    }
  }

  Future<void> deleteMember(String groupId, String memberId) async {
    final members = await loadMembers(groupId);
    members.removeWhere((m) => m.id == memberId);
    await saveMembers(groupId, members);

    final payments = await loadPayments(groupId);
    payments.removeWhere((p) => p.memberId == memberId);
    await savePayments(groupId, payments);

    final transactions = await loadTransactions(groupId);
    transactions.removeWhere((t) => t.memberId == memberId);
    await saveTransactions(groupId, transactions);

    final liftRecords = await loadLiftRecords(groupId);
    liftRecords.removeWhere((l) => l.liftedMemberId == memberId);
    await saveLiftRecords(groupId, liftRecords);
  }

  // ── MonthlyCycle CRUD ─────────────────────────────────────────

  Future<void> saveMonthlyCycles(String groupId, List<MonthlyCycle> cycles) async {
    final dir = await _groupDir(groupId);
    await _writeJson(
      '$dir/monthly_cycles.json',
      cycles.map((c) => c.toJson()).toList(),
    );
  }

  Future<List<MonthlyCycle>> loadMonthlyCycles(String groupId) async {
    final dir = await _groupDir(groupId);
    final data = await _readJson('$dir/monthly_cycles.json');
    if (data == null) return [];
    return (data as List)
        .map((c) => MonthlyCycle.fromJson(c as Map<String, dynamic>))
        .toList();
  }

  Future<void> upsertMonthlyCycle(String groupId, MonthlyCycle cycle) async {
    final cycles = await loadMonthlyCycles(groupId);
    final index = cycles.indexWhere((c) => c.id == cycle.id);
    if (index == -1) {
      cycles.add(cycle);
    } else {
      cycles[index] = cycle;
    }
    await saveMonthlyCycles(groupId, cycles);
  }

  // ── Transaction CRUD (new ledger source of truth) ────────────

  Future<void> saveTransactions(String groupId, List<Transaction> transactions) async {
    final dir = await _groupDir(groupId);
    await _writeJson(
      '$dir/transactions.json',
      transactions.map((t) => t.toJson()).toList(),
    );
  }

  Future<List<Transaction>> loadTransactions(String groupId) async {
    final dir = await _groupDir(groupId);
    final data = await _readJson('$dir/transactions.json');
    if (data != null) {
      return (data as List)
          .map((t) => Transaction.fromJson(t as Map<String, dynamic>))
          .toList();
    }

    // One-time compatibility fallback: migrate from legacy payments.json
    final legacyData = await _readJson('$dir/payments.json');
    if (legacyData == null) return [];

    final legacyPayments = (legacyData as List)
        .map((p) => Payment.fromJson(p as Map<String, dynamic>))
        .toList();
    final migrated = legacyPayments.map(_paymentToTransaction).toList();
    if (migrated.isNotEmpty) {
      await saveTransactions(groupId, migrated);
    }
    return migrated;
  }

  Future<void> addTransaction(String groupId, Transaction transaction) async {
    final transactions = await loadTransactions(groupId);
    transactions.add(transaction);
    await saveTransactions(groupId, transactions);
  }

  Future<void> updateTransaction(String groupId, Transaction updated) async {
    final transactions = await loadTransactions(groupId);
    final index = transactions.indexWhere((t) => t.id == updated.id);
    if (index != -1) {
      transactions[index] = updated;
      await saveTransactions(groupId, transactions);
    }
  }

  Future<void> deleteTransaction(String groupId, String transactionId) async {
    final transactions = await loadTransactions(groupId);
    transactions.removeWhere((t) => t.id == transactionId);
    await saveTransactions(groupId, transactions);
  }

  // ── LiftRecord CRUD ───────────────────────────────────────────

  Future<void> saveLiftRecords(String groupId, List<LiftRecord> records) async {
    final dir = await _groupDir(groupId);
    await _writeJson(
      '$dir/lift_records.json',
      records.map((r) => r.toJson()).toList(),
    );
  }

  Future<List<LiftRecord>> loadLiftRecords(String groupId) async {
    final dir = await _groupDir(groupId);
    final data = await _readJson('$dir/lift_records.json');
    if (data == null) return [];
    return (data as List)
        .map((r) => LiftRecord.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<void> upsertLiftRecord(String groupId, LiftRecord record) async {
    final records = await loadLiftRecords(groupId);
    final index = records.indexWhere((r) => r.id == record.id);
    if (index == -1) {
      records.add(record);
    } else {
      records[index] = record;
    }
    await saveLiftRecords(groupId, records);
  }

  // ── Legacy Payment CRUD (compatibility during migration) ─────

  Future<void> savePayments(String groupId, List<Payment> payments) async {
    final dir = await _groupDir(groupId);
    await _writeJson(
      '$dir/payments.json',
      payments.map((p) => p.toJson()).toList(),
    );

    final transactions = payments.map(_paymentToTransaction).toList();
    await saveTransactions(groupId, transactions);
  }

  Future<List<Payment>> loadPayments(String groupId) async {
    final dir = await _groupDir(groupId);
    final data = await _readJson('$dir/payments.json');
    if (data != null) {
      return (data as List)
          .map((p) => Payment.fromJson(p as Map<String, dynamic>))
          .toList();
    }

    final transactions = await loadTransactions(groupId);
    return _aggregateTransactionsAsPayments(transactions);
  }

  Future<void> togglePayment({
    required String groupId,
    required String memberId,
    required String month,
    required double amountPaid,
    String paymentMethod = 'Cash',
    String? notes,
  }) async {
    final payments = await loadPayments(groupId);
    final index = payments.indexWhere(
      (p) => p.memberId == memberId && p.month == month,
    );

    if (index != -1) {
      final existing = payments[index];
      final nextPaid = !existing.isPaid;
      payments[index] = existing.copyWith(
        isPaid: nextPaid,
        amountPaid: nextPaid ? amountPaid : 0,
        paidDate: nextPaid ? DateTime.now() : null,
      );
    } else {
      payments.add(Payment(
        groupId: groupId,
        memberId: memberId,
        month: month,
        isPaid: true,
        amountPaid: amountPaid,
        paidDate: DateTime.now(),
        paymentMethod: paymentMethod,
        notes: notes,
      ));
    }

    await savePayments(groupId, payments);
  }

  /// Attach a proof image to an existing payment.
  Future<void> attachProof({
    required String groupId,
    required String paymentId,
    required File imageFile,
  }) async {
    final relativePath = await saveProofImage(
      groupId: groupId,
      paymentId: paymentId,
      imageFile: imageFile,
    );

    final payments = await loadPayments(groupId);
    final index = payments.indexWhere((p) => p.id == paymentId);
    if (index != -1) {
      payments[index] = payments[index].copyWith(proofImagePath: relativePath);
      await savePayments(groupId, payments);
    }
  }

  // ── Proof Images ──────────────────────────────────────────────

  Future<String> saveProofImage({
    required String groupId,
    required String paymentId,
    required File imageFile,
  }) async {
    final proofsPath = await _proofsDir(groupId);
    final extension = imageFile.path.split('.').last;
    final destPath = '$proofsPath/$paymentId.$extension';
    await imageFile.copy(destPath);
    return 'proofs/$paymentId.$extension';
  }

  Future<File?> getProofImage(String groupId, String relativePath) async {
    final dir = await _groupDir(groupId);
    final file = File('$dir/$relativePath');
    if (await file.exists()) return file;
    return null;
  }

  // ── Exports directory ─────────────────────────────────────────

  Future<String> getExportsPath(String groupId) async {
    return _exportsDir(groupId);
  }

  // ── AppConfig ─────────────────────────────────────────────────

  Future<void> saveConfig(AppConfig config) async {
    final root = await _rootPath;
    await _writeJson('$root/app_config.json', config.toJson());
  }

  Future<AppConfig> loadConfig() async {
    final root = await _rootPath;
    final data = await _readJson('$root/app_config.json');
    if (data == null) return AppConfig();
    return AppConfig.fromJson(data as Map<String, dynamic>);
  }

  // ── Backup / Restore (ZIP-based) ──────────────────────────────

  /// Creates a full ZIP backup of all groups including JSON + proofs + exports.
  /// Returns the backup file path.
  Future<String> createBackup() async {
    final archive = Archive();
    final groups = await loadAllGroups();
    final root = await _rootPath;

    for (final group in groups) {
      final groupPath = '$root/groups/${group.id}';
      final groupDir = Directory(groupPath);
      if (await groupDir.exists()) {
        await for (final entity in groupDir.list(recursive: true)) {
          if (entity is File) {
            final relativePath = entity.path
                .replaceAll('\\', '/')
                .replaceFirst('${root.replaceAll('\\', '/')}/', '');
            final bytes = await entity.readAsBytes();
            archive.addFile(ArchiveFile(relativePath, bytes.length, bytes));
          }
        }
      }
    }

    final configFile = File('$root/app_config.json');
    if (await configFile.exists()) {
      final bytes = await configFile.readAsBytes();
      archive.addFile(ArchiveFile('app_config.json', bytes.length, bytes));
    }

    final backupsPath = await _backupsDir();
    final timestamp =
        DateTime.now().toIso8601String().replaceAll(':', '-').substring(0, 19);
    final zipPath = '$backupsPath/chitty_backup_$timestamp.zip';

    final zipBytes = ZipEncoder().encode(archive);
    await File(zipPath).writeAsBytes(zipBytes);

    final config = await loadConfig();
    await saveConfig(config.copyWith(lastBackupDate: DateTime.now()));

    return zipPath;
  }

  /// Restores all data from a ZIP backup file.
  Future<void> restoreBackup(File backupFile) async {
    final bytes = await backupFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);
    final root = await _rootPath;

    for (final file in archive) {
      final outputPath = '$root/${file.name}';
      if (file.isFile) {
        final outFile = File(outputPath);
        await outFile.create(recursive: true);
        await outFile.writeAsBytes(file.content as List<int>);
      } else {
        await Directory(outputPath).create(recursive: true);
      }
    }
  }

  Transaction _paymentToTransaction(Payment payment) {
    final paymentDate = payment.paidDate ?? DateTime.now();
    return Transaction(
      id: payment.id,
      groupId: payment.groupId,
      memberId: payment.memberId,
      monthId: payment.month,
      amountPaid: payment.amountPaid,
      paymentDate: paymentDate,
      recordedAt: paymentDate,
      proofPath: payment.proofImagePath,
      paymentMethod: payment.paymentMethod,
      notes: payment.notes,
    );
  }

  List<Payment> _aggregateTransactionsAsPayments(List<Transaction> transactions) {
    final grouped = <String, List<Transaction>>{};
    for (final tx in transactions) {
      final key = '${tx.memberId}|${tx.monthId}';
      grouped.putIfAbsent(key, () => <Transaction>[]).add(tx);
    }

    final result = <Payment>[];
    for (final entries in grouped.values) {
      if (entries.isEmpty) continue;
      final first = entries.first;
      final total = entries.fold<double>(0, (sum, t) => sum + t.amountPaid);

      entries.sort((a, b) => a.paymentDate.compareTo(b.paymentDate));
      final latestDate = entries.last.paymentDate;

      final methods = entries.map((e) => e.paymentMethod).toSet();

      result.add(Payment(
        id: first.id,
        groupId: first.groupId,
        memberId: first.memberId,
        month: first.monthId,
        isPaid: total > 0,
        amountPaid: total,
        paidDate: latestDate,
        paymentMethod: methods.length > 1 ? 'Mixed' : first.paymentMethod,
        proofImagePath: first.proofPath,
        notes: first.notes,
      ));
    }

    result.sort((a, b) {
      final monthCmp = a.month.compareTo(b.month);
      if (monthCmp != 0) return monthCmp;
      return a.memberId.compareTo(b.memberId);
    });

    return result;
  }
}
