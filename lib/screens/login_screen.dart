import 'package:flutter/material.dart';
import '../animations/page_transition.dart';
import 'groups_screen.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Login")),
      body: Center(
        child: ElevatedButton(
          onPressed: () {
            Navigator.pushReplacement(
              context,
              createBottomUpRoute(const GroupsScreen()),
            );
          },
          child: const Text("Login"),
        ),
      ),
    );
  }
}
