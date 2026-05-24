import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../widgets/member_card.dart';
import '../widgets/empty_state.dart';

class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key});

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  final FirebaseFirestore firestore =
      FirebaseFirestore.instance;

  final TextEditingController _searchController =
      TextEditingController();

  String _searchQuery = "";

  List<String> months = [
    "June",
    "July",
    "August",
    "September",
  ];

  String get _activeMonth {
    final now = DateTime.now();
    const monthNames = [
      "", "January", "February", "March", "April",
      "May", "June", "July", "August", "September",
      "October", "November", "December",
    ];
    String currentMonth = monthNames[now.month];
    if (months.contains(currentMonth)) {
      return currentMonth;
    }
    return months.last;
  }

  final TextEditingController nameController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();

  Future<void> _addMember() async {
    if (nameController.text.isEmpty || phoneController.text.isEmpty) {
      return;
    }

    await firestore.collection("members").add({
      "name": nameController.text.trim(),
      "phone": phoneController.text.trim(),
      "payments": {
        for (var month in months)
          month: false,
      }
    });

    if (!mounted) return;
    Navigator.pop(context);

    nameController.clear();
    phoneController.clear();
  }

  Future<void> _downloadMemberReport(Map<String, dynamic> member) async {
    final pdf = pw.Document();
    Map payments = member["payments"] ?? {};

    pdf.addPage(
      pw.Page(
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text("Member Report",
                  style: pw.TextStyle(
                      fontSize: 24, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 20),
              pw.Text("Name : ${member["name"]}"),
              pw.Text("Phone : ${member["phone"]}"),
              pw.SizedBox(height: 20),
              pw.Text("Payment History",
                  style: pw.TextStyle(
                      fontSize: 18, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 10),
              ...months.map((month) {
                bool paid = payments[month] ?? false;
                return pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 8),
                  child: pw.Text(
                      "$month : ${paid ? "Paid" : "Pending"}"),
                );
              }),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Report generated!")),
    );
  }

  void _showAddMemberDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                "Add Member",
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: nameController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: "Name",
                  prefixIcon: const Icon(Icons.person_outline),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: "Phone",
                  prefixIcon: const Icon(Icons.phone_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _addMember,
                  child: const Text(
                    "Save Member",
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Members"),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: ElevatedButton.icon(
              onPressed: _showAddMemberDialog,
              icon: const Icon(Icons.add, size: 18),
              label: const Text("Add Member"),
              style: ElevatedButton.styleFrom(
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: Column(
            children: [
              // Search bar
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) {
                    setState(() => _searchQuery = value);
                  },
                  decoration: InputDecoration(
                    hintText: "Search by name or phone...",
                    prefixIcon: Icon(Icons.search, color: Colors.grey.shade400),
                    filled: true,
                    fillColor: Colors.grey.shade100,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),

              // Member list
              Expanded(
                child: StreamBuilder(
                  stream: firestore.collection("members").snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    var docs = snapshot.data!.docs;

                    // Search filter
                    if (_searchQuery.isNotEmpty) {
                      docs = docs.where((doc) {
                        final data = doc.data();
                        final name = (data["name"] ?? "").toString().toLowerCase();
                        final phone = (data["phone"] ?? "").toString();
                        final query = _searchQuery.toLowerCase();
                        return name.contains(query) || phone.contains(query);
                      }).toList();
                    }

                    if (snapshot.data!.docs.isEmpty) {
                      return EmptyState(
                        icon: Icons.people_outline,
                        title: "No Members Yet",
                        subtitle:
                            "Tap \"Add Member\" to start managing your chit.",
                        buttonLabel: "Add Member",
                        onButtonPressed: _showAddMemberDialog,
                      );
                    }

                    if (docs.isEmpty) {
                      return const EmptyState(
                        icon: Icons.search_off,
                        title: "No Results Found",
                        subtitle: "Try a different search term.",
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      itemCount: docs.length,
                      itemBuilder: (context, index) {
                        final doc = docs[index];
                        final member = {
                          "id": doc.id,
                          ...doc.data(),
                        };

                        return MemberCard(
                          member: member,
                          months: months,
                          activeMonth: _activeMonth,
                          onTogglePayment: (month) async {
                            Map payments = member["payments"];
                            payments[month] =
                                !(payments[month] ?? false);
                            await firestore
                                .collection("members")
                                .doc(member["id"])
                                .update({"payments": payments});
                          },
                          onDelete: () async {
                            await firestore
                                .collection("members")
                                .doc(member["id"])
                                .delete();
                          },
                          onDownload: () {
                            _downloadMemberReport(member);
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
