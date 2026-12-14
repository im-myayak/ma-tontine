import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tontine/models.dart';
import 'package:tontine/tontine.dart';

/// Tontine de test : début lundi 7 décembre 2026, échéance le lundi à 18h,
/// 50 000 GNF par semaine, pénalité 10 000 GNF après 48 h, adhésion 20 000.
Tontine makeTontine() => Tontine(
      settings: TontineSettings(
        name: 'Test',
        maxMembers: 20,
        membershipFee: 20000,
        penaltyDelayHours: 48,
        dueWeekday: DateTime.monday,
        dueHour: 18,
        startDate: DateTime(2026, 12, 7),
        currency: 'GNF',
        amountRules: const [
          AmountRule(fromWeek: 0, weeklyAmount: 50000, penaltyAmount: 10000),
        ],
      ),
    );

Member addMember(Tontine t, String id, {int joinWeek = 0}) {
  final m = Member(
      id: id, name: id, phone: '', joinWeek: joinWeek, membershipFee: 20000);
  t.members.add(m);
  return m;
}

int _n = 0;
void pay(Tontine t, Member m, PaymentKind kind, int amount, DateTime date,
        {int? week}) =>
    t.payments.add(Payment(
      id: '${_n++}',
      memberId: m.id,
      kind: kind,
      week: week,
      amount: amount,
      method: 'Orange Money',
      reference: 'REF',
      date: date,
    ));

void main() {
  test('calendrier : échéances hebdomadaires et semaine en cours', () {
    final t = makeTontine();
    expect(t.dueDate(0), DateTime(2026, 12, 7, 18));
    expect(t.dueDate(1), DateTime(2026, 12, 14, 18));
    expect(t.deadline(0), DateTime(2026, 12, 9, 18));
    expect(t.currentWeek(DateTime(2026, 12, 1)), -1);
    expect(t.currentWeek(DateTime(2026, 12, 7, 10)), 0);
    expect(t.currentWeek(DateTime(2026, 12, 7, 19)), 1);
    expect(t.currentWeek(DateTime(2026, 12, 14, 18)), 1);
    expect(t.currentWeek(DateTime(2026, 12, 15)), 2);
  });

  test('première échéance repoussée au bon jour de la semaine', () {
    final t = makeTontine()..settings.startDate = DateTime(2026, 12, 9); // mercredi
    expect(t.firstDue, DateTime(2026, 12, 14, 18)); // lundi suivant
  });

  test('paiement à temps : pas de pénalité', () {
    final t = makeTontine();
    final m = addMember(t, 'awa');
    pay(t, m, PaymentKind.cotisation, 50000, DateTime(2026, 12, 7, 12), week: 0);
    final now = DateTime(2026, 12, 20);
    expect(t.status(m, 0, now), WeekStatus.paye);
    expect(t.penaltyApplies(m, 0, now), isFalse);
  });

  test('paiement dans le délai de 48 h : pas de pénalité', () {
    final t = makeTontine();
    final m = addMember(t, 'awa');
    pay(t, m, PaymentKind.cotisation, 50000, DateTime(2026, 12, 9, 17), week: 0);
    expect(t.penaltyApplies(m, 0, DateTime(2026, 12, 20)), isFalse);
  });

  test('paiement après 48 h : pénalité', () {
    final t = makeTontine();
    final m = addMember(t, 'awa');
    pay(t, m, PaymentKind.cotisation, 50000, DateTime(2026, 12, 10), week: 0);
    final now = DateTime(2026, 12, 11);
    expect(t.status(m, 0, now), WeekStatus.payeEnRetard);
    expect(t.penaltyApplies(m, 0, now), isTrue);
  });

  test('paiement partiel puis non soldé : en retard', () {
    final t = makeTontine();
    final m = addMember(t, 'awa');
    pay(t, m, PaymentKind.cotisation, 20000, DateTime(2026, 12, 7), week: 0);
    expect(t.status(m, 0, DateTime(2026, 12, 8)), WeekStatus.partiel);
    expect(t.status(m, 0, DateTime(2026, 12, 10)), WeekStatus.enRetard);
    expect(t.remainingFor(m, 0), 30000);
  });

  test('pénalité annulée par l\'administrateur', () {
    final t = makeTontine();
    final m = addMember(t, 'awa');
    t.waivedPenalties.add(Tontine.penaltyKey(m.id, 0));
    expect(t.isLate(m, 0, DateTime(2026, 12, 11)), isTrue);
    expect(t.penaltyApplies(m, 0, DateTime(2026, 12, 11)), isFalse);
  });

  test('résumé du membre : épargne, dettes, pénalités', () {
    final t = makeTontine();
    final m = addMember(t, 'awa');
    pay(t, m, PaymentKind.adhesion, 20000, DateTime(2026, 12, 7));
    pay(t, m, PaymentKind.cotisation, 50000, DateTime(2026, 12, 7), week: 0);
    // Semaine 1 (échéance 14/12) non payée ; on est le 17/12.
    final s = t.summary(m, DateTime(2026, 12, 17));
    expect(s.epargne, 50000);
    expect(s.adhesionDue, 0);
    // semaine 1 non payée + semaine 2 en cours
    expect(s.cotisationDue, 100000);
    expect(s.penaltiesIncurred, 10000);
    expect(s.totalDue, 110000);
  });

  test('changement de montant : seulement à partir de la semaine indiquée', () {
    final t = makeTontine();
    t.setAmounts(fromWeek: 3, weeklyAmount: 100000, penaltyAmount: 15000);
    expect(t.weeklyAmount(2), 50000);
    expect(t.weeklyAmount(3), 100000);
    expect(t.penaltyAmount(10), 15000);
    t.setAmounts(fromWeek: 5, weeklyAmount: 75000, penaltyAmount: 15000);
    expect(t.weeklyAmount(4), 100000);
    expect(t.weeklyAmount(5), 75000);
    // Refaire la règle de la semaine 3 supprime les suivantes.
    t.setAmounts(fromWeek: 3, weeklyAmount: 60000, penaltyAmount: 10000);
    expect(t.weeklyAmount(8), 60000);
  });

  test('membre retiré : ne doit plus cotiser', () {
    final t = makeTontine();
    final m = addMember(t, 'awa')..leftWeek = 2;
    expect(t.owes(m, 1), isTrue);
    expect(t.owes(m, 2), isFalse);
  });

  test('rapport sur une période', () {
    final t = makeTontine();
    final a = addMember(t, 'awa');
    final b = addMember(t, 'bah');
    pay(t, a, PaymentKind.adhesion, 20000, DateTime(2026, 12, 7));
    pay(t, a, PaymentKind.cotisation, 50000, DateTime(2026, 12, 7), week: 0);
    pay(t, b, PaymentKind.cotisation, 50000, DateTime(2026, 12, 12), week: 0);
    pay(t, b, PaymentKind.penalite, 10000, DateTime(2026, 12, 12));
    final r = t.report(DateTime(2026, 12, 1), DateTime(2026, 12, 13),
        DateTime(2026, 12, 13));
    expect(r.weeks, [0]);
    expect(r.cotisations, 100000);
    expect(r.adhesions, 20000);
    expect(r.penalites, 10000);
    expect(r.encaisse, 130000);
    expect(r.expectedCotisations, 100000);
    expect(r.lateCount, 1);
    expect(r.totalEpargne, 100000);
    expect(r.caisseCommune, 30000);
    expect(r.rows.length, 2);
  });

  test('fréquence journalière', () {
    final t = makeTontine()..settings.frequency = Frequency.journalier;
    expect(t.firstDue, DateTime(2026, 12, 7, 18));
    expect(t.dueDate(3), DateTime(2026, 12, 10, 18));
    expect(t.currentWeek(DateTime(2026, 12, 7, 12)), 0);
    expect(t.currentWeek(DateTime(2026, 12, 7, 19)), 1);
    // Un an plus tard : calcul direct, sans boucle sur chaque jour.
    expect(t.currentWeek(DateTime(2027, 12, 7, 12)), 365);
    expect(t.periodName(0), 'Jour 1');
  });

  test('fréquence mensuelle : le jour du mois choisi', () {
    final t = makeTontine()
      ..settings.frequency = Frequency.mensuel
      ..settings.dueDayOfMonth = 5;
    // Début le 7 décembre, après le 5 : première échéance le 5 janvier.
    expect(t.firstDue, DateTime(2027, 1, 5, 18));
    expect(t.dueDate(1), DateTime(2027, 2, 5, 18));
    expect(t.dueDate(11), DateTime(2027, 12, 5, 18));
    expect(t.currentWeek(DateTime(2027, 1, 20)), 1);
    expect(t.deadline(0), DateTime(2027, 1, 7, 18));
    expect(t.periodName(1), 'Mois 2');
  });

  test('fréquence trimestrielle', () {
    final t = makeTontine()
      ..settings.frequency = Frequency.trimestriel
      ..settings.dueDayOfMonth = 10;
    expect(t.firstDue, DateTime(2026, 12, 10, 18));
    expect(t.dueDate(1), DateTime(2027, 3, 10, 18));
    expect(t.dueDate(4), DateTime(2027, 12, 10, 18));
    expect(t.currentWeek(DateTime(2027, 4, 1)), 2);
  });

  test('paiement supprimé : les calculs se mettent à jour', () {
    final t = makeTontine();
    final m = addMember(t, 'awa');
    pay(t, m, PaymentKind.cotisation, 50000, DateTime(2026, 12, 7), week: 0);
    expect(t.remainingFor(m, 0), 0);
    t.payments.clear();
    t.invalidate();
    expect(t.remainingFor(m, 0), 50000);
  });

  test('sauvegarde JSON : aller-retour sans perte', () {
    final t = makeTontine();
    final m = addMember(t, 'awa');
    pay(t, m, PaymentKind.cotisation, 50000, DateTime(2026, 12, 7), week: 0);
    t.waivedPenalties.add(Tontine.penaltyKey(m.id, 1));
    final copy = Tontine.fromJson(
        jsonDecode(jsonEncode(t.toJson())) as Map<String, dynamic>);
    expect(copy.members.single.name, 'awa');
    expect(copy.payments.single.amount, 50000);
    expect(copy.payments.single.kind, PaymentKind.cotisation);
    expect(copy.waivedPenalties, t.waivedPenalties);
    expect(copy.settings.amountRules.single.weeklyAmount, 50000);
    expect(copy.id, t.id);
    expect(copy.settings.frequency, Frequency.hebdomadaire);
  });
}
