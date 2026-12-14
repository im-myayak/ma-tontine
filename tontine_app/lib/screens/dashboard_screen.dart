import 'package:flutter/material.dart';

import '../format.dart' as f;
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'members_screen.dart';
import 'order_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final t = store.t;
    final c = t.cycle;
    final now = store.now();
    final cur = t.settings.currency;
    final cw = t.currentWeek(now);
    final week = cw < c.startWeek ? c.startWeek : cw;
    final inCycle = c.containsWeek(week);
    final slot = inCycle ? t.slotOfWeek(week) : null;

    int total(PaymentKind k) =>
        t.payments.where((p) => p.kind == k).fold(0, (s, p) => s + p.amount);
    final caisseAdmin = total(PaymentKind.adhesion) + total(PaymentKind.penalite);
    final enAttente = total(PaymentKind.cotisation) - total(PaymentKind.remise);

    // Remises prêtes : collecte complète, cagnotte pas encore remise.
    final readyWeeks = [
      for (final cy in t.cycles)
        for (var w = cy.startWeek; w < cy.endWeek && w <= week; w++)
          if (!t.isSlotDone(t.slotOfWeek(w)!) && t.isCollectionComplete(w)) w,
    ];

    final debtors = <(Member, int)>[];
    final takenButOwe = <(Member, int)>[];
    for (final m in t.members) {
      final s = t.summary(m, now);
      final thisWeek = t.owes(m, week) ? t.remainingFor(m, week) : 0;
      final old = s.totalDue - thisWeek;
      if (old > 0) debtors.add((m, old));
      if (s.totalDue > 0 && t.hasTaken(m, c)) takenButOwe.add((m, s.totalDue));
    }
    debtors.sort((a, b) => b.$2.compareTo(a.$2));

    final owing = inCycle ? t.membersOwing(week) : <Member>[];
    final paid = owing.where((m) => t.remainingFor(m, week) == 0).length;
    final expected = inCycle ? t.expectedFor(week) : 0;
    final collected = inCycle ? t.collectedFor(week) : 0;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (t.closed)
          const Card(
            child: ListTile(
              leading: Icon(Icons.lock),
              title: Text('Tontine clôturée'),
              subtitle: Text('Consultable uniquement.'),
            ),
          ),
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
            child: slot == null
                ? Text(
                    c.slots.isEmpty
                        ? 'Inscrivez les membres pour créer l\'ordre de passage.'
                        : t.isCycleComplete(c)
                            ? 'Cycle ${c.number} terminé : relancez ou clôturez la tontine (onglet Ordre).'
                            : 'Toutes les collectes du cycle ${c.number} sont passées : '
                                'il reste des remises à faire.',
                    style: const TextStyle(fontSize: 16, color: Colors.white),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text(
                            '${t.periodName(week)} / ${c.slots.length}',
                            style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: Colors.white),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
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
                      Text('Cycle ${c.number}',
                          style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      const SizedBox(height: 10),
                      const Text('Ramasse ce tour',
                          style: TextStyle(color: Colors.white70, fontSize: 12)),
                      Text(t.slotLabel(slot),
                          style: const TextStyle(
                              color: AppColors.gold,
                              fontSize: 22,
                              fontWeight: FontWeight.w800)),
                      Text('Cagnotte : ${f.money(t.pot(c), cur)}'),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: expected == 0
                              ? 0
                              : (collected / expected).clamp(0, 1),
                          minHeight: 8,
                          color: AppColors.gold,
                          backgroundColor: Colors.white24,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text('Collecté ${f.money(collected, cur)} sur ${f.money(expected, cur)}',
                          style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      const SizedBox(height: 8),
                      Text('Collecte : ${f.longDue(t.dueDate(week))}'),
                      Text('Remise : ${f.longDue(t.payoutDate(week))}'),
                    ],
                  ),
          ),
        ),
        StatRow(children: [
          StatCard(
            label: 'Caisse administrateur',
            value: f.money(caisseAdmin, cur),
            icon: Icons.account_balance_wallet,
          ),
          StatCard(
            label: 'Cagnotte à remettre',
            value: f.money(enAttente, cur),
            icon: Icons.savings,
          ),
        ]),
        StatRow(children: [
          StatCard(
            label: 'Membres',
            value: '${c.parts.length} · ${c.totalParts.toString().replaceAll('.0', '').replaceAll('.', ',')} mains',
            icon: Icons.groups,
          ),
          StatCard(
            label: 'Membres en retard',
            value: '${debtors.length}',
            icon: Icons.warning_amber,
            color: debtors.isEmpty ? null : AppColors.red,
          ),
        ]),
        if (t.members.isEmpty && !t.closed) ...[
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => openMemberForm(context),
            icon: const Icon(Icons.person_add),
            label: const Text('Ajouter les membres'),
          ),
        ],
        if (readyWeeks.isNotEmpty) ...[
          const SectionTitle('Remises prêtes'),
          for (final w in readyWeeks)
            Card(
              color: AppColors.goldLight,
              child: ListTile(
                leading: const Icon(Icons.payments, color: Color(0xFF8A6A00)),
                title: Text(t.slotLabel(t.slotOfWeek(w)!)),
                subtitle: Text(
                    '${t.periodName(w)} · remise prévue ${f.date(t.payoutDate(w))}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => TurnDetailScreen(week: w)),
                ),
              ),
            ),
        ],
        if (inCycle && owing.isNotEmpty) ...[
          SectionTitle('À encaisser — ${t.periodName(week).toLowerCase()}'),
          UnpaidList(week: week),
        ],
        if (takenButOwe.isNotEmpty) ...[
          const SectionTitle('Ont déjà ramassé et doivent encore'),
          for (final (m, amount) in takenButOwe)
            _debtTile(context, m, amount, cur, 'A déjà ramassé dans ce cycle'),
        ],
        if (debtors.isNotEmpty) ...[
          const SectionTitle('Retards à régulariser'),
          for (final (m, amount) in debtors)
            _debtTile(context, m, amount, cur, 'Cotisations, pénalités ou adhésion'),
        ],
      ],
    );
  }

  Widget _debtTile(BuildContext context, Member m, int amount, String cur,
          String subtitle) =>
      Card(
        child: ListTile(
          leading: const Icon(Icons.warning_amber, color: AppColors.red),
          title: Text(m.name),
          subtitle: Text(subtitle),
          trailing: Text(f.money(amount, cur),
              style: const TextStyle(
                  color: AppColors.red, fontWeight: FontWeight.w600)),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => MemberDetailScreen(member: m)),
          ),
        ),
      );
}
