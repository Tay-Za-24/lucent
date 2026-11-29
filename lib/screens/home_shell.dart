import 'package:flutter/material.dart';

import '../widgets/common.dart';
import '../widgets/controls.dart';
import '../widgets/pixel.dart';
import 'budgets.dart';
import 'entry_form.dart';
import 'history.dart';
import 'home.dart';
import 'settings.dart';
import 'transactions.dart';

/// Bottom navigation with the five main tabs.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    // A new month starts fresh even if the app stayed open overnight.
    _life = AppLifecycleListener(onResume: () => StoreScope.read(context).refreshMonth());
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(celebrate: _tab == 0),
      const TransactionsScreen(),
      const BudgetsScreen(),
      const HistoryScreen(),
      const SettingsScreen(),
    ];
    return Scaffold(
      body: SafeArea(child: MaxWidth(child: IndexedStack(index: _tab, children: pages))),
      floatingActionButton: _tab <= 1
          ? AddKeycap(tooltip: 'Add entry', onPressed: () => openEntryForm(context))
          : null,
      bottomNavigationBar: PixelTabBar(
        index: _tab,
        onChanged: (i) => setState(() => _tab = i),
        tabs: const [
          PixelTab(PixelIcons.home, 'Home'),
          PixelTab(PixelIcons.entries, 'Entries'),
          PixelTab(PixelIcons.budgets, 'Budgets'),
          PixelTab(PixelIcons.history, 'History'),
          PixelTab(PixelIcons.settings, 'Settings'),
        ],
      ),
    );
  }
}
