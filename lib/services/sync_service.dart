import 'dart:developer' as developer;
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';

import '../models/chit_group.dart';
import '../models/lift_record.dart';
import '../models/app_config.dart';
import '../models/member_model.dart';
import '../models/monthly_cycle.dart';
import '../models/payment_model.dart';
import '../models/transaction_model.dart';
import 'firestore_service.dart';
import 'local_storage_service.dart';

/// Wraps LocalStorageService and automatically syncs data to Firestore.
///
/// Write path:  Screen → SyncService → LocalStorage (immediate) + Firestore (background)
/// Read path:   Screen → SyncService → LocalStorage only (always local-first)
///
/// Images/proofs are NOT synced — only JSON data.
/// If Firestore is unavailable, local writes still succeed silently.
class SyncService {
  final LocalStorageService _local = LocalStorageService();
  FirestoreService? _firestore;

  SyncService() {
    _initFirestore();
  }

  void _initFirestore() {
    try {
      // Only create FirestoreService if Firebase is already initialized
      Firebase.app(); // throws if not initialized
      _firestore = FirestoreService();
    } catch (_) {
      _firestore = null;
      developer.log('SyncService: Firebase not available, running offline-only');
    }
  }

  /// Whether cloud sync is currently available.
  bool get isSyncAvailable => _firestore != null;

  // ── Passthrough reads (always local) ──────────────────────────

  Future<void> initialize() => _local.initialize();
  Future<String> getStorageRootPath() => _local.getStorageRootPath();
  Future<List<ChitGroup>> loadAllGroups() => _local.loadAllGroups();
  Future<ChitGroup?> loadGroup(String groupId) => _local.loadGroup(groupId);
  Future<List<Member>> loadMembers(String groupId) => _local.loadMembers(groupId);
  Future<List<Payment>> loadPayments(String groupId) => _local.loadPayments(groupId);
  Future<List<Transaction>> loadTransactions(String groupId) => _local.loadTransactions(groupId);
  Future<List<MonthlyCycle>> loadMonthlyCycles(String groupId) => _local.loadMonthlyCycles(groupId);
  Future<List<LiftRecord>> loadLiftRecords(String groupId) => _local.loadLiftRecords(groupId);
  Future<String> getExportsPath(String groupId) => _local.getExportsPath(groupId);

  // ── Config (local-only, no sync needed) ───────────────────────

  Future<void> saveConfig(AppConfig config) => _local.saveConfig(config);
  Future<AppConfig> loadConfig() => _local.loadConfig();

  // ── Backup (local-only) ───────────────────────────────────────

  Future<String> createBackup() => _local.createBackup();
  Future<void> restoreBackup(File file) => _local.restoreBackup(file);

  // ── Proof images (local-only, NOT synced) ─────────────────────

  Future<String> saveProofImage({
    required String groupId,
    required String paymentId,
    required File imageFile,
  }) => _local.saveProofImage(groupId: groupId, paymentId: paymentId, imageFile: imageFile);

  Future<File?> getProofImage(String groupId, String relativePath) =>
      _local.getProofImage(groupId, relativePath);

  Future<void> attachProof({
    required String groupId,
    required String paymentId,
    required File imageFile,
  }) => _local.attachProof(groupId: groupId, paymentId: paymentId, imageFile: imageFile);

  // ── Group CRUD (local + sync) ─────────────────────────────────

  Future<void> saveGroup(ChitGroup group) async {
    await _local.saveGroup(group);
    _syncInBackground(() async {
      // Full group sync: push group doc + all subcollections
      final members = await _local.loadMembers(group.id);
      final payments = await _local.loadPayments(group.id);
      final transactions = await _local.loadTransactions(group.id);
      final cycles = await _local.loadMonthlyCycles(group.id);
      final lifts = await _local.loadLiftRecords(group.id);
      await _firestore!.syncGroupToCloud(
        group: group,
        members: members,
        payments: payments,
        transactions: transactions,
        monthlyCycles: cycles,
        liftRecords: lifts,
      );
    });
  }

  Future<void> deleteGroup(String groupId) async {
    await _local.deleteGroup(groupId);
    _syncInBackground(() => _firestore!.deleteGroupFromCloud(groupId));
  }

  // ── Member CRUD (local + sync) ────────────────────────────────

  Future<void> saveMembers(String groupId, List<Member> members) async {
    await _local.saveMembers(groupId, members);
    _syncInBackground(() async {
      for (final m in members) {
        await _firestore!.syncMember(groupId, m);
      }
    });
  }

  Future<void> addMember(String groupId, Member member) async {
    await _local.addMember(groupId, member);
    _syncInBackground(() => _firestore!.syncMember(groupId, member));
  }

  Future<void> updateMember(String groupId, Member updated) async {
    await _local.updateMember(groupId, updated);
    _syncInBackground(() => _firestore!.syncMember(groupId, updated));
  }

  Future<void> deleteMember(String groupId, String memberId) async {
    await _local.deleteMember(groupId, memberId);
    _syncInBackground(() => _firestore!.deleteMemberFromCloud(groupId, memberId));
  }

  // ── Payment CRUD (local + sync) ───────────────────────────────

  Future<void> savePayments(String groupId, List<Payment> payments) async {
    await _local.savePayments(groupId, payments);
    _syncInBackground(() async {
      for (final p in payments) {
        await _firestore!.syncPayment(groupId, p);
      }
    });
  }

  Future<void> togglePayment({
    required String groupId,
    required String memberId,
    required String month,
    required double amountPaid,
    String paymentMethod = 'Cash',
    String? notes,
  }) async {
    await _local.togglePayment(
      groupId: groupId,
      memberId: memberId,
      month: month,
      amountPaid: amountPaid,
      paymentMethod: paymentMethod,
      notes: notes,
    );
    // After toggle, sync all payments for this group
    _syncInBackground(() async {
      final payments = await _local.loadPayments(groupId);
      for (final p in payments) {
        await _firestore!.syncPayment(groupId, p);
      }
    });
  }

  // ── Transaction CRUD (local + sync) ───────────────────────────

  Future<void> saveTransactions(String groupId, List<Transaction> txs) async {
    await _local.saveTransactions(groupId, txs);
    _syncInBackground(() async {
      for (final tx in txs) {
        await _firestore!.syncTransaction(groupId, tx);
      }
    });
  }

  Future<void> addTransaction(String groupId, Transaction tx) async {
    await _local.addTransaction(groupId, tx);
    _syncInBackground(() => _firestore!.syncTransaction(groupId, tx));
  }

  Future<void> updateTransaction(String groupId, Transaction updated) async {
    await _local.updateTransaction(groupId, updated);
    _syncInBackground(() => _firestore!.syncTransaction(groupId, updated));
  }

  Future<void> deleteTransaction(String groupId, String txId) async {
    await _local.deleteTransaction(groupId, txId);
    // Note: Firestore delete for individual transaction not yet implemented
    // Full re-sync would handle this; for now individual deletes are local-only
  }

  // ── MonthlyCycle CRUD (local + sync) ──────────────────────────

  Future<void> saveMonthlyCycles(String groupId, List<MonthlyCycle> cycles) async {
    await _local.saveMonthlyCycles(groupId, cycles);
    _syncInBackground(() async {
      for (final c in cycles) {
        await _firestore!.syncMonthlyCycle(groupId, c);
      }
    });
  }

  Future<void> upsertMonthlyCycle(String groupId, MonthlyCycle cycle) async {
    await _local.upsertMonthlyCycle(groupId, cycle);
    _syncInBackground(() => _firestore!.syncMonthlyCycle(groupId, cycle));
  }

  // ── LiftRecord CRUD (local + sync) ────────────────────────────

  Future<void> saveLiftRecords(String groupId, List<LiftRecord> records) async {
    await _local.saveLiftRecords(groupId, records);
    _syncInBackground(() async {
      for (final r in records) {
        await _firestore!.syncLiftRecord(groupId, r);
      }
    });
  }

  Future<void> upsertLiftRecord(String groupId, LiftRecord record) async {
    await _local.upsertLiftRecord(groupId, record);
    _syncInBackground(() => _firestore!.syncLiftRecord(groupId, record));
  }

  // ── Full group sync (manual trigger) ──────────────────────────

  /// Push all local data for a group to Firestore.
  /// Call this manually from a "Sync Now" button.
  Future<bool> syncGroupNow(String groupId) async {
    if (_firestore == null) return false;
    try {
      final group = await _local.loadGroup(groupId);
      if (group == null) return false;
      final members = await _local.loadMembers(groupId);
      final payments = await _local.loadPayments(groupId);
      final transactions = await _local.loadTransactions(groupId);
      final cycles = await _local.loadMonthlyCycles(groupId);
      final lifts = await _local.loadLiftRecords(groupId);
      await _firestore!.syncGroupToCloud(
        group: group,
        members: members,
        payments: payments,
        transactions: transactions,
        monthlyCycles: cycles,
        liftRecords: lifts,
      );
      return true;
    } catch (e) {
      developer.log('SyncService: Manual sync failed: $e');
      return false;
    }
  }

  // ── Internal ──────────────────────────────────────────────────

  /// Fire-and-forget background sync. Never blocks local operations.
  void _syncInBackground(Future<void> Function() syncFn) {
    if (_firestore == null) return;
    syncFn().catchError((e) {
      developer.log('SyncService: Background sync error: $e');
    });
  }
}
