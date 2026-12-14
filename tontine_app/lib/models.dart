// Modèle de données (stocké en JSON sur l'appareil).
//
// Tontine rotative : à chaque échéance tout le monde cotise selon ses mains,
// et un « tour » (une main entière, ou deux demi-mains associées) ramasse la
// cagnotte. Un « cycle » est un tour complet de la liste.

enum PaymentKind { adhesion, cotisation, penalite, remise, retrait }

extension PaymentKindLabel on PaymentKind {
  String get label => switch (this) {
        PaymentKind.adhesion => 'Adhésion',
        PaymentKind.cotisation => 'Cotisation',
        PaymentKind.penalite => 'Pénalité',
        PaymentKind.remise => 'Remise de la cagnotte',
        PaymentKind.retrait => "Retrait d'épargne", // ancien mode épargne
      };
}

const paymentMethods = ['Orange Money', 'Espèces'];

/// Nombre de mains possibles pour un membre.
const allowedParts = [0.5, 1.0, 1.5, 2.0];

String partsLabel(double p) => switch (p) {
      0.5 => '½ main',
      1.0 => '1 main',
      1.5 => '1 main ½',
      2.0 => '2 mains',
      _ => '$p mains',
    };

/// Rythme des cotisations, choisi par l'administrateur de chaque tontine.
enum Frequency { journalier, hebdomadaire, mensuel, trimestriel }

extension FrequencyLabel on Frequency {
  String get label => switch (this) {
        Frequency.journalier => 'Journalière',
        Frequency.hebdomadaire => 'Hebdomadaire',
        Frequency.mensuel => 'Mensuelle',
        Frequency.trimestriel => 'Trimestrielle',
      };

  String get unit => switch (this) {
        Frequency.journalier => 'Jour',
        Frequency.hebdomadaire => 'Semaine',
        Frequency.mensuel => 'Mois',
        Frequency.trimestriel => 'Trimestre',
      };

  String get per => switch (this) {
        Frequency.journalier => 'par jour',
        Frequency.hebdomadaire => 'par semaine',
        Frequency.mensuel => 'par mois',
        Frequency.trimestriel => 'par trimestre',
      };

  /// Durée moyenne d'une période, en jours (pour les estimations).
  double get approxDays => switch (this) {
        Frequency.journalier => 1,
        Frequency.hebdomadaire => 7,
        Frequency.mensuel => 30.44,
        Frequency.trimestriel => 91.31,
      };
}

class TontineSettings {
  String name;

  /// Code court et unique qui identifie la tontine (ex. « TN-7K3Q »).
  String code;
  Frequency frequency;
  int maxMembers;

  /// Montant d'une main par échéance.
  int amount;
  int membershipFee;
  int penaltyAmount;
  int penaltyDelayHours;

  /// Nombre de jours entre la collecte et la remise de la cagnotte.
  int payoutDelayDays;

  /// Jour de l'échéance pour une tontine hebdomadaire : 1 = lundi ... 7 = dimanche
  int dueWeekday;

  /// Jour du mois de l'échéance pour une tontine mensuelle ou trimestrielle (1 à 28)
  int dueDayOfMonth;
  int dueHour;
  DateTime startDate;
  String currency;

  TontineSettings({
    required this.name,
    this.code = '',
    this.frequency = Frequency.hebdomadaire,
    required this.maxMembers,
    required this.amount,
    required this.membershipFee,
    required this.penaltyAmount,
    required this.penaltyDelayHours,
    this.payoutDelayDays = 2,
    required this.dueWeekday,
    this.dueDayOfMonth = 1,
    required this.dueHour,
    required this.startDate,
    required this.currency,
  });

  factory TontineSettings.defaults() => TontineSettings(
        name: 'Ma Tontine',
        maxMembers: 20,
        amount: 50000,
        membershipFee: 20000,
        penaltyAmount: 10000,
        penaltyDelayHours: 48,
        payoutDelayDays: 2,
        dueWeekday: DateTime.monday,
        dueDayOfMonth: 5,
        dueHour: 18,
        startDate: DateTime.now(),
        currency: 'GNF',
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'code': code,
        'frequency': frequency.name,
        'maxMembers': maxMembers,
        'amount': amount,
        'membershipFee': membershipFee,
        'penaltyAmount': penaltyAmount,
        'penaltyDelayHours': penaltyDelayHours,
        'payoutDelayDays': payoutDelayDays,
        'dueWeekday': dueWeekday,
        'dueDayOfMonth': dueDayOfMonth,
        'dueHour': dueHour,
        'startDate': startDate.toIso8601String(),
        'currency': currency,
      };

  factory TontineSettings.fromJson(Map<String, dynamic> j) {
    // Anciennes versions : montants dans une liste « amountRules ».
    final rules = j['amountRules'] as List?;
    final lastRule =
        rules == null || rules.isEmpty ? null : rules.last as Map<String, dynamic>;
    return TontineSettings(
      name: j['name'] as String,
      code: j['code'] as String? ?? '',
      frequency:
          Frequency.values.asNameMap()[j['frequency']] ?? Frequency.hebdomadaire,
      maxMembers: j['maxMembers'] as int,
      amount: j['amount'] as int? ?? lastRule?['weeklyAmount'] as int? ?? 50000,
      membershipFee: j['membershipFee'] as int,
      penaltyAmount:
          j['penaltyAmount'] as int? ?? lastRule?['penaltyAmount'] as int? ?? 0,
      penaltyDelayHours: j['penaltyDelayHours'] as int,
      payoutDelayDays: j['payoutDelayDays'] as int? ?? 2,
      dueWeekday: j['dueWeekday'] as int,
      dueDayOfMonth: j['dueDayOfMonth'] as int? ?? 1,
      dueHour: j['dueHour'] as int,
      startDate: DateTime.parse(j['startDate'] as String),
      currency: j['currency'] as String,
    );
  }
}

class Member {
  final String id;
  String name;
  String phone;
  String note;

  /// Nombre de mains (½, 1, 1½ ou 2) pour les prochains cycles.
  double parts;

  /// false = ne participera pas au prochain cycle (retiré).
  bool active;

  /// Frais d'adhésion en vigueur à son inscription.
  int membershipFee;

  Member({
    required this.id,
    required this.name,
    required this.phone,
    this.note = '',
    this.parts = 1,
    this.active = true,
    required this.membershipFee,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'note': note,
        'parts': parts,
        'active': active,
        'membershipFee': membershipFee,
      };

  factory Member.fromJson(Map<String, dynamic> j) => Member(
        id: j['id'] as String,
        name: j['name'] as String,
        phone: j['phone'] as String? ?? '',
        note: j['note'] as String? ?? '',
        parts: (j['parts'] as num?)?.toDouble() ?? 1,
        active: j['active'] as bool? ?? j['leftWeek'] == null,
        membershipFee: j['membershipFee'] as int,
      );
}

/// Part d'un bénéficiaire dans un tour : 1 (main entière) ou 0,5 (demi-main).
class SlotShare {
  final String memberId;
  final double fraction;

  const SlotShare(this.memberId, this.fraction);

  Map<String, dynamic> toJson() => {'memberId': memberId, 'fraction': fraction};

  factory SlotShare.fromJson(Map<String, dynamic> j) => SlotShare(
      j['memberId'] as String, (j['fraction'] as num).toDouble());
}

/// Un tour de l'ordre de passage : qui ramasse la cagnotte.
class Slot {
  final String id;
  List<SlotShare> shares;

  Slot({required this.id, required this.shares});

  bool get isHalf => shares.any((s) => s.fraction < 1);

  Map<String, dynamic> toJson() =>
      {'id': id, 'shares': shares.map((s) => s.toJson()).toList()};

  factory Slot.fromJson(Map<String, dynamic> j) => Slot(
        id: j['id'] as String,
        shares: (j['shares'] as List)
            .map((e) => SlotShare.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// Un cycle = un tour complet de la liste. Les mains et les montants sont
/// figés dès la première cotisation du cycle.
class Cycle {
  final int number;

  /// Période (index de calendrier) de la collecte du premier tour.
  int startWeek;

  /// Mains de chaque membre participant (memberId → mains).
  Map<String, double> parts;
  int baseAmount;
  int penaltyAmount;
  List<Slot> slots;

  Cycle({
    required this.number,
    required this.startWeek,
    required this.parts,
    required this.baseAmount,
    required this.penaltyAmount,
    required this.slots,
  });

  double get totalParts => parts.values.fold(0.0, (s, p) => s + p);
  int get endWeek => startWeek + slots.length; // exclusif
  bool containsWeek(int w) => w >= startWeek && w < endWeek;

  Map<String, dynamic> toJson() => {
        'number': number,
        'startWeek': startWeek,
        'parts': parts,
        'baseAmount': baseAmount,
        'penaltyAmount': penaltyAmount,
        'slots': slots.map((s) => s.toJson()).toList(),
      };

  factory Cycle.fromJson(Map<String, dynamic> j) => Cycle(
        number: j['number'] as int,
        startWeek: j['startWeek'] as int,
        parts: (j['parts'] as Map<String, dynamic>)
            .map((k, v) => MapEntry(k, (v as num).toDouble())),
        baseAmount: j['baseAmount'] as int,
        penaltyAmount: j['penaltyAmount'] as int,
        slots: (j['slots'] as List)
            .map((e) => Slot.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class Payment {
  final String id;
  final String memberId;
  final PaymentKind kind;

  /// Période concernée (cotisations).
  final int? week;

  /// Tour concerné (remises).
  final String? slotId;
  final int amount;
  final String method;
  final String reference;
  final DateTime date;

  const Payment({
    required this.id,
    required this.memberId,
    required this.kind,
    this.week,
    this.slotId,
    required this.amount,
    required this.method,
    this.reference = '',
    required this.date,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'memberId': memberId,
        'kind': kind.name,
        'week': week,
        'slotId': slotId,
        'amount': amount,
        'method': method,
        'reference': reference,
        'date': date.toIso8601String(),
      };

  factory Payment.fromJson(Map<String, dynamic> j) => Payment(
        id: j['id'] as String,
        memberId: j['memberId'] as String,
        kind: PaymentKind.values.byName(j['kind'] as String),
        week: j['week'] as int?,
        slotId: j['slotId'] as String?,
        amount: j['amount'] as int,
        method: j['method'] as String,
        reference: j['reference'] as String? ?? '',
        date: DateTime.parse(j['date'] as String),
      );
}
