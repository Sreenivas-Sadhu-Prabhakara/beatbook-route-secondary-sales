import 'package:flutter/material.dart';

import 'common.dart';
import 'owner_tab.dart';
import 'setup_tab.dart';
import 'today_tab.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int? _tab;

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    // A book with no beats yet opens on Setup.
    final tab = _tab ?? (store.book.beats.isEmpty ? 2 : 0);
    final warning = store.warning;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          store.book.distributor.isEmpty
              ? 'BeatBook'
              : 'BeatBook · ${store.book.distributor}',
        ),
      ),
      body: Column(
        children: [
          if (warning != null)
            MaterialBanner(
              content: Text(warning),
              leading: const Icon(Icons.warning_amber),
              actions: const [SizedBox.shrink()],
            ),
          Expanded(
            child: switch (tab) {
              0 => const TodayTab(),
              1 => const OwnerTab(),
              _ => const SetupTab(),
            },
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.route), label: 'Today'),
          NavigationDestination(icon: Icon(Icons.insights), label: 'Owner'),
          NavigationDestination(icon: Icon(Icons.tune), label: 'Setup'),
        ],
      ),
    );
  }
}
