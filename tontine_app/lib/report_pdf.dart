// Rapport d'activités : version PDF et version texte (WhatsApp / SMS).
// Police PDF standard : uniquement des caractères Latin-1 (pas de « — »).

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'format.dart' as f;
import 'models.dart';
import 'tontine.dart';

String periodLabel(Report r) => r.from == r.to
    ? 'le ${f.date(r.from)}'
    : 'du ${f.date(r.from)} au ${f.date(r.to)}';

String _parts(double p) =>
    p == p.roundToDouble() ? '${p.toInt()}' : p.toString().replaceAll('.', ',');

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

  pw.Widget title(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
        child: pw.Text(text,
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
      );

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(32),
    build: (context) => [
      pw.Text("Rapport d'activités - $name",
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 4),
      pw.Text('Période : ${periodLabel(r)}'),
      pw.Text('Édité le ${f.dateTime(DateTime.now())}',
          style: const pw.TextStyle(color: PdfColors.grey700)),
      title('Mouvements de la période'),
      line('Cotisations collectées', m(r.cotisations)),
      line('Cotisations attendues', m(r.expectedCotisations)),
      line('Cagnottes remises', m(r.remises)),
      line('Adhésions (frais d\'organisation)', m(r.adhesions)),
      line('Pénalités', m(r.penalites)),
      line('Paiements en retard', '${r.lateCount}'),
      title('Situation à la fin de la période'),
      line('Caisse administrateur (adhésions + pénalités)', m(r.caisseAdmin),
          bold: true),
      line('Cagnotte collectée pas encore remise', m(r.cagnotteEnAttente),
          bold: true),
      title('Détail par membre'),
      pw.TableHelper.fromTextArray(
        headers: [
          'Membre',
          'Mains',
          'Cotisé',
          'Reçu',
          'A ramassé',
          'Retards',
          'Reste dû',
        ],
        data: [
          for (final row in r.rows)
            [
              row.member.name,
              _parts(row.parts),
              f.money(row.cotisations, ''),
              f.money(row.received, ''),
              row.hasTaken ? 'oui' : 'non',
              '${row.lateWeeks}',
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
  final cur = s.currency;
  String m(int v) => f.money(v, cur);
  final b = StringBuffer()
    ..writeln("*Rapport d'activités — ${s.name} (${s.code})*")
    ..writeln('Période : ${periodLabel(r)}')
    ..writeln()
    ..writeln('Cotisations collectées : ${m(r.cotisations)}')
    ..writeln('Cagnottes remises : ${m(r.remises)}')
    ..writeln('Adhésions : ${m(r.adhesions)}')
    ..writeln('Pénalités : ${m(r.penalites)}')
    ..writeln('Paiements en retard : ${r.lateCount}')
    ..writeln()
    ..writeln('Caisse administrateur : ${m(r.caisseAdmin)}')
    ..writeln('Cagnotte à remettre : ${m(r.cagnotteEnAttente)}')
    ..writeln()
    ..writeln('*Par membre* (reçu / reste dû)');
  for (final row in r.rows) {
    b.writeln('- ${row.member.name}${row.hasTaken ? ' ✓' : ''} : '
        '${m(row.received)} / ${m(row.resteDu)}');
  }
  return b.toString();
}
