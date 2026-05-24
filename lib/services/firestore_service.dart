import 'package:cloud_firestore/cloud_firestore.dart' hide Transaction;

import '../models/chit_group.dart';
import '../models/lift_record.dart';
import '../models/member_model.dart';
import '../models/monthly_cycle.dart';
import '../models/payment_model.dart';
import '../models/transaction_model.dart';

/// Cloud sync layer — syncs ALL data (JSON) to Firestore.
/// Does NOT sync images/proofs (those stay local only).
///
/// Firestore structure:
/// groups/{groupId}              → ChitGroup data
///   └── members/{memberId}      → Member data
///   └── payments/{paymentId}    → Payment data
///   └── transactions/{txId}     → Transaction data
///   └── monthly_cycles/{cycleId}→ MonthlyCycle data
///   └── lift_records/{recordId} → LiftRecord data
class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ── Full Sync: Local → Cloud ──────────────────────────────────

  /// Push all data for a group to Firestore.
  /// Syncs: group, members, payments, transactions, monthly_cycles, lift_records.
  /// Does NOT sync: proof images, export PDFs.
  Future<void> syncGroupToCloud({
    required ChitGroup group,
    required List<Member> members,
    required List<Payment> payments,
    required List<Transaction> transactions,
    required List<MonthlyCycle> monthlyCycles,
    required List<LiftRecord> liftRecords,
  }) async {
    final groupRef = _firestore.collection('groups').doc(group.id);

    // Use batched writes for efficiency (max 500 ops per batch)
    final batch = _firestore.batch();

    // 1. Group document
    batch.set(groupRef, _stripProofPaths(group.toJson()));

    // 2. Members
    for (final member in members) {
      batch.set(
        groupRef.collection('members').doc(member.id),
        member.toJson(),
      );
    }

    // 3. Payments (strip proof image paths — images stay local)
    for (final payment in payments) {
      final data = payment.toJson();
      data.remove('proofImagePath'); // Don't sync image path to cloud
      batch.set(
        groupRef.collection('payments').doc(payment.id),
        data,
      );
    }

    // 4. Transactions (strip proof paths)
    for (final tx in transactions) {
      final data = tx.toJson();
      data.remove('proofPath');
      data.remove('proofImagePath');
      batch.set(
        groupRef.collection('transactions').doc(tx.id),
        data,
      );
    }

    // 5. Monthly Cycles (strip lift proof path)
    for (final cycle in monthlyCycles) {
      final data = cycle.toJson();
      data.remove('liftProofPath');
      batch.set(
        groupRef.collection('monthly_cycles').doc(cycle.id),
        data,
      );
    }

    // 6. Lift Records (strip proof path)
    for (final record in liftRecords) {
      final data = record.toJson();
      data.remove('proofPath');
      data.remove('liftProofPath');
      batch.set(
        groupRef.collection('lift_records').doc(record.id),
        data,
      );
    }

    await batch.commit();
  }

  // ── Full Sync: Cloud → Local ──────────────────────────────────

  /// Pull all data for a group from Firestore.
  /// Returns null if the group doesn't exist in Firestore.
  Future<Map<String, dynamic>?> pullGroupFromCloud(String groupId) async {
    final groupDoc =
        await _firestore.collection('groups').doc(groupId).get();
    if (!groupDoc.exists) return null;

    final groupRef = _firestore.collection('groups').doc(groupId);

    final membersSnap = await groupRef.collection('members').get();
    final paymentsSnap = await groupRef.collection('payments').get();
    final transactionsSnap = await groupRef.collection('transactions').get();
    final cyclesSnap = await groupRef.collection('monthly_cycles').get();
    final liftSnap = await groupRef.collection('lift_records').get();

    return {
      'group': ChitGroup.fromJson(groupDoc.data()!),
      'members': membersSnap.docs
          .map((doc) => Member.fromJson(doc.data()))
          .toList(),
      'payments': paymentsSnap.docs
          .map((doc) => Payment.fromJson(doc.data()))
          .toList(),
      'transactions': transactionsSnap.docs
          .map((doc) => Transaction.fromJson(doc.data()))
          .toList(),
      'monthlyCycles': cyclesSnap.docs
          .map((doc) => MonthlyCycle.fromJson(doc.data()))
          .toList(),
      'liftRecords': liftSnap.docs
          .map((doc) => LiftRecord.fromJson(doc.data()))
          .toList(),
    };
  }

  // ── List all groups from cloud ────────────────────────────────

  /// Returns all group documents from Firestore (metadata only).
  Future<List<ChitGroup>> listCloudGroups() async {
    final snapshot = await _firestore.collection('groups').get();
    return snapshot.docs
        .map((doc) => ChitGroup.fromJson(doc.data()))
        .toList();
  }

  // ── Delete group from cloud ───────────────────────────────────

  /// Deletes a group and all its subcollections from Firestore.
  Future<void> deleteGroupFromCloud(String groupId) async {
    final groupRef = _firestore.collection('groups').doc(groupId);

    // Delete subcollections
    for (final sub in ['members', 'payments', 'transactions',
                        'monthly_cycles', 'lift_records']) {
      final docs = await groupRef.collection(sub).get();
      for (final doc in docs.docs) {
        await doc.reference.delete();
      }
    }

    // Delete group document
    await groupRef.delete();
  }

  // ── Single-entity sync helpers ────────────────────────────────
  // Use these for real-time sync when individual records change.

  Future<void> syncMember(String groupId, Member member) async {
    await _firestore
        .collection('groups')
        .doc(groupId)
        .collection('members')
        .doc(member.id)
        .set(member.toJson());
  }

  Future<void> deleteMemberFromCloud(String groupId, String memberId) async {
    await _firestore
        .collection('groups')
        .doc(groupId)
        .collection('members')
        .doc(memberId)
        .delete();
  }

  Future<void> syncPayment(String groupId, Payment payment) async {
    final data = payment.toJson();
    data.remove('proofImagePath');
    await _firestore
        .collection('groups')
        .doc(groupId)
        .collection('payments')
        .doc(payment.id)
        .set(data);
  }

  Future<void> syncTransaction(String groupId, Transaction tx) async {
    final data = tx.toJson();
    data.remove('proofPath');
    data.remove('proofImagePath');
    await _firestore
        .collection('groups')
        .doc(groupId)
        .collection('transactions')
        .doc(tx.id)
        .set(data);
  }

  Future<void> syncMonthlyCycle(String groupId, MonthlyCycle cycle) async {
    final data = cycle.toJson();
    data.remove('liftProofPath');
    await _firestore
        .collection('groups')
        .doc(groupId)
        .collection('monthly_cycles')
        .doc(cycle.id)
        .set(data);
  }

  Future<void> syncLiftRecord(String groupId, LiftRecord record) async {
    final data = record.toJson();
    data.remove('proofPath');
    data.remove('liftProofPath');
    await _firestore
        .collection('groups')
        .doc(groupId)
        .collection('lift_records')
        .doc(record.id)
        .set(data);
  }

  // ── Helpers ───────────────────────────────────────────────────

  /// Remove any local file paths from group JSON before uploading.
  Map<String, dynamic> _stripProofPaths(Map<String, dynamic> json) {
    // LiftingScheduleEntry doesn't contain proof paths, so group is clean.
    // This is a safety net in case the model evolves.
    return json;
  }
}
