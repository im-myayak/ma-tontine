import 'package:flutter/material.dart';

import '../format.dart' as f;
import '../store.dart';
import '../widgets.dart';
import 'payment_screen.dart';

class WeeksScreen extends StatelessWidget {
  const WeeksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final t = store.t;
    final now = store.now();
    final cw = t.currentWeek(now);
    if (cw < 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'La tontine commence le ${f.date(t.settings.startDate)}.\n'
            'Première échéance : ${f.longDue(t.firstDue)}.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final cur = t.settings.currency;
    return ListView.builder(
      itemCount: cw + 1,
      itemBuilder: (context, i) {
        final w = cw - i;
        final owing = t.membersOwing(w);
        final paid = owing.where((m) => t.completedAt(m, w) != null).length;
        final late = owing.where((m) => t.isLate(m, w, now)).length;
        final collected = owing.fold(0, (s, m) => s + t.paidFor(m, w));
        return ListTile(
          leading: CircleAvatar(child: Text('${w + 1}')),
          title: Text('${t.periodName(w)} — ${f.date(t.dueDate(w))}'
              '${w == cw ? ' (en cours)' : ''}'),
          subtitle: Text(
              '$paid/${owing.length} payés · ${f.money(collected, cur)}'
              '${late > 0 ? ' · $late en retard' : ''}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => WeekDetailScreen(week: w)),
          ),
        );
      },
    );
  }
}

class WeekDetailScreen extends StatelessWidget {
  const WeekDetailScreen({super.key, required this.week});
  final int week;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final t = store.t;
    final now = store.now();
    final cur = t.settings.currency;
    final owing = t.membersOwing(week)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final expected = t.weeklyAmount(week) * owing.length;
    final collected = owing.fold(0, (s, m) => s + t.paidFor(m, week));

    return Scaffold(
      appBar: AppBar(title: Text(t.periodName(week))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text('Échéance : ${f.longDue(t.dueDate(week))}'),
          Text('Pénalité après : ${f.longDue(t.deadline(week))}'),
          const SizedBox(height: 8),
          StatRow(children: [
            StatCard(
                label: 'Encaissé',
                value: f.money(collected, cur),
                icon: Icons.payments),
            StatCard(
                label: 'Attendu',
                value: f.money(expected, cur),
                icon: Icons.flag),
          ]),
          const SectionTitle('Membres'),
          if (owing.isEmpty) const Text('Aucun membre ne cotise pour cette échéance.'),
          for (final m in owing)
            Builder(builder: (context) {
              final st = t.status(m, week, now);
              final remaining = t.remainingFor(m, week);
              return Card(
                child: ListTile(
                  title: Text(m.name),
                  subtitle: Text(remaining > 0
                      ? 'Reste ${f.money(remaining, cur)}'
                      : 'Payé ${f.money(t.paidFor(m, week), cur)}'),
                  trailing: StatusChip(st),
                  onTap: remaining > 0
                      ? () => openPayment(context, member: m, week: week)
                      : null,
                ),
              );
            }),
          if (owing.any((m) => t.remainingFor(m, week) > 0))
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('Touchez un membre pour enregistrer son paiement.',
                  style: TextStyle(fontSize: 12, color: Colors.grey)),
            ),
        ],
      ),
    );
  }
}

/// Liste rapide des membres qui n'ont pas encore payé une échéance.
class UnpaidList extends StatelessWidget {
  const UnpaidList({super.key, required this.week});
  final int week;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final t = store.t;
    final now = store.now();
    final cur = t.settings.currency;
    final unpaid = t
        .membersOwing(week)
        .where((m) => t.remainingFor(m, week) > 0)
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    if (unpaid.isEmpty) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.celebration, color: Colors.green),
          title: Text('Tout le monde a payé cette échéance.'),
        ),
      );
    }
    return Column(children: [
      for (final m in unpaid)
        Card(
          child: ListTile(
            title: Text(m.name),
            subtitle: Text('Reste ${f.money(t.remainingFor(m, week), cur)}'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              StatusChip(t.status(m, week, now)),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Enregistrer le paiement',
                icon: const Icon(Icons.add_card),
                onPressed: () => openPayment(context, member: m, week: week),
              ),
            ]),
          ),
        ),
    ]);
  }
}
