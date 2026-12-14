// Règles de calcul de la tontine : semaines, échéances, retards, pénalités,
// soldes et rapports. Aucune dépendance à Flutter : testable seul.

import 'models.dart';

enum WeekStatus { paye, payeEnRetard, partiel, aPayer, enRetard, nonConcerne }

extension WeekStatusLabel on WeekStatus {
  String get label => switch (this) {
        WeekStatus.paye => 'Payé',
        WeekStatus.payeEnRetard => 'Payé en retard',
        WeekStatus.partiel => 'Partiel',
        WeekStatus.aPayer => 'À payer',
        WeekStatus.enRetard => 'En retard',
        WeekStatus.nonConcerne => '—',
      };
}

class MemberSummary {
  final int cotisationsPaid;
  final int retraits;
  final int adhesionPaid;
  final int adhesionDue;
  final int cotisationDue;
  final int penaltiesIncurred;
  final int penaltiesPaid;
  final int lateWeeks;

  const MemberSummary({
    required this.cotisationsPaid,
    required this.retraits,
    required this.adhesionPaid,
    required this.adhesionDue,
    required this.cotisationDue,
    required this.penaltiesIncurred,
    required this.penaltiesPaid,
    required this.lateWeeks,
  });

  int get epargne => cotisationsPaid - retraits;
  int get penaltyDue =>
      penaltiesIncurred > penaltiesPaid ? penaltiesIncurred - penaltiesPaid : 0;
  int get totalDue => adhesionDue + cotisationDue + penaltyDue;
}

class MemberReportRow {
  final Member member;
  final int cotisations;
  final int penaltiesIncurred;
  final int penaltiesPaid;
  final int lateWeeks;
  final int epargne;
  final int resteDu;

  const MemberReportRow({
    required this.member,
    required this.cotisations,
    required this.penaltiesIncurred,
    required this.penaltiesPaid,
    required this.lateWeeks,
    required this.epargne,
    required this.resteDu,
  });
}

class Report {
  final DateTime from;
  final DateTime to;
  final List<int> weeks;
  final int adhesions;
  final int cotisations;
  final int penalites;
  final int retraits;
  final int expectedCotisations;
  final int lateCount;
  final int totalEpargne;
  final int caisseCommune;
  final List<MemberReportRow> rows;

  const Report({
    required this.from,
    required this.to,
    required this.weeks,
    required this.adhesions,
    required this.cotisations,
    required this.penalites,
    required this.retraits,
    required this.expectedCotisations,
    required this.lateCount,
    required this.totalEpargne,
    required this.caisseCommune,
    required this.rows,
  });

  int get encaisse => adhesions + cotisations + penalites;
  int get soldeCaisse => totalEpargne + caisseCommune;
}

/// Une tontine. Dans le code, « week » désigne une période de cotisation
/// (jour, semaine, mois ou trimestre selon la fréquence choisie).
class Tontine {
  final String id;
  TontineSettings settings;
  final List<Member> members;
  final List<Payment> payments;

  /// Pénalités annulées par l'administrateur, clé "memberId|période".
  final Set<String> waivedPenalties;

  Tontine({
    String? id,
    required this.settings,
    List<Member>? members,
    List<Payment>? payments,
    Set<String>? waivedPenalties,
  })  : id = id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        members = members ?? [],
        payments = payments ?? [],
        waivedPenalties = waivedPenalties ?? {};

  // ---------- JSON ----------

  Map<String, dynamic> toJson() => {
        'id': id,
        'settings': settings.toJson(),
        'members': members.map((m) => m.toJson()).toList(),
        'payments': payments.map((p) => p.toJson()).toList(),
        'waivedPenalties': waivedPenalties.toList(),
      };

  factory Tontine.fromJson(Map<String, dynamic> j) => Tontine(
        id: j['id'] as String?,
        settings:
            TontineSettings.fromJson(j['settings'] as Map<String, dynamic>),
        members: (j['members'] as List)
            .map((e) => Member.fromJson(e as Map<String, dynamic>))
            .toList(),
        payments: (j['payments'] as List)
            .map((e) => Payment.fromJson(e as Map<String, dynamic>))
            .toList(),
        waivedPenalties:
            ((j['waivedPenalties'] as List?) ?? []).cast<String>().toSet(),
      );

  // ---------- Calendrier ----------

  Frequency get frequency => settings.frequency;

  /// « Semaine 3 », « Mois 2 », « Jour 15 »…
  String periodName(int week) => '${frequency.unit} ${week + 1}';

  /// Première échéance, à partir de la date de début :
  /// - journalière : le jour même ;
  /// - hebdomadaire : le prochain jour de la semaine choisi ;
  /// - mensuelle / trimestrielle : le prochain jour du mois choisi.
  DateTime get firstDue {
    final s = settings.startDate;
    final h = settings.dueHour;
    switch (frequency) {
      case Frequency.journalier:
        return DateTime(s.year, s.month, s.day, h);
      case Frequency.hebdomadaire:
        final offset = (settings.dueWeekday - s.weekday + 7) % 7;
        return DateTime(s.year, s.month, s.day + offset, h);
      case Frequency.mensuel:
      case Frequency.trimestriel:
        final d = settings.dueDayOfMonth;
        return s.day <= d
            ? DateTime(s.year, s.month, d, h)
            : DateTime(s.year, s.month + 1, d, h);
    }
  }

  DateTime dueDate(int week) {
    final f = firstDue;
    return switch (frequency) {
      Frequency.journalier => DateTime(f.year, f.month, f.day + week, f.hour),
      Frequency.hebdomadaire =>
        DateTime(f.year, f.month, f.day + 7 * week, f.hour),
      Frequency.mensuel => DateTime(f.year, f.month + week, f.day, f.hour),
      Frequency.trimestriel =>
        DateTime(f.year, f.month + 3 * week, f.day, f.hour),
    };
  }

  /// Après cette date, une cotisation non soldée entraîne une pénalité.
  DateTime deadline(int week) =>
      dueDate(week).add(Duration(hours: settings.penaltyDelayHours));

  /// Période en cours : celle dont l'échéance est la prochaine
  /// (on « bascule » sur la suivante dès que l'échéance est passée).
  /// -1 si la tontine n'a pas encore commencé.
  int currentWeek(DateTime now) {
    final s = settings.startDate;
    if (now.isBefore(DateTime(s.year, s.month, s.day))) return -1;
    final f = firstDue;
    if (!now.isAfter(f)) return 0;
    // Estimation directe puis ajustement (rapide même en journalier).
    final days = now.difference(f).inHours / 24;
    var w = (days / frequency.approxDays).floor();
    if (w < 0) w = 0;
    while (now.isAfter(dueDate(w))) {
      w++;
    }
    while (w > 0 && !now.isAfter(dueDate(w - 1))) {
      w--;
    }
    return w;
  }

  // ---------- Montants ----------

  AmountRule ruleFor(int week) {
    var r = settings.amountRules.first;
    for (final x in settings.amountRules) {
      if (x.fromWeek <= week) r = x;
    }
    return r;
  }

  int weeklyAmount(int week) => ruleFor(week).weeklyAmount;
  int penaltyAmount(int week) => ruleFor(week).penaltyAmount;

  /// Change les montants à partir de [fromWeek] (les semaines passées gardent
  /// leurs anciens montants).
  void setAmounts({
    required int fromWeek,
    required int weeklyAmount,
    required int penaltyAmount,
  }) {
    final from = fromWeek < 0 ? 0 : fromWeek;
    final current = ruleFor(from);
    if (current.weeklyAmount == weeklyAmount &&
        current.penaltyAmount == penaltyAmount) {
      return;
    }
    final rules = settings.amountRules.where((r) => r.fromWeek < from).toList()
      ..add(AmountRule(
        fromWeek: from,
        weeklyAmount: weeklyAmount,
        penaltyAmount: penaltyAmount,
      ));
    settings.amountRules = rules;
  }

  // ---------- Membres ----------

  Member? memberById(String id) {
    for (final m in members) {
      if (m.id == id) return m;
    }
    return null;
  }

  bool isActive(Member m, DateTime now) =>
      m.leftWeek == null || m.leftWeek! > currentWeek(now);

  List<Member> activeMembers(DateTime now) =>
      members.where((m) => isActive(m, now)).toList();

  /// Le membre doit-il cotiser pour cette semaine ?
  bool owes(Member m, int week) =>
      week >= m.joinWeek && (m.leftWeek == null || week < m.leftWeek!);

  List<Member> membersOwing(int week) =>
      members.where((m) => owes(m, week)).toList();

  // ---------- Paiements ----------

  Iterable<Payment> paymentsOf(String memberId, {PaymentKind? kind}) =>
      payments.where(
          (p) => p.memberId == memberId && (kind == null || p.kind == kind));

  // Index des cotisations par « membre|période », reconstruit quand la liste
  // des paiements change (indispensable en journalier : des centaines de
  // périodes).
  Map<String, List<Payment>>? _index;
  int _indexedCount = -1;

  /// À appeler après toute modification de [payments].
  void invalidate() => _index = null;

  Map<String, List<Payment>> get _cotisations {
    if (_index == null || _indexedCount != payments.length) {
      final map = <String, List<Payment>>{};
      for (final p in payments) {
        if (p.kind == PaymentKind.cotisation && p.week != null) {
          (map['${p.memberId}|${p.week}'] ??= []).add(p);
        }
      }
      for (final list in map.values) {
        list.sort((a, b) => a.date.compareTo(b.date));
      }
      _index = map;
      _indexedCount = payments.length;
    }
    return _index!;
  }

  List<Payment> cotisationsFor(Member m, int week) =>
      _cotisations['${m.id}|$week'] ?? const [];

  int paidFor(Member m, int week) =>
      cotisationsFor(m, week).fold(0, (s, p) => s + p.amount);

  int remainingFor(Member m, int week) {
    final r = weeklyAmount(week) - paidFor(m, week);
    return r > 0 ? r : 0;
  }

  /// Date à laquelle la cotisation de la semaine a été entièrement payée.
  DateTime? completedAt(Member m, int week) {
    final due = weeklyAmount(week);
    var sum = 0;
    for (final p in cotisationsFor(m, week)) {
      sum += p.amount;
      if (sum >= due) return p.date;
    }
    return null;
  }

  static String penaltyKey(String memberId, int week) => '$memberId|$week';

  bool isWaived(Member m, int week) =>
      waivedPenalties.contains(penaltyKey(m.id, week));

  /// Une pénalité s'applique si la cotisation n'est pas soldée à la date
  /// limite (échéance + délai), sauf si l'administrateur l'a annulée.
  bool isLate(Member m, int week, DateTime now) {
    if (!owes(m, week)) return false;
    final dl = deadline(week);
    final c = completedAt(m, week);
    return c == null ? now.isAfter(dl) : c.isAfter(dl);
  }

  bool penaltyApplies(Member m, int week, DateTime now) =>
      isLate(m, week, now) && !isWaived(m, week);

  WeekStatus status(Member m, int week, DateTime now) {
    if (!owes(m, week)) return WeekStatus.nonConcerne;
    final c = completedAt(m, week);
    if (c != null) {
      return c.isAfter(deadline(week)) ? WeekStatus.payeEnRetard : WeekStatus.paye;
    }
    if (now.isAfter(deadline(week))) return WeekStatus.enRetard;
    if (paidFor(m, week) > 0) return WeekStatus.partiel;
    return WeekStatus.aPayer;
  }

  // ---------- Soldes ----------

  MemberSummary summary(Member m, DateTime now) {
    int sumKind(PaymentKind k) =>
        paymentsOf(m.id, kind: k).fold(0, (s, p) => s + p.amount);

    final adhesionPaid = sumKind(PaymentKind.adhesion);
    final cw = currentWeek(now);
    var cotisationDue = 0;
    var incurred = 0;
    var late = 0;
    for (var w = m.joinWeek; w <= cw; w++) {
      if (!owes(m, w)) continue;
      cotisationDue += remainingFor(m, w);
      if (isLate(m, w, now)) late++;
      if (penaltyApplies(m, w, now)) incurred += penaltyAmount(w);
    }
    return MemberSummary(
      cotisationsPaid: sumKind(PaymentKind.cotisation),
      retraits: sumKind(PaymentKind.retrait),
      adhesionPaid: adhesionPaid,
      adhesionDue: m.membershipFee > adhesionPaid ? m.membershipFee - adhesionPaid : 0,
      cotisationDue: cotisationDue,
      penaltiesIncurred: incurred,
      penaltiesPaid: sumKind(PaymentKind.penalite),
      lateWeeks: late,
    );
  }

  // ---------- Rapport d'activités ----------

  /// Rapport entre deux dates (incluses, à la journée).
  Report report(DateTime from, DateTime to, DateTime now) {
    final start = DateTime(from.year, from.month, from.day);
    final end = DateTime(to.year, to.month, to.day + 1); // exclusif
    bool inPeriod(DateTime d) => !d.isBefore(start) && d.isBefore(end);
    // Pour les pénalités et soldes, on se place à la fin de la période
    // (sans dépasser aujourd'hui).
    final at = end.isAfter(now) ? now : end;

    final cw = currentWeek(at);
    final weeks = <int>[
      for (var w = 0; w <= cw; w++)
        if (inPeriod(dueDate(w))) w,
    ];

    int sumKind(PaymentKind k, [String? memberId]) => payments
        .where((p) =>
            p.kind == k &&
            inPeriod(p.date) &&
            (memberId == null || p.memberId == memberId))
        .fold(0, (s, p) => s + p.amount);

    var expected = 0;
    var lateCount = 0;
    for (final w in weeks) {
      for (final m in membersOwing(w)) {
        expected += weeklyAmount(w);
        if (isLate(m, w, at)) lateCount++;
      }
    }

    int totalUntil(PaymentKind k) => payments
        .where((p) => p.kind == k && p.date.isBefore(end))
        .fold(0, (s, p) => s + p.amount);

    final rows = <MemberReportRow>[];
    for (final m in members) {
      final concerned = weeks.any((w) => owes(m, w)) ||
          payments.any((p) => p.memberId == m.id && inPeriod(p.date));
      if (!concerned) continue;
      var incurred = 0;
      var late = 0;
      for (final w in weeks) {
        if (isLate(m, w, at)) late++;
        if (penaltyApplies(m, w, at)) incurred += penaltyAmount(w);
      }
      final s = summary(m, now);
      rows.add(MemberReportRow(
        member: m,
        cotisations: sumKind(PaymentKind.cotisation, m.id),
        penaltiesIncurred: incurred,
        penaltiesPaid: sumKind(PaymentKind.penalite, m.id),
        lateWeeks: late,
        epargne: payments
            .where((p) => p.memberId == m.id && p.date.isBefore(end))
            .fold(0, (t, p) => switch (p.kind) {
                  PaymentKind.cotisation => t + p.amount,
                  PaymentKind.retrait => t - p.amount,
                  _ => t,
                }),
        resteDu: s.totalDue,
      ));
    }
    rows.sort((a, b) => a.member.name.toLowerCase().compareTo(b.member.name.toLowerCase()));

    return Report(
      from: start,
      to: DateTime(to.year, to.month, to.day),
      weeks: weeks,
      adhesions: sumKind(PaymentKind.adhesion),
      cotisations: sumKind(PaymentKind.cotisation),
      penalites: sumKind(PaymentKind.penalite),
      retraits: sumKind(PaymentKind.retrait),
      expectedCotisations: expected,
      lateCount: lateCount,
      totalEpargne:
          totalUntil(PaymentKind.cotisation) - totalUntil(PaymentKind.retrait),
      caisseCommune:
          totalUntil(PaymentKind.adhesion) + totalUntil(PaymentKind.penalite),
      rows: rows,
    );
  }
}
