import 'package:flutter/material.dart';
import '../widgets/payment_tile.dart';

class PaymentsScreen extends StatelessWidget {
  const PaymentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Payments")),
      body: ListView(
        children: const [
          PaymentTile(),
          PaymentTile(),
        ],
      ),
    );
  }
}
