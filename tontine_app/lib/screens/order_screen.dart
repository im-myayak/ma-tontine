import 'package:flutter/material.dart';

import '../format.dart' as f;
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'payment_screen.dart';

/// Ordre de passage du cycle en cours : les tours déjà remis sont grisés et
/// bloqués ; les autres se réordonnent en les faisant glisser.
class OrderScreen extends StatelessWidget {
  const OrderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final t = store.t;
    final c = t.cycle;
    final now = store.now();
    final cw = t.currentWeek(now);
    final cur = t.settings.currency;

    if (c.slots.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Aucun tour pour l\'instant.\nInscrivez les membres dans l\'onglet '
            'Membres : l\'ordre de passage se crée automatiquement dans l\'ordre '
            'd\'inscription.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final locked = [for (final s in c.slots) if (t.isSlotLocked(s)) s];
    final open = [for (final s in c.slots) if (!t.isSlotLocked(s)) s];
    final halves = t.unpairedHalves(c);
    final complete = t.isCycleComplete(c);

    Widget slotTile(Slot s, {Widget? trailing, bool grey = false}) {
      final i = c.slots.indexOf(s);
      final w = c.startWeek + i;
      final isCurrent = w == cw;
      final remises = t.remisesOf(s);
      return Card(
        color: grey ? const Color(0xFFF0F2F1) : null,
        shape: isCurrent && !grey
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppColors.gold, width: 2))
            : null,
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: grey ? Colors.grey.shade300 : AppColors.greenLight,
            foregroundColor: grey ? Colors.grey.shade600 : AppColors.green,
            child: grey
                ? const Icon(Icons.check, size: 20)
                : Text('${i + 1}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          title: Text(
            t.slotLabel(s),
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: grey ? Colors.grey.shade600 : null,
            ),
          ),
          subtitle: Text(
            grey
                ? 'Tour ${i + 1} · remis le ${f.date(remises.first.date)} · '
                    '${f.money(remises.fold(0, (sum, p) => sum + p.amount), cur)}'
                : '${isCurrent ? 'EN COURS · ' : ''}'
                    'collecte ${f.date(t.dueDate(w))} · remise ${f.date(t.payoutDate(w))}',
            style: TextStyle(
              color: grey
                  ? Colors.grey.shade600
                  : isCurrent
                      ? const Color(0xFF8A6A00)
                      : null,
              fontWeight: isCurrent && !grey ? FontWeight.w600 : null,
            ),
          ),
          trailing: trailing,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => TurnDetailScreen(week: w)),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Cycle ${c.number} · ${c.slots.length} tours',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  '${_parts(c.totalParts)} au total · cagnotte de '
                  '${f.money(t.pot(c), cur)} par tour',
                  style: const TextStyle(color: AppColors.textMuted),
                ),
                Text(
                  '${locked.length} tour(s) remis · ${open.length} à venir',
                  style: const TextStyle(color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ),
        if (halves > 0)
          Card(
            color: AppColors.goldLight,
            child: ListTile(
              leading: const Icon(Icons.warning_amber, color: Color(0xFF8A6A00)),
              title: Text(halves == 1
                  ? 'Une demi-main n\'a pas d\'associé'
                  : '$halves demi-mains n\'ont pas d\'associé'),
              subtitle: const Text(
                  'Chaque demi-main doit être associée à une autre pour former '
                  'un tour. Modifiez les mains dans l\'onglet Membres.'),
            ),
          ),
        if (locked.isNotEmpty) ...[
          const SectionTitle('Déjà remis'),
          for (final s in locked) slotTile(s, grey: true),
        ],
        if (open.isNotEmpty) ...[
          const SectionTitle('À venir'),
          if (!t.closed)
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                'Pour changer l\'ordre : faites glisser un tour par la poignée '
                'à droite, ou utilisez son menu (3 points).',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
            ),
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: open.length,
            onReorder: (oldIndex, newIndex) {
              if (t.closed) return;
              final ids = open.map((s) => s.id).toList();
              if (newIndex > oldIndex) newIndex--;
              ids.insert(newIndex, ids.removeAt(oldIndex));
              store.reorderUnlocked(ids);
            },
            itemBuilder: (context, i) {
              final s = open[i];
              return KeyedSubtree(
                key: ValueKey(s.id),
                child: slotTile(
                  s,
                  trailing: t.closed
                      ? null
                      : Row(mainAxisSize: MainAxisSize.min, children: [
                          PopupMenuButton<String>(
                            onSelected: (v) async {
                              if (v == 'next') {
                                await store.moveToNext(s);
                              } else if (v == 'partner') {
                                await _choosePartner(context, store, s);
                              }
                            },
                            itemBuilder: (_) => [
                              if (i > 0)
                                const PopupMenuItem(
                                    value: 'next',
                                    child: Text('Mettre en suivant')),
                              if (s.isHalf)
                                const PopupMenuItem(
                                    value: 'partner',
                                    child: Text('Changer d\'associé')),
                            ],
                          ),
                          ReorderableDragStartListener(
                            index: i,
                            child: const Padding(
                              padding: EdgeInsets.all(8),
                              child: Icon(Icons.drag_handle),
                            ),
                          ),
                        ]),
                ),
              );
            },
          ),
        ],
        if (t.closed)
          const Card(
            child: ListTile(
              leading: Icon(Icons.lock),
              title: Text('Tontine clôturée'),
              subtitle: Text('Elle reste consultable mais n\'est plus modifiable.'),
            ),
          )
        else if (complete) ...[
          const SizedBox(height: 16),
          Card(
            color: AppColors.greenLight,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Le cycle ${c.number} est terminé 🎉',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  const Text('Tout le monde a ramassé. Que voulez-vous faire ?'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () async {
                      final ok = await confirm(
                        context,
                        'Relancer la tontine ?',
                        'Un nouveau cycle commence avec les membres actifs, '
                            'dans l\'ordre d\'inscription (modifiable).',
                        ok: 'Relancer',
                      );
                      if (ok) await store.relaunch();
                    },
                    icon: const Icon(Icons.replay),
                    label: const Text('Relancer un nouveau cycle'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final ok = await confirm(
                        context,
                        'Clôturer la tontine ?',
                        'Elle restera consultable (rapports, historique) mais '
                            'ne pourra plus être modifiée.',
                        ok: 'Clôturer',
                      );
                      if (ok) await store.closeTontine();
                    },
                    icon: const Icon(Icons.lock),
                    label: const Text('Clôturer la tontine'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

String _parts(double p) =>
    p == p.roundToDouble() ? '${p.toInt()} mains' : '${p.toString().replaceAll('.', ',')} mains';

Future<void> _choosePartner(
    BuildContext context, TontineStore store, Slot slot) async {
  final t = store.t;
  final c = t.cycle;
  final keep = slot.shares.firstWhere((s) => s.fraction < 1);
  final candidates = <(Slot, SlotShare)>[
    for (final other in c.slots)
      if (other != slot && !t.isSlotLocked(other))
        for (final sh in other.shares)
          if (sh.fraction < 1) (other, sh),
  ];
  if (candidates.isEmpty) {
    showMessage(context, 'Aucune autre demi-main disponible.');
    return;
  }
  final chosen = await showDialog<(Slot, SlotShare)>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text('Associer ${t.memberName(keep.memberId)} avec :'),
      children: [
        for (final (s, sh) in candidates)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(c, (s, sh)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(t.memberName(sh.memberId),
                  style: const TextStyle(fontSize: 16)),
            ),
          ),
      ],
    ),
  );
  if (chosen == null) return;
  await store.changePartner(slot, keep, chosen.$1, chosen.$2);
}

/// Détail d'un tour : cotisations de la collecte et remise de la cagnotte.
class TurnDetailScreen extends StatelessWidget {
  const TurnDetailScreen({super.key, required this.week});
  final int week;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final t = store.t;
    final now = store.now();
    final cur = t.settings.currency;
    final c = t.cycleOf(week);
    final slot = t.slotOfWeek(week);
    if (c == null || slot == null) {
      return Scaffold(appBar: AppBar(), body: const SizedBox());
    }
    final owing = t.membersOwing(week)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final expected = t.expectedFor(week);
    final collected = t.collectedFor(week);
    final complete = t.isCollectionComplete(week);

    return Scaffold(
      appBar: AppBar(title: Text('${t.periodName(week)} · cycle ${c.number}')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Bénéficiaire',
                      style: TextStyle(color: AppColors.textMuted)),
                  Text(t.slotLabel(slot),
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text('Collecte : ${f.longDue(t.dueDate(week))}'),
                  Text('Remise : ${f.longDue(t.payoutDate(week))}'),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: expected == 0 ? 0 : (collected / expected).clamp(0, 1),
                      minHeight: 8,
                      backgroundColor: AppColors.greenLight,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('Collecté ${f.money(collected, cur)} sur ${f.money(expected, cur)}'),
                ],
              ),
            ),
          ),
          const SectionTitle('Remise de la cagnotte'),
          for (final sh in slot.shares)
            Builder(builder: (context) {
              final done = t.remiseOf(slot, sh);
              final amount = t.shareAmount(c, sh);
              return Card(
                child: ListTile(
                  leading: Icon(
                    done != null ? Icons.check_circle : Icons.hourglass_top,
                    color: done != null ? AppColors.green : AppColors.textMuted,
                  ),
                  title: Text(
                      '${t.memberName(sh.memberId)}${sh.fraction < 1 ? ' (½)' : ''}'),
                  subtitle: Text(done != null
                      ? 'Remis ${f.money(done.amount, cur)} le ${f.dateTime(done.date)}'
                          '${done.reference.isEmpty ? '' : ' · Réf. ${done.reference}'}'
                      : complete
                          ? 'Prêt : ${f.money(amount, cur)} à remettre'
                          : 'En attente : il manque ${f.money(expected - collected, cur)}'),
                  trailing: done == null && complete && !t.closed
                      ? FilledButton(
                          onPressed: () =>
                              _remise(context, store, slot, sh, amount),
                          child: const Text('Remettre'),
                        )
                      : null,
                ),
              );
            }),
          const SectionTitle('Cotisations de la collecte'),
          if (owing.isEmpty) const Text('Aucun membre ne cotise pour ce tour.'),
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
                  onTap: remaining > 0 && !t.closed
                      ? () => openPayment(context, member: m, week: week)
                      : null,
                ),
              );
            }),
        ],
      ),
    );
  }
}

Future<void> _remise(BuildContext context, TontineStore store, Slot slot,
    SlotShare share, int amount) async {
  final t = store.t;
  final cur = t.settings.currency;
  final ref = TextEditingController();
  var method = paymentMethods.first;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) => AlertDialog(
        title: Text('Remettre ${f.money(amount, cur)}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('à ${t.memberName(share.memberId)}'),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: method,
              decoration: const InputDecoration(labelText: 'Moyen'),
              items: [
                for (final m in paymentMethods)
                  DropdownMenuItem(value: m, child: Text(m)),
              ],
              onChanged: (v) => setState(() => method = v!),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ref,
              decoration: InputDecoration(
                labelText: method == 'Orange Money'
                    ? 'Référence Orange Money'
                    : 'Remarque (facultatif)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Confirmer la remise')),
        ],
      ),
    ),
  );
  if (ok != true) return;
  await store.addRemise(
    slot: slot,
    share: share,
    method: method,
    reference: ref.text.trim(),
    date: DateTime.now(),
  );
  if (context.mounted) showMessage(context, 'Remise enregistrée');
}

/// Liste rapide des membres qui n'ont pas encore payé une collecte.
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
          leading: Icon(Icons.celebration, color: AppColors.green),
          title: Text('Tout le monde a payé pour ce tour.'),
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
              if (!t.closed)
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
