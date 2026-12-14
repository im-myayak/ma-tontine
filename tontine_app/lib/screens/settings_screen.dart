import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../format.dart' as f;
import '../models.dart';
import '../store.dart';
import '../widgets.dart';

/// Paramètres de la tontine ouverte, ou création d'une nouvelle tontine.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.creating = false});
  final bool creating;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _code;
  late final TextEditingController _maxMembers;
  late final TextEditingController _amount;
  late final TextEditingController _membership;
  late final TextEditingController _penalty;
  late final TextEditingController _delay;
  late final TextEditingController _payoutDelay;
  late final TextEditingController _currency;
  late Frequency _frequency;
  late int _weekday;
  late int _dayOfMonth;
  late int _hour;
  late DateTime _start;
  bool _initialized = false;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final store = StoreScope.of(context);
    final editing = !widget.creating && store.hasCurrent;
    final s = editing ? store.t.settings : TontineSettings.defaults();
    _name = TextEditingController(
        text: editing
            ? s.name
            : (store.tontines.isEmpty ? s.name : ''));
    _code = TextEditingController(
        text: editing ? s.code : store.generateCode());
    _maxMembers = TextEditingController(text: '${s.maxMembers}');
    _amount = TextEditingController(text: '${s.amount}');
    _membership = TextEditingController(text: '${s.membershipFee}');
    _penalty = TextEditingController(text: '${s.penaltyAmount}');
    _delay = TextEditingController(text: '${s.penaltyDelayHours}');
    _payoutDelay = TextEditingController(text: '${s.payoutDelayDays}');
    _currency = TextEditingController(text: s.currency);
    _frequency = s.frequency;
    _weekday = s.dueWeekday;
    _dayOfMonth = s.dueDayOfMonth;
    _hour = s.dueHour;
    _start = s.startDate;
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _code,
      _maxMembers,
      _amount,
      _membership,
      _penalty,
      _delay,
      _payoutDelay,
      _currency,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  int _int(TextEditingController c) => int.parse(c.text);

  TontineSettings _draft() => TontineSettings(
        name: _name.text.trim(),
        code: _code.text,
        frequency: _frequency,
        maxMembers: _int(_maxMembers),
        amount: _int(_amount),
        membershipFee: _int(_membership),
        penaltyAmount: _int(_penalty),
        penaltyDelayHours: _int(_delay),
        payoutDelayDays: _int(_payoutDelay),
        dueWeekday: _weekday,
        dueDayOfMonth: _dayOfMonth,
        dueHour: _hour,
        startDate: _start,
        currency: _currency.text.trim().isEmpty ? 'GNF' : _currency.text.trim(),
      );

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final store = StoreScope.of(context);
    setState(() => _saving = true);
    if (widget.creating || !store.hasCurrent) {
      await store.create(_draft());
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      return;
    }
    final active = store.t.activeMembers.length;
    if (_int(_maxMembers) < active) {
      setState(() => _saving = false);
      showMessage(context,
          'Il y a déjà $active membres actifs : le maximum ne peut pas être plus petit.');
      return;
    }
    await store.updateSettings(_draft());
    if (!mounted) return;
    showMessage(context, 'Paramètres enregistrés');
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final store = StoreScope.of(context);
    final t = store.t;
    final ok = await confirm(
      context,
      'Supprimer « ${t.settings.name} » ?',
      'La tontine ${t.settings.code}, ses ${t.members.length} membres et '
          'tous ses paiements seront effacés de cet appareil. '
          'Faites d\'abord une sauvegarde si vous voulez les garder.',
      ok: 'Supprimer',
    );
    if (!ok || !mounted) return;
    await store.deleteTontine(t);
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Widget _dropdownTile<T>({
    required IconData icon,
    required String title,
    required bool enabled,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T> onChanged,
  }) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        enabled: enabled,
        leading: Icon(icon),
        title: Text(title),
        trailing: DropdownButton<T>(
          value: value,
          onChanged: enabled ? (v) => setState(() => onChanged(v as T)) : null,
          items: items,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final creating = widget.creating || !store.hasCurrent;
    final canCalendar = creating || store.canChangeCalendar;
    final cur = _currency.text.isEmpty ? 'GNF' : _currency.text;
    final started = !creating && store.cycleStarted;
    final exceptId = creating ? null : store.t.id;

    return Scaffold(
      appBar: AppBar(
        title: Text(creating ? 'Nouvelle tontine' : 'Paramètres'),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (creating)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: Text(
                    'Donnez un nom et un code à la tontine, puis réglez-la. '
                    'Tout pourra être modifié plus tard dans Paramètres.'),
              ),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                  labelText: 'Nom de la tontine',
                  hintText: 'Ex. : Tontine des Amis',
                  border: OutlineInputBorder()),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nom obligatoire' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _code,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9-]')),
                LengthLimitingTextInputFormatter(12),
              ],
              decoration: InputDecoration(
                labelText: 'Code de la tontine',
                helperText: 'Code unique pour la reconnaître (lettres, chiffres, tiret)',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: 'Proposer un autre code',
                  icon: const Icon(Icons.autorenew),
                  onPressed: () =>
                      setState(() => _code.text = store.generateCode()),
                ),
              ),
              validator: (v) {
                final code = TontineStore.normalizeCode(v ?? '');
                if (code.length < 3) return 'Au moins 3 caractères';
                if (!store.isCodeAvailable(code, exceptId: exceptId)) {
                  return 'Ce code est déjà utilisé par une autre tontine';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _maxMembers,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                  labelText: 'Nombre maximum de membres',
                  border: OutlineInputBorder()),
              validator: (v) {
                final n = int.tryParse(v ?? '');
                return (n == null || n < 1) ? 'Au moins 1 membre' : null;
              },
            ),
            const SectionTitle('Rythme des cotisations'),
            if (!canCalendar)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Le rythme et le calendrier ne peuvent plus être modifiés car '
                  'des cotisations ont déjà été enregistrées.',
                  style: TextStyle(fontStyle: FontStyle.italic),
                ),
              ),
            SegmentedButton<Frequency>(
              segments: [
                for (final fr in Frequency.values)
                  ButtonSegment(
                    value: fr,
                    label: Text(fr.label,
                        style: const TextStyle(fontSize: 12)),
                  ),
              ],
              selected: {_frequency},
              showSelectedIcon: false,
              onSelectionChanged: canCalendar
                  ? (s) => setState(() => _frequency = s.first)
                  : null,
            ),
            const SizedBox(height: 4),
            if (_frequency == Frequency.hebdomadaire)
              _dropdownTile<int>(
                icon: Icons.calendar_view_week,
                title: 'Jour de cotisation',
                enabled: canCalendar,
                value: _weekday,
                items: [
                  for (var i = 1; i <= 7; i++)
                    DropdownMenuItem(value: i, child: Text(f.weekdayName(i))),
                ],
                onChanged: (v) => _weekday = v,
              ),
            if (_frequency == Frequency.mensuel ||
                _frequency == Frequency.trimestriel)
              _dropdownTile<int>(
                icon: Icons.calendar_month,
                title: 'Jour du mois',
                enabled: canCalendar,
                value: _dayOfMonth,
                items: [
                  for (var d = 1; d <= 28; d++)
                    DropdownMenuItem(value: d, child: Text('le $d')),
                ],
                onChanged: (v) => _dayOfMonth = v,
              ),
            _dropdownTile<int>(
              icon: Icons.schedule,
              title: 'Heure limite',
              enabled: canCalendar,
              value: _hour,
              items: [
                for (var h = 0; h < 24; h++)
                  DropdownMenuItem(value: h, child: Text('${h}h00')),
              ],
              onChanged: (v) => _hour = v,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              enabled: canCalendar,
              leading: const Icon(Icons.event),
              title: const Text('Date de début'),
              subtitle: Text(f.date(_start)),
              trailing: const Icon(Icons.edit, size: 18),
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _start,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (d != null) setState(() => _start = d);
              },
            ),
            const SectionTitle('Montants'),
            AmountField(
              controller: _amount,
              label: 'Montant d\'une main (${_frequency.per})',
              suffix: cur,
              helper: started
                  ? 'Le cycle a commencé : un changement s\'appliquera au prochain cycle'
                  : 'Une demi-main paie la moitié, 2 mains paient le double',
            ),
            const SizedBox(height: 12),
            AmountField(
              controller: _membership,
              label: "Frais d'adhésion / d'organisation (pour l'administrateur)",
              suffix: cur,
              allowZero: true,
              helper: creating ? null : 'S\'applique aux nouveaux membres',
            ),
            const SizedBox(height: 12),
            AmountField(
              controller: _penalty,
              label: 'Pénalité de retard (pour l\'administrateur)',
              suffix: cur,
              allowZero: true,
              helper: started ? 'S\'appliquera au prochain cycle' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _delay,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Délai avant pénalité',
                suffixText: 'heures après l\'échéance',
                border: OutlineInputBorder(),
              ),
              validator: (v) => int.tryParse(v ?? '') == null
                  ? 'Nombre d\'heures obligatoire'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _payoutDelay,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Délai entre collecte et remise',
                suffixText: 'jours',
                helperText: 'La cagnotte est remise ce nombre de jours après la collecte',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  int.tryParse(v ?? '') == null ? 'Nombre de jours obligatoire' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _currency,
              decoration: const InputDecoration(
                  labelText: 'Devise', border: OutlineInputBorder()),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check),
              label: Text(creating ? 'Créer la tontine' : 'Enregistrer'),
            ),
            if (!creating) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: _delete,
                style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Supprimer cette tontine'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
