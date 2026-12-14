// Rapport d'activités : version PDF et version texte (WhatsApp / SMS).

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'format.dart' as f;
import 'models.dart';
import 'tontine.dart';

String periodLabel(Report r) => r.from == r.to
    ? 'le ${f.date(r.from)}'
    : 'du ${f.date(r.from)} au ${f.date(r.to)}';

Future<Uint8List> buildReportPdf(Report r, TontineSettings s) async {
  final name = '${s.name} (${s.code})';
  final cur = s.currency;
  final doc = pw.Document(title: 'Rapport $name');
  String m(int v) => f.money(v, cur);

  pw.Widget line(String label, String value, {bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(children: [
          pw.Expanded(child: pw.Text(label)),
          pw.Text(value,
              style: bold ? pw.TextStyle(fontWeight: pw.FontWeight.bold) : null),
        ]),
      );

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(32),
    build: (context) => [
      // Police PDF standard : uniquement des caractères Latin-1 (pas de « — »).
      pw.Text("Rapport d'activités - $name",
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 4),
      pw.Text('Période : ${periodLabel(r)}'
          '${r.weeks.isEmpty ? '' : ' (échéances ${r.weeks.first + 1} à ${r.weeks.last + 1})'}'),
      pw.Text('Édité le ${f.dateTime(DateTime.now())}',
          style: const pw.TextStyle(color: PdfColors.grey700)),
      pw.SizedBox(height: 16),
      pw.Text('Encaissements de la période',
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 6),
      line('Cotisations', m(r.cotisations)),
      line('Adhésions', m(r.adhesions)),
      line('Pénalités', m(r.penalites)),
      line('Total encaissé', m(r.encaisse), bold: true),
      line("Retraits d'épargne", m(r.retraits)),
      pw.SizedBox(height: 8),
      line('Cotisations attendues (échéances de la période)',
          m(r.expectedCotisations)),
      line('Paiements en retard', '${r.lateCount}'),
      pw.SizedBox(height: 12),
      pw.Text('Situation à la fin de la période',
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 6),
      line('Épargne totale des membres', m(r.totalEpargne)),
      line('Caisse commune (adhésions + pénalités)', m(r.caisseCommune)),
      line('Solde total de la tontine', m(r.soldeCaisse), bold: true),
      pw.SizedBox(height: 16),
      pw.Text('Détail par membre',
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 6),
      pw.TableHelper.fromTextArray(
        headers: [
          'Membre',
          'Cotisations',
          'Retards',
          'Pénalités',
          'Pén. payées',
          'Épargne',
          'Reste dû',
        ],
        data: [
          for (final row in r.rows)
            [
              row.member.name,
              f.money(row.cotisations, ''),
              '${row.lateWeeks}',
              f.money(row.penaltiesIncurred, ''),
              f.money(row.penaltiesPaid, ''),
              f.money(row.epargne, ''),
              f.money(row.resteDu, ''),
            ],
        ],
        headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
        cellStyle: const pw.TextStyle(fontSize: 9),
        headerDecoration:
            const pw.BoxDecoration(color: PdfColor.fromInt(0xFFD5EFE4)),
        cellAlignments: {
          for (var i = 1; i < 7; i++) i: pw.Alignment.centerRight,
        },
      ),
      pw.SizedBox(height: 6),
      pw.Text('Montants en $cur. « Reste dû » = situation au jour de l\'édition.',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
    ],
  ));
  return doc.save();
}

String buildReportText(Report r, TontineSettings s) {
  final name = '${s.name} (${s.code})';
  final cur = s.currency;
  String m(int v) => f.money(v, cur);
  final b = StringBuffer()
    ..writeln("*Rapport d'activités — $name*")
    ..writeln('Période : ${periodLabel(r)}')
    ..writeln()
    ..writeln('Cotisations : ${m(r.cotisations)}')
    ..writeln('Adhésions : ${m(r.adhesions)}')
    ..writeln('Pénalités : ${m(r.penalites)}')
    ..writeln('Total encaissé : ${m(r.encaisse)}')
    ..writeln("Retraits d'épargne : ${m(r.retraits)}")
    ..writeln('Paiements en retard : ${r.lateCount}')
    ..writeln()
    ..writeln('Épargne totale : ${m(r.totalEpargne)}')
    ..writeln('Caisse commune : ${m(r.caisseCommune)}')
    ..writeln('Solde total : ${m(r.soldeCaisse)}')
    ..writeln()
    ..writeln('*Par membre* (épargne / reste dû)');
  for (final row in r.rows) {
    b.writeln('- ${row.member.name} : ${m(row.epargne)} / ${m(row.resteDu)}');
  }
  return b.toString();
}
