// Enregistrement des données sur le téléphone et actions de l'administrateur.

import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'tontine.dart';

/// Les données sont stockées sur l'appareil : préférences Android sur le
/// téléphone, stockage local (localStorage) dans le navigateur.
/// L'appareil peut gérer plusieurs tontines ; une seule est « ouverte ».
class TontineStore extends ChangeNotifier {
  static const _key = 'tontines';
  static const _legacyKey = 'tontine_data'; // version à une seule tontine

  final List<Tontine> tontines = [];
  String? _currentId;
  SharedPreferences? _prefs;

  Tontine? get current {
    for (final x in tontines) {
      if (x.id == _currentId) return x;
    }
    return null;
  }

  /// La tontine ouverte (à utiliser seulement si [hasCurrent]).
  Tontine get t => current!;
  bool get hasCurrent => current != null;

  DateTime now() => DateTime.now();

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final text = _prefs!.getString(_key);
    if (text != null) {
      _readAll(jsonDecode(text) as Map<String, dynamic>);
    } else {
      final legacy = _prefs!.getString(_legacyKey);
      if (legacy != null) {
        final t = Tontine.fromJson(jsonDecode(legacy) as Map<String, dynamic>);
        if (t.settings.code.isEmpty) t.settings.code = generateCode();
        tontines.add(t);
        _currentId = t.id;
        await _save();
        await _prefs!.remove(_legacyKey);
      }
    }
    notifyListeners();
  }

  void _readAll(Map<String, dynamic> j) {
    tontines
      ..clear()
      ..addAll((j['tontines'] as List)
          .map((e) => Tontine.fromJson(e as Map<String, dynamic>)));
    _currentId = j['current'] as String?;
  }

  Map<String, dynamic> _allJson() => {
        'version': 2,
        'current': _currentId,
        'tontines': tontines.map((x) => x.toJson()).toList(),
      };

  Future<void> _save() async {
    await _prefs!.setString(_key, jsonEncode(_allJson()));
    notifyListeners();
  }

  static final _rand = Random();
  String _newId() =>
      '${DateTime.now().microsecondsSinceEpoch}${_rand.nextInt(1 << 20)}';

  // ---------- Tontines ----------

  /// Code proposé automatiquement : « TN- » + 4 caractères faciles à lire.
  String generateCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    while (true) {
      final code =
          'TN-${List.generate(4, (_) => chars[_rand.nextInt(chars.length)]).join()}';
      if (isCodeAvailable(code)) return code;
    }
  }

  static String normalizeCode(String code) => code.trim().toUpperCase();

  bool isCodeAvailable(String code, {String? exceptId}) => !tontines.any((x) =>
      x.id != exceptId && x.settings.code == normalizeCode(code));

  Future<void> create(TontineSettings settings) async {
    settings.code = normalizeCode(settings.code);
    final t = Tontine(id: _newId(), settings: settings);
    tontines.add(t);
    _currentId = t.id;
    await _save();
  }

  Future<void> open(Tontine t) async {
    _currentId = t.id;
    await _save();
  }

  /// Ferme la tontine ouverte (retour à la liste « Mes tontines »).
  Future<void> close() async {
    _currentId = null;
    await _save();
  }

  Future<void> deleteTontine(Tontine t) async {
    tontines.removeWhere((x) => x.id == t.id);
    if (_currentId == t.id) _currentId = null;
    await _save();
  }

  /// Enregistre les paramètres de la tontine ouverte. Les montants modifiés
  /// s'appliquent à partir de la période suivante (ou dès le début si aucune
  /// cotisation n'a encore été enregistrée). Le calendrier (fréquence, date
  /// de début, jour, heure) n'est modifiable qu'avant la première cotisation.
  Future<void> updateSettings(
    TontineSettings draft, {
    required int amount,
    required int penaltyAmount,
  }) async {
    final s = t.settings;
    final effective = amountsEffectiveWeek;
    s
      ..name = draft.name
      ..code = normalizeCode(draft.code)
      ..maxMembers = draft.maxMembers
      ..membershipFee = draft.membershipFee
      ..penaltyDelayHours = draft.penaltyDelayHours
      ..currency = draft.currency;
    if (canChangeCalendar) {
      s
        ..frequency = draft.frequency
        ..dueWeekday = draft.dueWeekday
        ..dueDayOfMonth = draft.dueDayOfMonth
        ..dueHour = draft.dueHour
        ..startDate = draft.startDate;
    }
    t.setAmounts(
      fromWeek: effective,
      weeklyAmount: amount,
      penaltyAmount: penaltyAmount,
    );
    await _save();
  }

  /// Le calendrier (date de début, jour, heure) ne peut plus changer une fois
  /// qu'une cotisation a été enregistrée, pour ne pas fausser l'historique.
  bool get canChangeCalendar =>
      !t.payments.any((p) => p.kind == PaymentKind.cotisation);

  /// Semaine à partir de laquelle un changement de montant s'applique.
  int get amountsEffectiveWeek {
    if (canChangeCalendar) return 0;
    return t.currentWeek(now()) + 1;
  }

  // ---------- Membres ----------

  bool get canAddMember => t.activeMembers(now()).length < t.settings.maxMembers;

  Future<Member> addMember({
    required String name,
    required String phone,
    String note = '',
    int? joinWeek,
  }) async {
    final cw = t.currentWeek(now());
    final m = Member(
      id: _newId(),
      name: name,
      phone: phone,
      note: note,
      joinWeek: joinWeek ?? (cw < 0 ? 0 : cw),
      membershipFee: t.settings.membershipFee,
    );
    t.members.add(m);
    await _save();
    return m;
  }

  Future<void> updateMember(
    Member m, {
    required String name,
    required String phone,
    required String note,
    required int joinWeek,
  }) async {
    m
      ..name = name
      ..phone = phone
      ..note = note
      ..joinWeek = joinWeek;
    await _save();
  }

  /// Retire un membre : supprimé s'il n'a aucun paiement, sinon il arrête de
  /// cotiser à partir de la semaine en cours et son historique est conservé.
  Future<void> removeMember(Member m) async {
    if (!t.payments.any((p) => p.memberId == m.id)) {
      t.members.remove(m);
    } else {
      final cw = t.currentWeek(now());
      m.leftWeek = cw < m.joinWeek ? m.joinWeek : cw;
    }
    await _save();
  }

  Future<void> reactivateMember(Member m) async {
    final cw = t.currentWeek(now());
    if (m.leftWeek != null && cw > m.leftWeek!) {
      // Les semaines d'absence ne sont pas dues : il reprend maintenant.
      m.joinWeek = cw;
    }
    m.leftWeek = null;
    await _save();
  }

  // ---------- Paiements ----------

  Future<void> addPayment({
    required Member member,
    required PaymentKind kind,
    int? week,
    required int amount,
    required String method,
    required String reference,
    required DateTime date,
  }) async {
    t.payments.add(Payment(
      id: _newId(),
      memberId: member.id,
      kind: kind,
      week: kind == PaymentKind.cotisation ? week : null,
      amount: amount,
      method: method,
      reference: reference,
      date: date,
    ));
    t.invalidate();
    await _save();
  }

  Future<void> deletePayment(Payment p) async {
    t.payments.removeWhere((x) => x.id == p.id);
    t.invalidate();
    await _save();
  }

  Future<void> setPenaltyWaived(Member m, int week, bool waived) async {
    final key = Tontine.penaltyKey(m.id, week);
    if (waived) {
      t.waivedPenalties.add(key);
    } else {
      t.waivedPenalties.remove(key);
    }
    await _save();
  }

  // ---------- Sauvegarde ----------

  /// Sauvegarde de toutes les tontines de l'appareil.
  String exportJson() => const JsonEncoder.withIndent(' ').convert(_allJson());

  /// Restaure une sauvegarde. Une sauvegarde complète remplace toutes les
  /// tontines ; une ancienne sauvegarde (une seule tontine) est ajoutée.
  /// Lève une exception si le texte n'est pas une sauvegarde valide.
  Future<void> importJson(String text) async {
    final j = jsonDecode(text) as Map<String, dynamic>;
    if (j.containsKey('tontines')) {
      // Valider entièrement avant de remplacer quoi que ce soit.
      final parsed = (j['tontines'] as List)
          .map((e) => Tontine.fromJson(e as Map<String, dynamic>))
          .toList();
      tontines
        ..clear()
        ..addAll(parsed);
      _currentId = j['current'] as String?;
    } else {
      final one = Tontine.fromJson(j);
      tontines.removeWhere((x) => x.id == one.id);
      if (one.settings.code.isEmpty || !isCodeAvailable(one.settings.code)) {
        one.settings.code = generateCode();
      }
      tontines.add(one);
      _currentId = one.id;
    }
    await _save();
  }
}

/// Donne accès au magasin de données à tous les écrans.
class StoreScope extends InheritedNotifier<TontineStore> {
  const StoreScope({super.key, required super.notifier, required super.child});

  static TontineStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
