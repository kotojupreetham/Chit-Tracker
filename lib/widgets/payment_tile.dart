import 'package:flutter/material.dart';

class PaymentTile extends StatelessWidget {
  const PaymentTile({super.key});

  @override
  Widget build(BuildContext context) {
    return const ListTile(
      title: Text("Payment #123"),
      subtitle: Text("Amount: ₹5,000"),
      trailing: Icon(Icons.check_circle, color: Colors.green),
    );
  }
}
