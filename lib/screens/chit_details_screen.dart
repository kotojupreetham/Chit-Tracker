import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ChitDetailsScreen extends StatelessWidget {
  const ChitDetailsScreen({super.key});

  String get _activeMonth {
    final now = DateTime.now();
    const monthNames = [
      "", "January", "February", "March", "April",
      "May", "June", "July", "August", "September",
      "October", "November", "December",
    ];
    return monthNames[now.month];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Chit Details")),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: StreamBuilder(
            stream: FirebaseFirestore.instance
                .collection("members")
                .snapshots(),
            builder: (context, snapshot) {
              int totalMembers = 0;
              int paidCount = 0;
              double chitAmount = 10000;

              if (snapshot.hasData) {
                totalMembers = snapshot.data!.docs.length;
                paidCount = snapshot.data!.docs.where((doc) {
                  Map payments = doc.data()["payments"] ?? {};
                  return payments[_activeMonth] == true;
                }).length;
              }

              double totalCollected = paidCount * chitAmount;
              double totalExpected = totalMembers * chitAmount;

              return ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  _detailTile(
                    icon: Icons.calendar_month,
                    label: "Current Active Month",
                    value: _activeMonth,
                    color: Colors.blue,
                  ),
                  _detailTile(
                    icon: Icons.people,
                    label: "Total Members",
                    value: totalMembers.toString(),
                    color: Colors.green,
                  ),
                  _detailTile(
                    icon: Icons.monetization_on,
                    label: "Monthly Amount per Member",
                    value: "₹${chitAmount.toInt()}",
                    color: Colors.orange,
                  ),
                  _detailTile(
                    icon: Icons.account_balance_wallet,
                    label: "Total Expected",
                    value: "₹${totalExpected.toInt()}",
                    color: Colors.purple,
                  ),
                  _detailTile(
                    icon: Icons.check_circle,
                    label: "Collected ($paidCount paid)",
                    value: "₹${totalCollected.toInt()}",
                    color: Colors.green,
                  ),
                  _detailTile(
                    icon: Icons.pending_actions,
                    label: "Pending (${totalMembers - paidCount} members)",
                    value: "₹${((totalMembers - paidCount) * chitAmount).toInt()}",
                    color: Colors.red,
                  ),
                  const SizedBox(height: 24),
                  if (totalMembers > 0)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Collection Progress",
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            const SizedBox(height: 16),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: totalMembers > 0
                                    ? paidCount / totalMembers
                                    : 0,
                                minHeight: 12,
                                backgroundColor: Colors.grey.shade200,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.green.shade600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              "${(paidCount / (totalMembers > 0 ? totalMembers : 1) * 100).toStringAsFixed(0)}% collected",
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _detailTile({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 8,
        ),
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.1),
          child: Icon(icon, color: color, size: 22),
        ),
        title: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: Colors.grey.shade600,
          ),
        ),
        trailing: Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ),
    );
  }
}
