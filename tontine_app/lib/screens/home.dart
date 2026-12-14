import 'package:flutter/material.dart';

import '../store.dart';
import '../widgets.dart';
import 'backup_screen.dart';
import 'dashboard_screen.dart';
import 'guide_screen.dart';
import 'members_screen.dart';
import 'reports_screen.dart';
import 'settings_screen.dart';
import 'tontines_screen.dart';
import 'order_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _pages = [
    DashboardScreen(),
    MembersScreen(),
    OrderScreen(),
    ReportsScreen(),
  ];

  void _open(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: InkWell(
          onTap: () => _open(const TontinesScreen()),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(store.t.settings.name, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              CodeBadge(store.t.settings.code, onDark: true),
            ],
          ),
        ),
        toolbarHeight: 68,
        actions: [
          IconButton(
            tooltip: 'Mes tontines',
            icon: const Icon(Icons.swap_horiz),
            onPressed: () => _open(const TontinesScreen()),
          ),
          PopupMenuButton<String>(
            onSelected: (v) => switch (v) {
              'tontines' => _open(const TontinesScreen()),
              'settings' => _open(const SettingsScreen()),
              'backup' => _open(const BackupScreen()),
              _ => _open(const GuideScreen()),
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'tontines',
                child: ListTile(
                    leading: Icon(Icons.swap_horiz),
                    title: Text('Mes tontines')),
              ),
              PopupMenuItem(
                value: 'settings',
                child: ListTile(
                    leading: Icon(Icons.settings), title: Text('Paramètres')),
              ),
              PopupMenuItem(
                value: 'backup',
                child: ListTile(
                    leading: Icon(Icons.backup), title: Text('Sauvegarde')),
              ),
              PopupMenuItem(
                value: 'guide',
                child: ListTile(
                    leading: Icon(Icons.help_outline),
                    title: Text('Mode d\'emploi')),
              ),
            ],
          ),
        ],
      ),
      body: _pages[_index],
      floatingActionButton: _index == 1 && !store.t.closed
          ? FloatingActionButton.extended(
              onPressed: () {
                if (!store.canAddMember) {
                  showMessage(context,
                      'Nombre maximum de membres atteint (${store.t.settings.maxMembers}). '
                      'Augmentez-le dans les Paramètres.');
                  return;
                }
                openMemberForm(context);
              },
              icon: const Icon(Icons.person_add),
              label: const Text('Ajouter'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Accueil'),
          NavigationDestination(icon: Icon(Icons.groups), label: 'Membres'),
          NavigationDestination(
              icon: Icon(Icons.format_list_numbered), label: 'Ordre'),
          NavigationDestination(icon: Icon(Icons.summarize), label: 'Rapports'),
        ],
      ),
    );
  }
}
