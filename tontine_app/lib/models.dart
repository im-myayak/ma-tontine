// Modèle de données de la tontine (stocké en JSON sur le téléphone).

enum PaymentKind { adhesion, cotisation, penalite, retrait }

extension PaymentKindLabel on PaymentKind {
  String get label => switch (this) {
        PaymentKind.adhesion => 'Adhésion',
        PaymentKind.cotisation => 'Cotisation',
        PaymentKind.penalite => 'Pénalité',
        PaymentKind.retrait => "Retrait d'épargne",
      };
}

const paymentMethods = ['Orange Money', 'Espèces'];

/// Rythme des cotisations, choisi par l'administrateur de chaque tontine.
enum Frequency { journalier, hebdomadaire, mensuel, trimestriel }

extension FrequencyLabel on Frequency {
  /// « Hebdomadaire »
  String get label => switch (this) {
        Frequency.journalier => 'Journalière',
        Frequency.hebdomadaire => 'Hebdomadaire',
        Frequency.mensuel => 'Mensuelle',
        Frequency.trimestriel => 'Trimestrielle',
      };

  /// « Semaine » (nom d'une période)
  String get unit => switch (this) {
        Frequency.journalier => 'Jour',
        Frequency.hebdomadaire => 'Semaine',
        Frequency.mensuel => 'Mois',
        Frequency.trimestriel => 'Trimestre',
      };

  /// « par semaine »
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

/// Montants applicables à partir d'une semaine donnée.
/// Quand l'administrateur change un montant, une nouvelle règle est ajoutée
/// pour la semaine suivante : l'historique garde les anciens montants.
class AmountRule {
  final int fromWeek;
  final int weeklyAmount;
  final int penaltyAmount;

  const AmountRule({
    required this.fromWeek,
    required this.weeklyAmount,
    required this.penaltyAmount,
  });

  Map<String, dynamic> toJson() => {
        'fromWeek': fromWeek,
        'weeklyAmount': weeklyAmount,
        'penaltyAmount': penaltyAmount,
      };

  factory AmountRule.fromJson(Map<String, dynamic> j) => AmountRule(
        fromWeek: j['fromWeek'] as int,
        weeklyAmount: j['weeklyAmount'] as int,
        penaltyAmount: j['penaltyAmount'] as int,
      );
}

class TontineSettings {
  String name;

  /// Code court et unique qui identifie la tontine (ex. « TN-7K3Q »).
  String code;
  Frequency frequency;
  int maxMembers;
  int membershipFee;
  int penaltyDelayHours;

  /// Jour de l'échéance pour une tontine hebdomadaire : 1 = lundi ... 7 = dimanche
  int dueWeekday;

  /// Jour du mois de l'échéance pour une tontine mensuelle ou trimestrielle (1 à 28)
  int dueDayOfMonth;
  int dueHour;
  DateTime startDate;
  String currency;

  /// Triées par fromWeek croissant ; la première a toujours fromWeek = 0.
  List<AmountRule> amountRules;

  TontineSettings({
    required this.name,
    this.code = '',
    this.frequency = Frequency.hebdomadaire,
    required this.maxMembers,
    required this.membershipFee,
    required this.penaltyDelayHours,
    required this.dueWeekday,
    this.dueDayOfMonth = 1,
    required this.dueHour,
    required this.startDate,
    required this.currency,
    required this.amountRules,
  });

  factory TontineSettings.defaults() => TontineSettings(
        name: 'Ma Tontine',
        maxMembers: 20,
        membershipFee: 20000,
        penaltyDelayHours: 48,
        dueWeekday: DateTime.monday,
        dueDayOfMonth: 5,
        dueHour: 18,
        startDate: DateTime.now(),
        currency: 'GNF',
        amountRules: const [
          AmountRule(fromWeek: 0, weeklyAmount: 50000, penaltyAmount: 10000),
        ],
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'code': code,
        'frequency': frequency.name,
        'maxMembers': maxMembers,
        'membershipFee': membershipFee,
        'penaltyDelayHours': penaltyDelayHours,
        'dueWeekday': dueWeekday,
        'dueDayOfMonth': dueDayOfMonth,
        'dueHour': dueHour,
        'startDate': startDate.toIso8601String(),
        'currency': currency,
        'amountRules': amountRules.map((r) => r.toJson()).toList(),
      };

  factory TontineSettings.fromJson(Map<String, dynamic> j) => TontineSettings(
        name: j['name'] as String,
        code: j['code'] as String? ?? '',
        frequency: Frequency.values.asNameMap()[j['frequency']] ??
            Frequency.hebdomadaire,
        maxMembers: j['maxMembers'] as int,
        membershipFee: j['membershipFee'] as int,
        penaltyDelayHours: j['penaltyDelayHours'] as int,
        dueWeekday: j['dueWeekday'] as int,
        dueDayOfMonth: j['dueDayOfMonth'] as int? ?? 1,
        dueHour: j['dueHour'] as int,
        startDate: DateTime.parse(j['startDate'] as String),
        currency: j['currency'] as String,
        amountRules: (j['amountRules'] as List)
            .map((e) => AmountRule.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class Member {
  final String id;
  String name;
  String phone;
  String note;

  /// Première semaine (index à partir de 0) où le membre doit cotiser.
  int joinWeek;

  /// Semaine à partir de laquelle il ne cotise plus (null = actif).
  int? leftWeek;

  /// Frais d'adhésion en vigueur à son inscription.
  int membershipFee;

  Member({
    required this.id,
    required this.name,
    required this.phone,
    this.note = '',
    required this.joinWeek,
    this.leftWeek,
    required this.membershipFee,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'note': note,
        'joinWeek': joinWeek,
        'leftWeek': leftWeek,
        'membershipFee': membershipFee,
      };

  factory Member.fromJson(Map<String, dynamic> j) => Member(
        id: j['id'] as String,
        name: j['name'] as String,
        phone: j['phone'] as String? ?? '',
        note: j['note'] as String? ?? '',
        joinWeek: j['joinWeek'] as int,
        leftWeek: j['leftWeek'] as int?,
        membershipFee: j['membershipFee'] as int,
      );
}

class Payment {
  final String id;
  final String memberId;
  final PaymentKind kind;

  /// Semaine concernée (cotisations uniquement).
  final int? week;
  final int amount;
  final String method;
  final String reference;
  final DateTime date;

  const Payment({
    required this.id,
    required this.memberId,
    required this.kind,
    this.week,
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
        amount: j['amount'] as int,
        method: j['method'] as String,
        reference: j['reference'] as String? ?? '',
        date: DateTime.parse(j['date'] as String),
      );
}
