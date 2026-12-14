import 'package:flutter/material.dart';

import '../format.dart' as f;
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'members_screen.dart';
import 'weeks_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final t = store.t;
    final now = store.now();
    final cur = t.settings.currency;
    final cw = t.currentWeek(now);
    final week = cw < 0 ? 0 : cw;

    int total(PaymentKind k) =>
        t.payments.where((p) => p.kind == k).fold(0, (s, p) => s + p.amount);
    final epargne = total(PaymentKind.cotisation) - total(PaymentKind.retrait);
    final caisse = total(PaymentKind.adhesion) + total(PaymentKind.penalite);

    final owing = t.membersOwing(week);
    final paid = owing.where((m) => t.completedAt(m, week) != null).length;

    // Membres qui doivent encore quelque chose sur les périodes passées.
    final debtors = <(Member, int)>[];
    for (final m in t.members) {
      final s = t.summary(m, now);
      final thisWeek = t.owes(m, week) ? t.remainingFor(m, week) : 0;
      final old = s.totalDue - thisWeek;
      if (old > 0) debtors.add((m, old));
    }
    debtors.sort((a, b) => b.$2.compareTo(a.$2));

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.green, AppColors.greenDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
          ),
          child: DefaultTextStyle(
            style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(
                      cw < 0
                          ? 'Pas encore commencé'
                          : t.periodName(week),
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Colors.white),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.gold,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text('$paid / ${owing.length} payés',
                        style: const TextStyle(
                            color: AppColors.text,
                            fontWeight: FontWeight.w700,
                            fontSize: 12)),
                  ),
                ]),
                const SizedBox(height: 10),
                Text(f.money(t.weeklyAmount(week), cur),
                    style: const TextStyle(
                        color: AppColors.gold,
                        fontSize: 26,
                        fontWeight: FontWeight.w800)),
                const Text('cotisation par membre',
                    style: TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 10),
                Text('Échéance : ${f.longDue(t.dueDate(week))}'),
                Text(
                    'Pénalité de ${f.money(t.penaltyAmount(week), cur)} '
                    'après ${t.settings.penaltyDelayHours} h de retard',
                    style: const TextStyle(color: Colors.white70)),
              ],
            ),
          ),
        ),
        StatRow(children: [
          StatCard(
            label: 'Épargne totale',
            value: f.money(epargne, cur),
            icon: Icons.savings,
          ),
          StatCard(
            label: 'Caisse commune',
            value: f.money(caisse, cur),
            icon: Icons.account_balance_wallet,
          ),
        ]),
        StatRow(children: [
          StatCard(
            label: 'Membres actifs',
            value: '${t.activeMembers(now).length} / ${t.settings.maxMembers}',
            icon: Icons.groups,
          ),
          StatCard(
            label: 'Membres en retard',
            value: '${debtors.length}',
            icon: Icons.warning_amber,
            color: debtors.isEmpty ? null : AppColors.red,
          ),
        ]),
        if (t.members.isEmpty) ...[
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => openMemberForm(context),
            icon: const Icon(Icons.person_add),
            label: const Text('Ajouter les membres'),
          ),
        ] else ...[
          SectionTitle('À encaisser — ${t.periodName(week).toLowerCase()}'),
          UnpaidList(week: week),
          if (debtors.isNotEmpty) ...[
            const SectionTitle('Retards à régulariser'),
            for (final (m, amount) in debtors)
              Card(
                child: ListTile(
                  leading: Icon(Icons.warning_amber, color: Colors.red.shade700),
                  title: Text(m.name),
                  subtitle: const Text('Cotisations, pénalités ou adhésion'),
                  trailing: Text(f.money(amount, cur),
                      style: TextStyle(
                          color: Colors.red.shade700,
                          fontWeight: FontWeight.w600)),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => MemberDetailScreen(member: m)),
                  ),
                ),
              ),
          ],
        ],
      ],
    );
  }
}
