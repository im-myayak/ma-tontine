import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tontine/models.dart';
import 'package:tontine/tontine.dart';

/// Tontine de test : début lundi 7 décembre 2026, collecte le lundi à 18h,
/// 50 000 GNF par main, pénalité 10 000 GNF après 48 h, remise 2 jours après.
Tontine makeTontine() => Tontine(
      settings: TontineSettings(
        name: 'Test',
        maxMembers: 20,
        amount: 50000,
        membershipFee: 20000,
        penaltyAmount: 10000,
        penaltyDelayHours: 48,
        payoutDelayDays: 2,
        dueWeekday: DateTime.monday,
        dueHour: 18,
        startDate: DateTime(2026, 12, 7),
        currency: 'GNF',
      ),
    );

Member addMember(Tontine t, String id, [double parts = 1]) {
  final m = Member(
      id: id, name: id, phone: '', parts: parts, membershipFee: 20000);
  t.members.add(m);
  return m;
}

int _n = 0;
String gen() => 's${_n++}';

/// Crée le premier cycle à partir des membres inscrits.
Cycle startCycle(Tontine t) {
  final c = t.newCycle(number: 1, startWeek: 0, idGen: gen);
  t.cycles.add(c);
  return c;
}

void pay(Tontine t, Member m, int amount, DateTime date, int week) =>
    t.payments.add(Payment(
      id: gen(),
      memberId: m.id,
      kind: PaymentKind.cotisation,
      week: week,
      amount: amount,
      method: 'Orange Money',
      reference: 'REF',
      date: date,
    ));

void remise(Tontine t, Slot s, SlotShare sh, DateTime date) {
  final c = t.cycleOfSlot(s.id)!;
  t.payments.add(Payment(
    id: gen(),
    memberId: sh.memberId,
    kind: PaymentKind.remise,
    slotId: s.id,
    amount: t.shareAmount(c, sh),
    method: 'Orange Money',
    date: date,
  ));
}

List<String> order(Tontine t, Cycle c) => c.slots.map(t.slotLabel).toList();

void main() {
  test('calendrier : collecte et remise 2 jours après', () {
    final t = makeTontine();
    expect(t.dueDate(0), DateTime(2026, 12, 7, 18));
    expect(t.payoutDate(0), DateTime(2026, 12, 9, 18));
    expect(t.dueDate(1), DateTime(2026, 12, 14, 18));
    expect(t.currentWeek(DateTime(2026, 12, 1)), -1);
    expect(t.currentWeek(DateTime(2026, 12, 7, 19)), 1);
  });

  test('fréquences journalière, mensuelle, trimestrielle', () {
    final d = makeTontine()..settings.frequency = Frequency.journalier;
    expect(d.dueDate(3), DateTime(2026, 12, 10, 18));
    expect(d.currentWeek(DateTime(2027, 12, 7, 12)), 365);
    final m = makeTontine()
      ..settings.frequency = Frequency.mensuel
      ..settings.dueDayOfMonth = 5;
    expect(m.firstDue, DateTime(2027, 1, 5, 18));
    expect(m.dueDate(11), DateTime(2027, 12, 5, 18));
    final q = makeTontine()
      ..settings.frequency = Frequency.trimestriel
      ..settings.dueDayOfMonth = 10;
    expect(q.dueDate(1), DateTime(2027, 3, 10, 18));
  });

  test('ordre par défaut : inscription, 2e mains après tous les 1ers tours', () {
    final t = makeTontine();
    addMember(t, 'A');
    addMember(t, 'B', 2);
    addMember(t, 'C');
    final c = startCycle(t);
    expect(order(t, c), ['A', 'B', 'C', 'B']);
    expect(c.totalParts, 4);
    expect(t.pot(c), 200000);
  });

  test('demi-mains associées deux par deux, 1 main ½', () {
    final t = makeTontine();
    addMember(t, 'A');
    addMember(t, 'B', 0.5);
    addMember(t, 'C', 1.5);
    addMember(t, 'D', 0.5);
    final c = startCycle(t);
    // 1er passage : A, B(½)+D(½), C ; puis la demi-main restante de C seule.
    expect(order(t, c), ['A', 'B (½) + D (½)', 'C', 'C (½)']);
    expect(t.unpairedHalves(c), 1); // total 3,5 mains : il manque un associé
    expect(t.pot(c), 175000);
    final half = c.slots[1];
    expect(t.shareAmount(c, half.shares.first), 87500);
  });

  test('cotisation = montant × mains', () {
    final t = makeTontine();
    final a = addMember(t, 'A', 2);
    final b = addMember(t, 'B', 0.5);
    startCycle(t);
    expect(t.dueFor(a, 0), 100000);
    expect(t.dueFor(b, 0), 25000);
    expect(t.expectedFor(0), 125000);
  });

  test('collecte complète seulement quand tout le monde a payé', () {
    final t = makeTontine();
    final a = addMember(t, 'A');
    final b = addMember(t, 'B');
    startCycle(t);
    pay(t, a, 50000, DateTime(2026, 12, 7), 0);
    expect(t.isCollectionComplete(0), isFalse);
    pay(t, b, 50000, DateTime(2026, 12, 8), 0);
    expect(t.isCollectionComplete(0), isTrue);
    expect(t.collectedFor(0), 100000);
  });

  test('retard après 48 h : pénalité', () {
    final t = makeTontine();
    final a = addMember(t, 'A');
    startCycle(t);
    pay(t, a, 50000, DateTime(2026, 12, 10), 0);
    expect(t.status(a, 0, DateTime(2026, 12, 11)), WeekStatus.payeEnRetard);
    expect(t.penaltyApplies(a, 0, DateTime(2026, 12, 11)), isTrue);
    t.waivedPenalties.add(Tontine.penaltyKey(a.id, 0));
    expect(t.penaltyApplies(a, 0, DateTime(2026, 12, 11)), isFalse);
  });

  test('remise : tour verrouillé, a déjà pris, cycle complet', () {
    final t = makeTontine();
    final a = addMember(t, 'A');
    final b = addMember(t, 'B');
    final c = startCycle(t);
    expect(t.isSlotLocked(c.slots[0]), isFalse);
    remise(t, c.slots[0], c.slots[0].shares.first, DateTime(2026, 12, 9));
    expect(t.isSlotLocked(c.slots[0]), isTrue);
    expect(t.hasTaken(a, c), isTrue);
    expect(t.hasTaken(b, c), isFalse);
    expect(t.isCycleComplete(c), isFalse);
    remise(t, c.slots[1], c.slots[1].shares.first, DateTime(2026, 12, 16));
    expect(t.isCycleComplete(c), isTrue);
    expect(t.summary(a, DateTime(2026, 12, 9)).received, 100000);
  });

  test('celui qui a déjà pris doit encore cotiser', () {
    final t = makeTontine();
    final a = addMember(t, 'A');
    addMember(t, 'B');
    final c = startCycle(t);
    pay(t, a, 50000, DateTime(2026, 12, 7), 0);
    remise(t, c.slots[0], c.slots[0].shares.first, DateTime(2026, 12, 9));
    // Le 15 décembre, la collecte du tour 2 (14/12) est passée.
    final s = t.summary(a, DateTime(2026, 12, 15));
    expect(s.cotisationDue, 50000);
  });

  test('membres hors cycle : ne doivent rien', () {
    final t = makeTontine();
    addMember(t, 'A');
    startCycle(t);
    final late = addMember(t, 'Z'); // inscrit après le début
    expect(t.owes(late, 0), isFalse);
    expect(t.dueFor(late, 0), 0);
  });

  test('rapport : cotisations, remises, caisse admin', () {
    final t = makeTontine();
    final a = addMember(t, 'A');
    final b = addMember(t, 'B');
    final c = startCycle(t);
    t.payments.add(Payment(
        id: gen(),
        memberId: a.id,
        kind: PaymentKind.adhesion,
        amount: 20000,
        method: 'Espèces',
        date: DateTime(2026, 12, 7)));
    pay(t, a, 50000, DateTime(2026, 12, 7), 0);
    pay(t, b, 50000, DateTime(2026, 12, 10), 0); // en retard
    t.payments.add(Payment(
        id: gen(),
        memberId: b.id,
        kind: PaymentKind.penalite,
        amount: 10000,
        method: 'Espèces',
        date: DateTime(2026, 12, 10)));
    remise(t, c.slots[0], c.slots[0].shares.first, DateTime(2026, 12, 10));
    final r = t.report(DateTime(2026, 12, 1), DateTime(2026, 12, 13),
        DateTime(2026, 12, 13));
    expect(r.weeks, [0]);
    expect(r.cotisations, 100000);
    expect(r.remises, 100000);
    expect(r.caisseAdmin, 30000);
    expect(r.cagnotteEnAttente, 0);
    expect(r.lateCount, 1);
    expect(r.rows.firstWhere((x) => x.member.id == 'A').hasTaken, isTrue);
  });

  test('sauvegarde JSON : aller-retour sans perte', () {
    final t = makeTontine();
    addMember(t, 'A', 1.5);
    addMember(t, 'B', 0.5);
    final c = startCycle(t);
    remise(t, c.slots[0], c.slots[0].shares.first, DateTime(2026, 12, 9));
    final copy = Tontine.fromJson(
        jsonDecode(jsonEncode(t.toJson())) as Map<String, dynamic>);
    expect(copy.members.first.parts, 1.5);
    expect(copy.cycles.single.slots.length, c.slots.length);
    expect(copy.isSlotLocked(copy.cycle.slots[0]), isTrue);
    expect(copy.pot(copy.cycle), 100000);
  });

  test('ancienne sauvegarde (mode épargne) : un cycle est créé', () {
    final old = {
      'settings': {
        'name': 'Ancienne',
        'maxMembers': 20,
        'membershipFee': 20000,
        'penaltyDelayHours': 48,
        'dueWeekday': 1,
        'dueHour': 18,
        'startDate': '2026-12-07T00:00:00.000',
        'currency': 'GNF',
        'amountRules': [
          {'fromWeek': 0, 'weeklyAmount': 50000, 'penaltyAmount': 10000}
        ],
      },
      'members': [
        {'id': 'm1', 'name': 'Awa', 'phone': '', 'joinWeek': 0, 'membershipFee': 20000}
      ],
      'payments': [],
    };
    final t = Tontine.fromJson(old);
    expect(t.settings.amount, 50000);
    expect(t.cycles.single.slots.length, 1);
    expect(t.members.single.parts, 1);
  });
}
