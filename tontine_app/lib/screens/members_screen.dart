import 'package:flutter/material.dart';

import '../format.dart' as f;
import '../models.dart';
import '../store.dart';
import '../widgets.dart';
import 'payment_screen.dart';

class MembersScreen extends StatelessWidget {
  const MembersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final t = store.t;
    final now = store.now();
    final cur = t.settings.currency;
    final members = [...t.members]
      ..sort((a, b) {
        final aa = t.isActive(a, now) ? 0 : 1;
        final bb = t.isActive(b, now) ? 0 : 1;
        if (aa != bb) return aa - bb;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    if (members.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Aucun membre pour l\'instant.\nAppuyez sur « Ajouter » pour inscrire les membres.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final active = t.activeMembers(now).length;
    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text('$active / ${t.settings.maxMembers} membres actifs',
              style: Theme.of(context).textTheme.labelLarge),
        ),
        for (final m in members)
          Builder(builder: (context) {
            final s = t.summary(m, now);
            final isActive = t.isActive(m, now);
            return ListTile(
              leading: CircleAvatar(
                child: Text(m.name.isEmpty ? '?' : m.name[0].toUpperCase()),
              ),
              title: Text(m.name,
                  style: TextStyle(color: isActive ? null : Colors.grey)),
              subtitle: Text(isActive
                  ? 'Épargne : ${f.money(s.epargne, cur)}'
                  : 'Retiré — épargne : ${f.money(s.epargne, cur)}'),
              trailing: s.totalDue > 0
                  ? Text('Doit\n${f.money(s.totalDue, cur)}',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                          color: Colors.red.shade700,
                          fontWeight: FontWeight.w600))
                  : Icon(Icons.check_circle, color: Colors.green.shade600),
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
  int? _joinWeek;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_joinWeek != null) return;
    final store = StoreScope.of(context);
    final cw = store.t.currentWeek(store.now());
    _joinWeek = widget.member?.joinWeek ?? (cw < 0 ? 0 : cw);
  }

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
      await store.addMember(
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        note: _note.text.trim(),
        joinWeek: _joinWeek,
      );
    } else {
      await store.updateMember(
        m,
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        note: _note.text.trim(),
        joinWeek: _joinWeek!,
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final t = store.t;
    final cw = t.currentWeek(store.now());
    final maxWeek = (cw < 0 ? 0 : cw) + 8;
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
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _joinWeek!.clamp(0, maxWeek),
              decoration: const InputDecoration(
                labelText: 'Cotise à partir de',
                border: OutlineInputBorder(),
              ),
              items: [
                for (var w = 0; w <= maxWeek; w++)
                  DropdownMenuItem(
                    value: w,
                    child: Text('${t.periodName(w)} — ${f.date(t.dueDate(w))}'),
                  ),
              ],
              onChanged: (w) => setState(() => _joinWeek = w),
            ),
            const SizedBox(height: 12),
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
    // Le membre a pu être supprimé.
    if (t.memberById(member.id) == null) {
      return Scaffold(appBar: AppBar(), body: const SizedBox());
    }
    final now = store.now();
    final cur = t.settings.currency;
    final s = t.summary(member, now);
    final isActive = t.isActive(member, now);
    final cw = t.currentWeek(now);
    final history = t.paymentsOf(member.id).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final lateWeeks = [
      for (var w = member.joinWeek; w <= cw; w++)
        if (t.isLate(member, w, now)) w,
    ].reversed.toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(member.name),
        actions: [
          IconButton(
            tooltip: 'Modifier',
            icon: const Icon(Icons.edit),
            onPressed: () => openMemberForm(context, member),
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'remove') {
                final ok = await confirm(
                  context,
                  'Retirer ${member.name} ?',
                  'Il ne cotisera plus à partir de la période en cours. '
                      'Son historique et son épargne sont conservés.',
                  ok: 'Retirer',
                );
                if (ok) await store.removeMember(member);
              } else if (v == 'reactivate') {
                await store.reactivateMember(member);
              }
            },
            itemBuilder: (_) => [
              if (isActive)
                const PopupMenuItem(
                    value: 'remove', child: Text('Retirer de la tontine'))
              else
                const PopupMenuItem(
                    value: 'reactivate', child: Text('Réintégrer')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openPayment(context, member: member),
        icon: const Icon(Icons.add),
        label: const Text('Paiement'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
        children: [
          if (member.phone.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.phone),
              title: Text(member.phone),
              subtitle: member.note.isEmpty ? null : Text(member.note),
            ),
          if (!isActive)
            const Card(
              child: ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('Membre retiré : il ne cotise plus.'),
              ),
            ),
          StatRow(children: [
            StatCard(
                label: 'Épargne',
                value: f.money(s.epargne, cur),
                icon: Icons.savings),
            StatCard(
              label: 'Reste à payer',
              value: f.money(s.totalDue, cur),
              icon: Icons.warning_amber,
              color: s.totalDue > 0 ? Colors.red.shade700 : null,
            ),
          ]),
          StatRow(children: [
            StatCard(
              label: 'Adhésion',
              value: s.adhesionDue == 0
                  ? 'Payée'
                  : 'Doit ${f.money(s.adhesionDue, cur)}',
              icon: Icons.badge,
              color: s.adhesionDue > 0 ? Colors.red.shade700 : Colors.green.shade700,
            ),
            StatCard(
              label: 'Pénalités dues',
              value: f.money(s.penaltyDue, cur),
              icon: Icons.gavel,
              color: s.penaltyDue > 0 ? Colors.red.shade700 : null,
            ),
          ]),
          if (s.adhesionDue > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                onPressed: () => openPayment(context,
                    member: member, kind: PaymentKind.adhesion),
                icon: const Icon(Icons.badge),
                label: const Text('Encaisser l\'adhésion'),
              ),
            ),
          if (lateWeeks.isNotEmpty) ...[
            const SectionTitle('Retards et pénalités'),
            for (final w in lateWeeks)
              Card(
                child: ListTile(
                  title: Text('${t.periodName(w)} — ${f.date(t.dueDate(w))}'),
                  subtitle: Text(t.isWaived(member, w)
                      ? 'Pénalité annulée'
                      : 'Pénalité : ${f.money(t.penaltyAmount(w), cur)}'),
                  trailing: TextButton(
                    onPressed: () => store.setPenaltyWaived(
                        member, w, !t.isWaived(member, w)),
                    child: Text(t.isWaived(member, w) ? 'Rétablir' : 'Annuler'),
                  ),
                ),
              ),
            if (s.penaltyDue > 0)
              OutlinedButton.icon(
                onPressed: () => openPayment(context,
                    member: member, kind: PaymentKind.penalite),
                icon: const Icon(Icons.gavel),
                label: const Text('Encaisser les pénalités'),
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
                  '${p.kind == PaymentKind.retrait ? '-' : '+'}${f.money(p.amount, cur)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: p.kind == PaymentKind.retrait
                        ? Colors.red.shade700
                        : Colors.green.shade700,
                  ),
                ),
                onLongPress: () async {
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
          if (history.isNotEmpty)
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
