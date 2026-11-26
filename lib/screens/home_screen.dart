import 'package:flutter/material.dart';

import '../logic/crew_store.dart';
import 'crew_screen.dart';
import 'onsite_screen.dart';
import 'timesheet_screen.dart';

/// Three tabs: who's on site now, the crew list, and the weekly timesheet.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store});

  final CrewStore store;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      OnSiteScreen(store: widget.store, onAddCrew: () => setState(() => _tab = 1)),
      CrewScreen(store: widget.store),
      TimesheetScreen(store: widget.store),
    ];

    return Scaffold(
      body: SafeArea(child: IndexedStack(index: _tab, children: pages)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.how_to_reg_outlined), selectedIcon: Icon(Icons.how_to_reg), label: 'On site'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Crew'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Timesheet'),
        ],
      ),
    );
  }
}
