import 'package:flutter/material.dart';

import '../format.dart' as f;
import '../models.dart';
import '../store.dart';
import '../widgets.dart';

Future<void> openPayment(
  BuildContext context, {
  required Member member,
  PaymentKind kind = PaymentKind.cotisation,
  int? week,
}) =>
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PaymentScreen(member: member, kind: kind, week: week),
      ),
    );

/// Enregistrement d'un paiement (ou d'un retrait d'épargne).
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({
    super.key,
    required this.member,
    this.kind = PaymentKind.cotisation,
    this.week,
  });

  final Member member;
  final PaymentKind kind;
  final int? week;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _reference = TextEditingController();
  late PaymentKind _kind = widget.kind;
  int? _week;
  String _method = paymentMethods.first;
  DateTime _date = DateTime.now();
  bool _initialized = false;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final store = StoreScope.of(context);
    _week = widget.week ?? _firstUnpaidWeek(store);
    _suggestAmount();
  }

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    super.dispose();
  }

  List<int> _weeks(TontineStore store) {
    final t = store.t;
    final cw = t.currentWeek(store.now());
    final last = (cw < 0 ? 0 : cw) + 4; // on peut payer jusqu'à 4 tours d'avance
    return [
      for (final c in t.cycles)
        for (var w = c.startWeek; w < c.endWeek && w <= last; w++)
          if (t.owes(widget.member, w)) w,
    ];
  }

  int? _firstUnpaidWeek(TontineStore store) {
    final weeks = _weeks(store);
    for (final w in weeks) {
      if (store.t.remainingFor(widget.member, w) > 0) return w;
    }
    return weeks.isEmpty ? null : weeks.last;
  }

  void _suggestAmount() {
    final store = StoreScope.of(context);
    final t = store.t;
    final s = t.summary(widget.member, store.now());
    final v = switch (_kind) {
      PaymentKind.cotisation =>
        _week == null ? 0 : t.remainingFor(widget.member, _week!),
      PaymentKind.adhesion => s.adhesionDue,
      PaymentKind.penalite => s.penaltyDue,
      _ => 0,
    };
    _amount.text = v > 0 ? '$v' : '';
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_date),
    );
    setState(() {
      _date = DateTime(d.year, d.month, d.day, t?.hour ?? _date.hour,
          t?.minute ?? _date.minute);
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final store = StoreScope.of(context);
    final amount = int.parse(_amount.text);
    setState(() => _saving = true);
    await store.addPayment(
      member: widget.member,
      kind: _kind,
      week: _week,
      amount: amount,
      method: _method,
      reference: _reference.text.trim(),
      date: _date,
    );
    if (!mounted) return;
    showMessage(context, '${_kind.label} enregistré(e)');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final t = store.t;
    final cur = t.settings.currency;
    final weeks = _weeks(store);
    final summary = t.summary(widget.member, store.now());

    return Scaffold(
      appBar: AppBar(title: Text(widget.member.name)),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<PaymentKind>(
              initialValue: _kind,
              decoration: const InputDecoration(
                  labelText: 'Type d\'opération', border: OutlineInputBorder()),
              items: [
                for (final k in const [
                  PaymentKind.cotisation,
                  PaymentKind.adhesion,
                  PaymentKind.penalite,
                ])
                  DropdownMenuItem(value: k, child: Text(k.label)),
              ],
              onChanged: (k) => setState(() {
                _kind = k!;
                _suggestAmount();
              }),
            ),
            const SizedBox(height: 12),
            if (_kind == PaymentKind.cotisation) ...[
              if (weeks.isEmpty)
                const Text('Aucune échéance à payer pour ce membre.')
              else
                DropdownButtonFormField<int>(
                  initialValue: weeks.contains(_week) ? _week : weeks.first,
                  decoration: const InputDecoration(
                      labelText: 'Échéance', border: OutlineInputBorder()),
                  items: [
                    for (final w in weeks)
                      DropdownMenuItem(
                        value: w,
                        child: Text(
                            '${t.periodName(w)} (cycle ${t.cycleOf(w)!.number}) — ${f.date(t.dueDate(w))}'
                            '${t.remainingFor(widget.member, w) == 0 ? ' (payée)' : ''}'),
                      ),
                  ],
                  onChanged: (w) => setState(() {
                    _week = w;
                    _suggestAmount();
                  }),
                ),
              const SizedBox(height: 12),
            ],
            AmountField(
              controller: _amount,
              label: 'Montant reçu',
              suffix: cur,
              helper: switch (_kind) {
                PaymentKind.adhesion =>
                  'Reste à payer : ${f.money(summary.adhesionDue, cur)}',
                PaymentKind.penalite =>
                  'Pénalités dues : ${f.money(summary.penaltyDue, cur)}',
                PaymentKind.cotisation => _week == null
                    ? null
                    : 'Cotisation (${partsLabel(t.partsOf(widget.member, _week!))}) : '
                        '${f.money(t.dueFor(widget.member, _week!), cur)}',
                _ => null,
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _method,
              decoration: const InputDecoration(
                  labelText: 'Moyen', border: OutlineInputBorder()),
              items: [
                for (final m in paymentMethods)
                  DropdownMenuItem(value: m, child: Text(m)),
              ],
              onChanged: (m) => setState(() => _method = m!),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _reference,
              decoration: InputDecoration(
                labelText: _method == 'Orange Money'
                    ? 'Référence de la transaction Orange Money'
                    : 'Référence / remarque (facultatif)',
                helperText: _method == 'Orange Money'
                    ? 'Recopiez la référence du SMS de confirmation'
                    : null,
                border: const OutlineInputBorder(),
              ),
              validator: (v) => _method == 'Orange Money' &&
                      (v == null || v.trim().isEmpty)
                  ? 'Référence obligatoire pour Orange Money'
                  : null,
            ),
            const SizedBox(height: 4),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: const Text('Date du paiement'),
              subtitle: Text(f.dateTime(_date)),
              trailing: const Icon(Icons.edit),
              onTap: _pickDate,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ||
                      (_kind == PaymentKind.cotisation && weeks.isEmpty)
                  ? null
                  : _save,
              icon: const Icon(Icons.check),
              label: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }
}
