import 'package:flutter/material.dart';

/// Plan ahead: planned amounts per category for upcoming months.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Plan')),
        body: const SizedBox.shrink(),
      );
}
