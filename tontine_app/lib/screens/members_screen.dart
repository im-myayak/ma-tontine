import 'package:flutter/material.dart';

import '../format.dart' as f;
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'payment_screen.dart';

/// Situation d'un membre dans le cycle en cours, en une ligne.
String memberStatusLine(TontineStore store, Member m) {
  final t = store.t;
  final c = t.cycle;
  if (!m.active) return 'Retiré · ne participera pas au prochain cycle';
  if (store.isWaiting(m)) return 'En attente · participera au prochain cycle';
  final parts = partsLabel(c.parts[m.id] ?? m.parts);
  final upcoming = t.upcomingWeeksOf(m, c);
  if (upcoming.isEmpty) return '$parts · a ramassé ✓';
  final w = upcoming.first;
  final taken = t.hasTaken(m, c) ? 'a ramassé · ' : '';
  return '$parts · ${taken}ramasse au ${t.periodName(w).toLowerCase()} '
      '(${f.date(t.payoutDate(w))})';
}

class MembersScreen extends StatelessWidget {
  const MembersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final t = store.t;
    final now = store.now();
    final cur = t.settings.currency;
    // Ordre d'inscription (c'est aussi l'ordre de passage par défaut).
    final members = [
      ...t.members.where((m) => m.active),
      ...t.members.where((m) => !m.active),
    ];

    if (members.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Aucun membre pour l\'instant.\nAppuyez sur « Ajouter » : l\'ordre '
            'd\'inscription donne l\'ordre de passage.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
              '${t.activeMembers.length} / ${t.settings.maxMembers} membres actifs',
              style: Theme.of(context).textTheme.labelLarge),
        ),
        for (final (i, m) in members.indexed)
          Builder(builder: (context) {
            final s = t.summary(m, now);
            final grey = !m.active || store.isWaiting(m);
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: grey ? Colors.grey.shade200 : AppColors.greenLight,
                child: Text('${i + 1}'),
              ),
              title: Text(m.name,
                  style: TextStyle(color: grey ? Colors.grey : null)),
              subtitle: Text(memberStatusLine(store, m)),
              trailing: s.totalDue > 0
                  ? Text('Doit\n${f.money(s.totalDue, cur)}',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                          color: AppColors.red, fontWeight: FontWeight.w600))
                  : const Icon(Icons.check_circle, color: AppColors.green),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => MemberDetailScreen(member: m)),
              ),
            );
          }),
      ],
    );
  }
}

Future<void> openMemberForm(BuildContext context, [Member? member]) =>
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MemberFormScreen(member: member)),
    );

class MemberFormScreen extends StatefulWidget {
  const MemberFormScreen({super.key, this.member});
  final Member? member;

  @override
  State<MemberFormScreen> createState() => _MemberFormScreenState();
}

class _MemberFormScreenState extends State<MemberFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.member?.name);
  late final _phone = TextEditingController(text: widget.member?.phone);
  late final _note = TextEditingController(text: widget.member?.note);
  late double _parts = widget.member?.parts ?? 1;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final store = StoreScope.of(context);
    final m = widget.member;
    if (m == null) {
      if (!store.canAddMember) {
        showMessage(context,
            'Nombre maximum de membres atteint (${store.t.settings.maxMembers}). '
            'Augmentez-le dans les Paramètres.');
        return;
      }
      final waiting = await store.addMember(
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        note: _note.text.trim(),
        parts: _parts,
      );
      if (mounted && waiting) {
        showMessage(context,
            'Le cycle a déjà commencé : ${_name.text.trim()} participera au prochain cycle.');
      }
    } else {
      await store.updateMember(
        m,
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        note: _note.text.trim(),
        parts: _parts,
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final t = store.t;
    final cur = t.settings.currency;
    final started = store.cycleStarted;
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.member == null ? 'Nouveau membre' : 'Modifier')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                  labelText: 'Nom et prénom', border: OutlineInputBorder()),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nom obligatoire' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                  labelText: 'Téléphone (Orange Money)',
                  border: OutlineInputBorder()),
            ),
            const SectionTitle('Nombre de mains'),
            SegmentedButton<double>(
              segments: [
                for (final p in allowedParts)
                  ButtonSegment(value: p, label: Text(partsLabel(p))),
              ],
              selected: {_parts},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _parts = s.first),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(
                'Cotise ${f.money((t.settings.amount * _parts).round(), cur)} à chaque collecte. '
                '${_parts < 1 ? 'Une demi-main partage un tour avec une autre demi-main. ' : ''}'
                '${_parts == 1.5 ? 'Ramasse un tour seul, puis un demi-tour avec un associé. ' : ''}'
                '${_parts == 2 ? 'Ramasse deux fois : la 2e fois après les premiers tours de tous. ' : ''}'
                '${started && widget.member != null ? '\nLe cycle a commencé : un changement de mains s\'appliquera au prochain cycle.' : ''}',
                style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _note,
              maxLines: 2,
              decoration: const InputDecoration(
                  labelText: 'Remarque (facultatif)',
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check),
              label: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }
}

class MemberDetailScreen extends StatelessWidget {
  const MemberDetailScreen({super.key, required this.member});
  final Member member;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final t = store.t;
    if (t.memberById(member.id) == null) {
      return Scaffold(appBar: AppBar(), body: const SizedBox());
    }
    final now = store.now();
    final cur = t.settings.currency;
    final s = t.summary(member, now);
    final cw = t.currentWeek(now);
    final c = t.cycle;
    final history = t.payments.where((p) => p.memberId == member.id).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final lateWeeks = <int>[
      for (final cy in t.cycles)
        for (var w = cy.startWeek; w < cy.endWeek && w <= cw; w++)
          if (t.isLate(member, w, now)) w,
    ].reversed.toList();
    final mySlots = [
      for (var i = 0; i < c.slots.length; i++)
        for (final sh in c.slots[i].shares)
          if (sh.memberId == member.id) (c.startWeek + i, c.slots[i], sh),
    ];
    final readOnly = t.closed;

    return Scaffold(
      appBar: AppBar(
        title: Text(member.name),
        actions: readOnly
            ? null
            : [
                IconButton(
                  tooltip: 'Modifier',
                  icon: const Icon(Icons.edit),
                  onPressed: () => openMemberForm(context, member),
                ),
                PopupMenuButton<String>(
                  onSelected: (v) async {
                    if (v == 'remove') {
                      final inCycle =
                          store.cycleStarted && store.isInCurrentCycle(member);
                      final ok = await confirm(
                        context,
                        'Retirer ${member.name} ?',
                        inCycle
                            ? 'Le cycle a commencé : il doit le terminer '
                                '(cotisations et tours). Il ne participera pas '
                                'au prochain cycle.'
                            : 'Il ne participera plus à la tontine. '
                                'Son historique est conservé.',
                        ok: 'Retirer',
                      );
                      if (ok) await store.removeMember(member);
                    } else if (v == 'reactivate') {
                      await store.reactivateMember(member);
                    }
                  },
                  itemBuilder: (_) => [
                    if (member.active)
                      const PopupMenuItem(
                          value: 'remove', child: Text('Retirer de la tontine'))
                    else
                      const PopupMenuItem(
                          value: 'reactivate', child: Text('Réintégrer')),
                  ],
                ),
              ],
      ),
      floatingActionButton: readOnly
          ? null
          : FloatingActionButton.extended(
              onPressed: () => openPayment(context, member: member),
              icon: const Icon(Icons.add),
              label: const Text('Paiement'),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(memberStatusLine(store, member)),
              subtitle: member.phone.isEmpty && member.note.isEmpty
                  ? null
                  : Text([member.phone, member.note]
                      .where((x) => x.isNotEmpty)
                      .join(' · ')),
            ),
          ),
          StatRow(children: [
            StatCard(
                label: 'Total versé',
                value: f.money(s.cotisationsPaid, cur),
                icon: Icons.payments),
            StatCard(
                label: 'Total reçu',
                value: f.money(s.received, cur),
                icon: Icons.savings),
          ]),
          StatRow(children: [
            StatCard(
              label: 'Reste à payer',
              value: f.money(s.totalDue, cur),
              icon: Icons.warning_amber,
              color: s.totalDue > 0 ? AppColors.red : null,
            ),
            StatCard(
              label: 'Adhésion',
              value: s.adhesionDue == 0
                  ? 'Payée'
                  : 'Doit ${f.money(s.adhesionDue, cur)}',
              icon: Icons.badge,
              color: s.adhesionDue > 0 ? AppColors.red : AppColors.green,
            ),
          ]),
          if (s.adhesionDue > 0 && !readOnly)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                onPressed: () => openPayment(context,
                    member: member, kind: PaymentKind.adhesion),
                icon: const Icon(Icons.badge),
                label: const Text('Encaisser l\'adhésion'),
              ),
            ),
          if (mySlots.isNotEmpty) ...[
            SectionTitle('Ses tours · cycle ${c.number}'),
            for (final (w, slot, sh) in mySlots)
              Builder(builder: (context) {
                final done = t.remiseOf(slot, sh);
                return Card(
                  color: done != null ? const Color(0xFFF0F2F1) : null,
                  child: ListTile(
                    leading: Icon(
                      done != null ? Icons.check_circle : Icons.schedule,
                      color: done != null ? AppColors.green : AppColors.textMuted,
                    ),
                    title: Text(
                        '${t.periodName(w)}${sh.fraction < 1 ? ' (½ main)' : ''}'),
                    subtitle: Text(done != null
                        ? 'Reçu ${f.money(done.amount, cur)} le ${f.date(done.date)}'
                        : 'Remise prévue le ${f.date(t.payoutDate(w))} · '
                            '${f.money(t.shareAmount(c, sh), cur)}'),
                  ),
                );
              }),
          ],
          if (lateWeeks.isNotEmpty) ...[
            const SectionTitle('Retards et pénalités'),
            for (final w in lateWeeks)
              Card(
                child: ListTile(
                  title: Text('${t.periodName(w)} — ${f.date(t.dueDate(w))}'),
                  subtitle: Text(t.isWaived(member, w)
                      ? 'Pénalité annulée'
                      : 'Pénalité : ${f.money(t.penaltyAmount(w), cur)}'),
                  trailing: readOnly
                      ? null
                      : TextButton(
                          onPressed: () => store.setPenaltyWaived(
                              member, w, !t.isWaived(member, w)),
                          child: Text(
                              t.isWaived(member, w) ? 'Rétablir' : 'Annuler'),
                        ),
                ),
              ),
            if (s.penaltyDue > 0 && !readOnly)
              OutlinedButton.icon(
                onPressed: () => openPayment(context,
                    member: member, kind: PaymentKind.penalite),
                icon: const Icon(Icons.gavel),
                label: Text('Encaisser les pénalités (${f.money(s.penaltyDue, cur)})'),
              ),
          ],
          const SectionTitle('Historique'),
          if (history.isEmpty)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('Aucun paiement enregistré.'),
            ),
          for (final p in history)
            Card(
              child: ListTile(
                title: Text(
                    '${p.kind.label}${p.week != null ? ' — ${t.periodName(p.week!).toLowerCase()}' : ''}'),
                subtitle: Text([
                  f.dateTime(p.date),
                  p.method,
                  if (p.reference.isNotEmpty) 'Réf. ${p.reference}',
                ].join(' · ')),
                trailing: Text(
                  '${p.kind == PaymentKind.remise ? '-' : '+'}${f.money(p.amount, cur)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: p.kind == PaymentKind.remise
                        ? const Color(0xFF8A6A00)
                        : AppColors.green,
                  ),
                ),
                onLongPress: readOnly
                    ? null
                    : () async {
                        final ok = await confirm(
                          context,
                          'Supprimer ce paiement ?',
                          '${p.kind.label} de ${f.money(p.amount, cur)} du ${f.dateTime(p.date)}. '
                              'Utilisez ceci uniquement pour corriger une erreur de saisie.',
                          ok: 'Supprimer',
                        );
                        if (ok) await store.deletePayment(p);
                      },
              ),
            ),
          if (history.isNotEmpty && !readOnly)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                'Appui long sur un paiement pour le supprimer en cas d\'erreur.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ),
        ],
      ),
    );
  }
}
