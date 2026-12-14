import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../format.dart' as f;
import '../models.dart';
import '../report_pdf.dart';
import '../store.dart';
import '../tontine.dart';
import '../widgets.dart';

enum _Period { semaine, mois, tout, choix }

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  _Period _period = _Period.mois;
  DateTimeRange? _custom;

  DateTimeRange _range(Tontine t, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return switch (_period) {
      _Period.semaine =>
        DateTimeRange(start: today.subtract(const Duration(days: 6)), end: today),
      _Period.mois =>
        DateTimeRange(start: DateTime(now.year, now.month, 1), end: today),
      _Period.tout => DateTimeRange(
          start: t.settings.startDate.isAfter(today)
              ? today
              : t.settings.startDate,
          end: today),
      _Period.choix => _custom ??
          DateTimeRange(start: DateTime(now.year, now.month, 1), end: today),
    };
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1),
      initialDateRange: _custom,
    );
    if (r != null) {
      setState(() {
        _custom = r;
        _period = _Period.choix;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final t = store.t;
    final now = store.now();
    final cur = t.settings.currency;
    final range = _range(t, now);
    final r = t.report(range.start, range.end, now);
    String m(int v) => f.money(v, cur);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Wrap(spacing: 8, runSpacing: 4, children: [
          ChoiceChip(
            label: const Text('7 derniers jours'),
            selected: _period == _Period.semaine,
            onSelected: (_) => setState(() => _period = _Period.semaine),
          ),
          ChoiceChip(
            label: Text('${f.monthName(now.month)} ${now.year}'),
            selected: _period == _Period.mois,
            onSelected: (_) => setState(() => _period = _Period.mois),
          ),
          ChoiceChip(
            label: const Text('Depuis le début'),
            selected: _period == _Period.tout,
            onSelected: (_) => setState(() => _period = _Period.tout),
          ),
          ChoiceChip(
            label: const Text('Choisir les dates'),
            selected: _period == _Period.choix,
            onSelected: (_) => _pickRange(),
          ),
        ]),
        const SizedBox(height: 8),
        Text('Période : ${periodLabel(r)}',
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        StatRow(children: [
          StatCard(label: 'Cotisations collectées', value: m(r.cotisations), icon: Icons.payments),
          StatCard(label: 'Cagnottes remises', value: m(r.remises), icon: Icons.savings),
        ]),
        StatRow(children: [
          StatCard(label: 'Adhésions', value: m(r.adhesions), icon: Icons.badge),
          StatCard(label: 'Pénalités', value: m(r.penalites), icon: Icons.gavel),
        ]),
        StatRow(children: [
          StatCard(
              label: 'Caisse administrateur',
              value: m(r.caisseAdmin),
              icon: Icons.account_balance_wallet),
          StatCard(
              label: 'Cagnotte à remettre',
              value: m(r.cagnotteEnAttente),
              icon: Icons.hourglass_top),
        ]),
        StatRow(children: [
          StatCard(
              label: 'Paiements en retard',
              value: '${r.lateCount}',
              icon: Icons.schedule,
              color: r.lateCount > 0 ? Colors.red.shade700 : null),
          StatCard(
              label: 'Cotisations attendues',
              value: m(r.expectedCotisations),
              icon: Icons.flag),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: () async {
                final bytes = await buildReportPdf(r, t.settings);
                await Printing.sharePdf(
                  bytes: bytes,
                  filename:
                      'rapport_${t.settings.code}_${f.date(r.from).replaceAll('/', '-')}_${f.date(r.to).replaceAll('/', '-')}.pdf',
                );
              },
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('PDF'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(
                    text: buildReportText(r, t.settings)));
                if (context.mounted) {
                  showMessage(context,
                      'Rapport copié : collez-le dans WhatsApp ou un SMS');
                }
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copier le texte'),
            ),
          ),
        ]),
        const SectionTitle('Détail par membre'),
        if (r.rows.isEmpty) const Text('Aucune activité sur cette période.'),
        for (final row in r.rows)
          Card(
            child: ListTile(
              title: Text('${row.member.name}${row.hasTaken ? '  ✓ a ramassé' : ''}'),
              subtitle: Text(
                '${partsLabel(row.parts)} · cotisé ${m(row.cotisations)}'
                '${row.received > 0 ? ' · reçu ${m(row.received)}' : ''}'
                '${row.lateWeeks > 0 ? '\n${row.lateWeeks} retard(s)' : ''}'
                '${row.penaltiesIncurred > 0 ? ' · pénalités ${m(row.penaltiesIncurred)}' : ''}',
              ),
              trailing: row.resteDu > 0
                  ? Text('Doit\n${m(row.resteDu)}',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                          color: Colors.red.shade700,
                          fontWeight: FontWeight.w600))
                  : Icon(Icons.check_circle, color: Colors.green.shade600),
            ),
          ),
      ],
    );
  }
}
