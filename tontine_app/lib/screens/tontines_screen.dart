import 'package:flutter/material.dart';

import '../format.dart' as f;
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'backup_screen.dart';
import 'settings_screen.dart';

/// Liste des tontines gérées sur cet appareil.
class TontinesScreen extends StatelessWidget {
  const TontinesScreen({super.key});

  void _create(BuildContext context) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const SettingsScreen(creating: true)),
      );

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final now = store.now();
    final list = [...store.tontines]
      ..sort((a, b) => a.settings.name
          .toLowerCase()
          .compareTo(b.settings.name.toLowerCase()));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes tontines'),
        actions: [
          IconButton(
            tooltip: 'Sauvegarde',
            icon: const Icon(Icons.backup),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const BackupScreen())),
          ),
        ],
      ),
      floatingActionButton: list.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _create(context),
              icon: const Icon(Icons.add),
              label: const Text('Nouvelle tontine'),
            ),
      body: list.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: const BoxDecoration(
                          color: AppColors.greenLight, shape: BoxShape.circle),
                      child: const Icon(Icons.savings,
                          size: 48, color: AppColors.green),
                    ),
                    const SizedBox(height: 20),
                    Text('Bienvenue dans Ma Tontine',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    const Text(
                      'Créez votre première tontine : donnez-lui un nom, un code '
                      'et choisissez le rythme des cotisations.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: () => _create(context),
                      icon: const Icon(Icons.add),
                      label: const Text('Créer une tontine'),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
              children: [
                for (final t in list)
                  Builder(builder: (context) {
                    final s = t.settings;
                    final cw = t.currentWeek(now);
                    final week = cw < 0 ? 0 : cw;
                    final epargne = t.payments.fold(
                        0,
                        (sum, p) => switch (p.kind) {
                              PaymentKind.cotisation => sum + p.amount,
                              PaymentKind.retrait => sum - p.amount,
                              _ => sum,
                            });
                    final isOpen = store.current?.id == t.id;
                    return Card(
                      shape: isOpen
                          ? RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: const BorderSide(
                                  color: AppColors.green, width: 2))
                          : null,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () async {
                          await store.open(t);
                          if (context.mounted) {
                            Navigator.of(context).popUntil((r) => r.isFirst);
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(
                                  child: Text(s.name,
                                      style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w600)),
                                ),
                                CodeBadge(s.code),
                              ]),
                              const SizedBox(height: 6),
                              Text(
                                '${s.frequency.label} · '
                                '${f.money(t.weeklyAmount(week), s.currency)} ${s.frequency.per}',
                                style: const TextStyle(
                                    color: AppColors.textMuted),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${t.activeMembers(now).length}/${s.maxMembers} membres · '
                                'épargne ${f.money(epargne, s.currency)}',
                                style: const TextStyle(
                                    color: AppColors.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}

/// Petite étiquette dorée affichant le code d'une tontine.
class CodeBadge extends StatelessWidget {
  const CodeBadge(this.code, {super.key, this.onDark = false});
  final String code;
  final bool onDark;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: onDark ? Colors.white24 : AppColors.goldLight,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          code,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: onDark ? Colors.white : const Color(0xFF5C4500),
            fontFamily: 'monospace',
          ),
        ),
      );
}
