// Règles de calcul de la tontine rotative : calendrier, cycles, ordre de
// passage, cotisations, retards, pénalités, remises et rapports.
// Aucune dépendance à Flutter : testable seul.
//
// Dans le code, « week » désigne une période de collecte (jour, semaine,
// mois ou trimestre selon la fréquence), numérotée depuis le début.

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
  final int received;
  final int adhesionPaid;
  final int adhesionDue;
  final int cotisationDue;
  final int penaltiesIncurred;
  final int penaltiesPaid;
  final int lateWeeks;

  const MemberSummary({
    required this.cotisationsPaid,
    required this.received,
    required this.adhesionPaid,
    required this.adhesionDue,
    required this.cotisationDue,
    required this.penaltiesIncurred,
    required this.penaltiesPaid,
    required this.lateWeeks,
  });

  int get penaltyDue =>
      penaltiesIncurred > penaltiesPaid ? penaltiesIncurred - penaltiesPaid : 0;
  int get totalDue => adhesionDue + cotisationDue + penaltyDue;
}

class MemberReportRow {
  final Member member;
  final double parts;
  final int cotisations;
  final int received;
  final int penaltiesIncurred;
  final int lateWeeks;
  final bool hasTaken;
  final int resteDu;

  const MemberReportRow({
    required this.member,
    required this.parts,
    required this.cotisations,
    required this.received,
    required this.penaltiesIncurred,
    required this.lateWeeks,
    required this.hasTaken,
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
  final int remises;
  final int expectedCotisations;
  final int lateCount;

  /// Adhésions + pénalités : argent de l'administrateur.
  final int caisseAdmin;

  /// Cotisations collectées mais pas encore remises.
  final int cagnotteEnAttente;
  final List<MemberReportRow> rows;

  const Report({
    required this.from,
    required this.to,
    required this.weeks,
    required this.adhesions,
    required this.cotisations,
    required this.penalites,
    required this.remises,
    required this.expectedCotisations,
    required this.lateCount,
    required this.caisseAdmin,
    required this.cagnotteEnAttente,
    required this.rows,
  });

  int get encaisse => adhesions + cotisations + penalites;
}

class Tontine {
  final String id;
  TontineSettings settings;
  final List<Member> members;
  final List<Payment> payments;
  final List<Cycle> cycles;

  /// Tontine clôturée : consultable mais plus modifiable.
  bool closed;

  /// Pénalités annulées par l'administrateur, clé "memberId|période".
  final Set<String> waivedPenalties;

  Tontine({
    String? id,
    required this.settings,
    List<Member>? members,
    List<Payment>? payments,
    List<Cycle>? cycles,
    this.closed = false,
    Set<String>? waivedPenalties,
  })  : id = id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        members = members ?? [],
        payments = payments ?? [],
        cycles = cycles ?? [],
        waivedPenalties = waivedPenalties ?? {};

  // ---------- JSON ----------

  Map<String, dynamic> toJson() => {
        'id': id,
        'settings': settings.toJson(),
        'members': members.map((m) => m.toJson()).toList(),
        'payments': payments.map((p) => p.toJson()).toList(),
        'cycles': cycles.map((c) => c.toJson()).toList(),
        'closed': closed,
        'waivedPenalties': waivedPenalties.toList(),
      };

  factory Tontine.fromJson(Map<String, dynamic> j) {
    final t = Tontine(
      id: j['id'] as String?,
      settings: TontineSettings.fromJson(j['settings'] as Map<String, dynamic>),
      members: (j['members'] as List)
          .map((e) => Member.fromJson(e as Map<String, dynamic>))
          .toList(),
      payments: (j['payments'] as List)
          .map((e) => Payment.fromJson(e as Map<String, dynamic>))
          .toList(),
      cycles: ((j['cycles'] as List?) ?? [])
          .map((e) => Cycle.fromJson(e as Map<String, dynamic>))
          .toList(),
      closed: j['closed'] as bool? ?? false,
      waivedPenalties:
          ((j['waivedPenalties'] as List?) ?? []).cast<String>().toSet(),
    );
    // Ancienne version (mode épargne, sans cycle) : on crée le premier cycle.
    if (t.cycles.isEmpty) {
      var n = 0;
      t.cycles.add(t.newCycle(
        number: 1,
        startWeek: 0,
        idGen: () => 'migr${n++}',
      ));
    }
    return t;
  }

  // ---------- Calendrier ----------

  Frequency get frequency => settings.frequency;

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

  /// Date de collecte de la période [week].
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

  /// Date de remise de la cagnotte collectée à la période [week].
  DateTime payoutDate(int week) {
    final d = dueDate(week);
    return DateTime(
        d.year, d.month, d.day + settings.payoutDelayDays, d.hour);
  }

  /// Après cette date, une cotisation non soldée entraîne une pénalité.
  DateTime deadline(int week) =>
      dueDate(week).add(Duration(hours: settings.penaltyDelayHours));

  /// Période en cours : celle dont la collecte est la prochaine.
  /// -1 si la tontine n'a pas encore commencé.
  int currentWeek(DateTime now) {
    final s = settings.startDate;
    if (now.isBefore(DateTime(s.year, s.month, s.day))) return -1;
    final f = firstDue;
    if (!now.isAfter(f)) return 0;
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

  // ---------- Membres ----------

  Member? memberById(String id) {
    for (final m in members) {
      if (m.id == id) return m;
    }
    return null;
  }

  String memberName(String id) => memberById(id)?.name ?? '?';

  List<Member> get activeMembers => members.where((m) => m.active).toList();

  // ---------- Cycles et ordre de passage ----------

  Cycle get cycle => cycles.last;

  Cycle? cycleOf(int week) {
    for (final c in cycles) {
      if (c.containsWeek(week)) return c;
    }
    return null;
  }

  Cycle? cycleOfSlot(String slotId) {
    for (final c in cycles) {
      if (c.slots.any((s) => s.id == slotId)) return c;
    }
    return null;
  }

  int weekOfSlot(Cycle c, Slot s) => c.startWeek + c.slots.indexOf(s);

  Slot? slotOfWeek(int week) {
    final c = cycleOf(week);
    return c?.slots[week - c.startWeek];
  }

  /// « Tour 3 » (numéro dans son cycle).
  String periodName(int week) {
    final c = cycleOf(week);
    if (c == null) return '${frequency.unit} ${week + 1}';
    return 'Tour ${week - c.startWeek + 1}';
  }

  String slotLabel(Slot s) => s.shares
      .map((sh) => sh.fraction < 1
          ? '${memberName(sh.memberId)} (½)'
          : memberName(sh.memberId))
      .join(' + ');

  /// Ordre par défaut, dans l'ordre d'inscription :
  /// 1er passage de chacun (main entière ou demi-main), puis, une fois tous
  /// les premiers passages faits, les 2es mains et les demi-mains restantes.
  /// Les demi-mains sont associées deux par deux dans cet ordre.
  static List<Slot> defaultSlots(
    List<Member> ordered,
    Map<String, double> parts,
    String Function() idGen,
  ) {
    final round1 = <SlotShare>[];
    final round2 = <SlotShare>[];
    for (final m in ordered) {
      final p = parts[m.id] ?? 0;
      if (p <= 0) continue;
      if (p >= 1) {
        round1.add(SlotShare(m.id, 1));
        final rest = p - 1;
        if (rest >= 1) {
          round2.add(SlotShare(m.id, 1));
        } else if (rest > 0) {
          round2.add(SlotShare(m.id, 0.5));
        }
      } else {
        round1.add(SlotShare(m.id, 0.5));
      }
    }
    final slots = <Slot>[];
    Slot? openHalf;
    for (final u in [...round1, ...round2]) {
      if (u.fraction >= 1) {
        slots.add(Slot(id: idGen(), shares: [u]));
      } else if (openHalf != null) {
        openHalf.shares.add(u);
        openHalf = null;
      } else {
        openHalf = Slot(id: idGen(), shares: [u]);
        slots.add(openHalf);
      }
    }
    return slots;
  }

  /// Nouveau cycle avec les membres actifs, dans l'ordre d'inscription.
  Cycle newCycle({
    required int number,
    required int startWeek,
    required String Function() idGen,
  }) {
    final active = activeMembers;
    final parts = {for (final m in active) m.id: m.parts};
    return Cycle(
      number: number,
      startWeek: startWeek,
      parts: parts,
      baseAmount: settings.amount,
      penaltyAmount: settings.penaltyAmount,
      slots: defaultSlots(active, parts, idGen),
    );
  }

  /// Le cycle a commencé dès qu'une cotisation ou une remise y est
  /// enregistrée : mains, montants et membres sont alors figés.
  bool isCycleStarted(Cycle c) => payments.any((p) =>
      (p.kind == PaymentKind.cotisation &&
          p.week != null &&
          c.containsWeek(p.week!)) ||
      (p.kind == PaymentKind.remise &&
          c.slots.any((s) => s.id == p.slotId)));

  /// Nombre de demi-mains sans associé (doit être 0).
  int unpairedHalves(Cycle c) =>
      c.slots.where((s) => s.shares.length == 1 && s.isHalf).length;

  // ---------- Cotisations ----------

  double partsOf(Member m, int week) => cycleOf(week)?.parts[m.id] ?? 0;

  bool owes(Member m, int week) => partsOf(m, week) > 0;

  List<Member> membersOwing(int week) {
    final c = cycleOf(week);
    if (c == null) return [];
    return members.where((m) => (c.parts[m.id] ?? 0) > 0).toList();
  }

  /// Montant que le membre doit verser pour la période (base × mains).
  int dueFor(Member m, int week) {
    final c = cycleOf(week);
    if (c == null) return 0;
    return (c.baseAmount * (c.parts[m.id] ?? 0)).round();
  }

  int penaltyAmount(int week) => cycleOf(week)?.penaltyAmount ?? 0;

  /// Cagnotte d'un tour = base × total des mains du cycle.
  int pot(Cycle c) => (c.baseAmount * c.totalParts).round();

  // Index des cotisations par « membre|période ».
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
    final r = dueFor(m, week) - paidFor(m, week);
    return r > 0 ? r : 0;
  }

  DateTime? completedAt(Member m, int week) {
    final due = dueFor(m, week);
    if (due <= 0) return null;
    var sum = 0;
    for (final p in cotisationsFor(m, week)) {
      sum += p.amount;
      if (sum >= due) return p.date;
    }
    return null;
  }

  int collectedFor(int week) =>
      membersOwing(week).fold(0, (s, m) => s + paidFor(m, week));

  int expectedFor(int week) =>
      membersOwing(week).fold(0, (s, m) => s + dueFor(m, week));

  /// Toutes les cotisations de la période sont réunies.
  bool isCollectionComplete(int week) {
    final owing = membersOwing(week);
    return owing.isNotEmpty && owing.every((m) => remainingFor(m, week) == 0);
  }

  static String penaltyKey(String memberId, int week) => '$memberId|$week';

  bool isWaived(Member m, int week) =>
      waivedPenalties.contains(penaltyKey(m.id, week));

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
      return c.isAfter(deadline(week))
          ? WeekStatus.payeEnRetard
          : WeekStatus.paye;
    }
    if (now.isAfter(deadline(week))) return WeekStatus.enRetard;
    if (paidFor(m, week) > 0) return WeekStatus.partiel;
    return WeekStatus.aPayer;
  }

  // ---------- Remises ----------

  List<Payment> remisesOf(Slot s) => payments
      .where((p) => p.kind == PaymentKind.remise && p.slotId == s.id)
      .toList();

  int shareAmount(Cycle c, SlotShare sh) => (pot(c) * sh.fraction).round();

  Payment? remiseOf(Slot s, SlotShare sh) {
    for (final p in remisesOf(s)) {
      if (p.memberId == sh.memberId) return p;
    }
    return null;
  }

  /// Tour verrouillé (grisé) : une remise y a été faite.
  bool isSlotLocked(Slot s) => remisesOf(s).isNotEmpty;

  bool isSlotDone(Slot s) => s.shares.every((sh) => remiseOf(s, sh) != null);

  bool isCycleComplete(Cycle c) =>
      c.slots.isNotEmpty && c.slots.every(isSlotDone);

  /// Le membre a-t-il déjà ramassé (au moins une fois) dans ce cycle ?
  bool hasTaken(Member m, Cycle c) => c.slots.any((s) =>
      s.shares.any((sh) => sh.memberId == m.id && remiseOf(s, sh) != null));

  /// Tours à venir du membre dans le cycle (non encore remis).
  List<int> upcomingWeeksOf(Member m, Cycle c) => [
        for (var i = 0; i < c.slots.length; i++)
          if (c.slots[i].shares.any((sh) =>
              sh.memberId == m.id && remiseOf(c.slots[i], sh) == null))
            c.startWeek + i,
      ];

  // ---------- Soldes ----------

  MemberSummary summary(Member m, DateTime now) {
    int sumKind(PaymentKind k) => payments
        .where((p) => p.memberId == m.id && p.kind == k)
        .fold(0, (s, p) => s + p.amount);

    final adhesionPaid = sumKind(PaymentKind.adhesion);
    final cw = currentWeek(now);
    var cotisationDue = 0;
    var incurred = 0;
    var late = 0;
    for (final c in cycles) {
      if ((c.parts[m.id] ?? 0) <= 0) continue;
      final last = c.endWeek - 1 < cw ? c.endWeek - 1 : cw;
      for (var w = c.startWeek; w <= last; w++) {
        cotisationDue += remainingFor(m, w);
        if (isLate(m, w, now)) late++;
        if (penaltyApplies(m, w, now)) incurred += c.penaltyAmount;
      }
    }
    return MemberSummary(
      cotisationsPaid: sumKind(PaymentKind.cotisation),
      received: sumKind(PaymentKind.remise),
      adhesionPaid: adhesionPaid,
      adhesionDue:
          m.membershipFee > adhesionPaid ? m.membershipFee - adhesionPaid : 0,
      cotisationDue: cotisationDue,
      penaltiesIncurred: incurred,
      penaltiesPaid: sumKind(PaymentKind.penalite),
      lateWeeks: late,
    );
  }

  // ---------- Rapport d'activités ----------

  Report report(DateTime from, DateTime to, DateTime now) {
    final start = DateTime(from.year, from.month, from.day);
    final end = DateTime(to.year, to.month, to.day + 1); // exclusif
    bool inPeriod(DateTime d) => !d.isBefore(start) && d.isBefore(end);
    final at = end.isAfter(now) ? now : end;

    final cw = currentWeek(at);
    final weeks = <int>[
      for (final c in cycles)
        for (var w = c.startWeek; w < c.endWeek && w <= cw; w++)
          if (inPeriod(dueDate(w))) w,
    ];

    int sumKind(PaymentKind k, [String? memberId]) => payments
        .where((p) =>
            p.kind == k &&
            inPeriod(p.date) &&
            (memberId == null || p.memberId == memberId))
        .fold(0, (s, p) => s + p.amount);

    int totalUntil(PaymentKind k) => payments
        .where((p) => p.kind == k && p.date.isBefore(end))
        .fold(0, (s, p) => s + p.amount);

    var expected = 0;
    var lateCount = 0;
    for (final w in weeks) {
      expected += expectedFor(w);
      for (final m in membersOwing(w)) {
        if (isLate(m, w, at)) lateCount++;
      }
    }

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
      rows.add(MemberReportRow(
        member: m,
        parts: cycle.parts[m.id] ?? m.parts,
        cotisations: sumKind(PaymentKind.cotisation, m.id),
        received: sumKind(PaymentKind.remise, m.id),
        penaltiesIncurred: incurred,
        lateWeeks: late,
        hasTaken: hasTaken(m, cycle),
        resteDu: summary(m, now).totalDue,
      ));
    }
    rows.sort((a, b) =>
        a.member.name.toLowerCase().compareTo(b.member.name.toLowerCase()));

    return Report(
      from: start,
      to: DateTime(to.year, to.month, to.day),
      weeks: weeks,
      adhesions: sumKind(PaymentKind.adhesion),
      cotisations: sumKind(PaymentKind.cotisation),
      penalites: sumKind(PaymentKind.penalite),
      remises: sumKind(PaymentKind.remise),
      expectedCotisations: expected,
      lateCount: lateCount,
      caisseAdmin:
          totalUntil(PaymentKind.adhesion) + totalUntil(PaymentKind.penalite),
      cagnotteEnAttente:
          totalUntil(PaymentKind.cotisation) - totalUntil(PaymentKind.remise),
      rows: rows,
    );
  }
}
