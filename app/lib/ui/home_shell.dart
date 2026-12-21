import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/gen/app_localizations.dart';
import '../state/vault_controller.dart';
import 'pages/settings_page.dart';

/// Top-level tabs: Records, Reports, Settings. Records and Reports are
/// placeholders until vehicles and records arrive (phase 2).
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final titles = [l.tabRecords, l.tabReports, l.tabSettings];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tab]),
        actions: [
          IconButton(
            key: const Key('lock_now'),
            tooltip: l.lockNow,
            icon: const Icon(Icons.lock_outline),
            onPressed: () => ref.read(vaultProvider.notifier).lock(),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          _Placeholder(icon: Icons.list_alt, text: l.recordsEmpty),
          _Placeholder(icon: Icons.insights, text: l.reportsEmpty),
          const SettingsPage(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.list_alt),
            label: l.tabRecords,
          ),
          NavigationDestination(
            icon: const Icon(Icons.insights),
            label: l.tabReports,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            label: l.tabSettings,
          ),
        ],
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: color),
            const SizedBox(height: 16),
            Text(text, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
