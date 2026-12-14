// Enregistrement des données sur l'appareil et actions de l'administrateur.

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
    for (final x in tontines) {
      _refreshStart(x);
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
        'version': 3,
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

  bool isCodeAvailable(String code, {String? exceptId}) => !tontines.any(
      (x) => x.id != exceptId && x.settings.code == normalizeCode(code));

  Future<void> create(TontineSettings settings) async {
    settings.code = normalizeCode(settings.code);
    final t = Tontine(id: _newId(), settings: settings);
    final cw = t.currentWeek(now());
    t.cycles.add(t.newCycle(
        number: 1, startWeek: cw < 0 ? 0 : cw, idGen: _newId));
    tontines.add(t);
    _currentId = t.id;
    await _save();
  }

  Future<void> open(Tontine t) async {
    _currentId = t.id;
    _refreshStart(t);
    await _save();
  }

  Future<void> deleteTontine(Tontine t) async {
    tontines.removeWhere((x) => x.id == t.id);
    if (_currentId == t.id) _currentId = null;
    await _save();
  }

  /// Tant que le cycle n'a pas commencé, sa première collecte suit la date
  /// du jour (pas de retard compté pour des périodes passées sans activité).
  void _refreshStart(Tontine t) {
    final c = t.cycle;
    if (t.isCycleStarted(c)) return;
    final cw = t.currentWeek(now());
    final prevEnd = t.cycles.length > 1 ? t.cycles[t.cycles.length - 2].endWeek : 0;
    final start = max(prevEnd, cw < 0 ? 0 : cw);
    if (c.startWeek < start) c.startWeek = start;
  }

  /// Reconstruit l'ordre du cycle en cours, s'il n'a pas commencé, à partir
  /// des membres actifs (ordre d'inscription).
  void _rebuildIfNotStarted() {
    final c = t.cycle;
    if (t.isCycleStarted(c)) return;
    final fresh = t.newCycle(
        number: c.number, startWeek: c.startWeek, idGen: _newId);
    c
      ..parts = fresh.parts
      ..baseAmount = fresh.baseAmount
      ..penaltyAmount = fresh.penaltyAmount
      ..slots = fresh.slots;
    _refreshStart(t);
  }

  bool get cycleStarted => t.isCycleStarted(t.cycle);

  /// Le calendrier (fréquence, date de début, jour, heure) n'est modifiable
  /// qu'avant la toute première cotisation.
  bool get canChangeCalendar =>
      !t.payments.any((p) => p.kind == PaymentKind.cotisation);

  /// Enregistre les paramètres. Montants : appliqués au cycle en cours s'il
  /// n'a pas commencé, sinon au prochain cycle.
  Future<void> updateSettings(TontineSettings draft) async {
    final s = t.settings;
    s
      ..name = draft.name
      ..code = normalizeCode(draft.code)
      ..maxMembers = draft.maxMembers
      ..amount = draft.amount
      ..membershipFee = draft.membershipFee
      ..penaltyAmount = draft.penaltyAmount
      ..penaltyDelayHours = draft.penaltyDelayHours
      ..payoutDelayDays = draft.payoutDelayDays
      ..currency = draft.currency;
    if (canChangeCalendar) {
      s
        ..frequency = draft.frequency
        ..dueWeekday = draft.dueWeekday
        ..dueDayOfMonth = draft.dueDayOfMonth
        ..dueHour = draft.dueHour
        ..startDate = draft.startDate;
    }
    final c = t.cycle;
    if (!t.isCycleStarted(c)) {
      c
        ..baseAmount = s.amount
        ..penaltyAmount = s.penaltyAmount;
      _refreshStart(t);
    }
    await _save();
  }

  // ---------- Membres ----------

  bool get canAddMember => t.activeMembers.length < t.settings.maxMembers;

  /// Ajoute un membre. Si le cycle a commencé, il est mis en attente et
  /// participera au prochain cycle. Renvoie true s'il est en attente.
  Future<bool> addMember({
    required String name,
    required String phone,
    required double parts,
    String note = '',
  }) async {
    t.members.add(Member(
      id: _newId(),
      name: name,
      phone: phone,
      note: note,
      parts: parts,
      membershipFee: t.settings.membershipFee,
    ));
    final waiting = cycleStarted;
    _rebuildIfNotStarted();
    await _save();
    return waiting;
  }

  /// Modifie un membre. Un changement de mains pendant un cycle commencé
  /// s'applique au prochain cycle.
  Future<void> updateMember(
    Member m, {
    required String name,
    required String phone,
    required String note,
    required double parts,
  }) async {
    final partsChanged = m.parts != parts;
    m
      ..name = name
      ..phone = phone
      ..note = note
      ..parts = parts;
    if (partsChanged) _rebuildIfNotStarted();
    await _save();
  }

  bool isInCurrentCycle(Member m) => (t.cycle.parts[m.id] ?? 0) > 0;

  /// En attente : inscrit pendant un cycle commencé, participera au suivant.
  bool isWaiting(Member m) => m.active && !isInCurrentCycle(m);

  /// Retire un membre. S'il participe à un cycle commencé, il termine ce
  /// cycle (cotisations et tours) et ne participera pas au suivant.
  /// Supprimé complètement s'il n'a aucun paiement.
  Future<void> removeMember(Member m) async {
    m.active = false;
    final locked = cycleStarted && isInCurrentCycle(m);
    if (!locked && !t.payments.any((p) => p.memberId == m.id)) {
      t.members.remove(m);
    }
    _rebuildIfNotStarted();
    await _save();
  }

  Future<void> reactivateMember(Member m) async {
    m.active = true;
    _rebuildIfNotStarted();
    await _save();
  }

  // ---------- Ordre de passage ----------

  /// Réordonne les tours non verrouillés du cycle en cours. [unlockedIds]
  /// donne le nouvel ordre des tours non verrouillés ; les tours verrouillés
  /// gardent leur place.
  Future<void> reorderUnlocked(List<String> unlockedIds) async {
    final c = t.cycle;
    final byId = {for (final s in c.slots) s.id: s};
    final queue = unlockedIds.map((id) => byId[id]!).toList();
    c.slots = [
      for (final s in c.slots) t.isSlotLocked(s) ? s : queue.removeAt(0),
    ];
    await _save();
  }

  /// Place ce tour comme le prochain à ramasser (premier tour non verrouillé).
  Future<void> moveToNext(Slot slot) async {
    final c = t.cycle;
    final unlocked = c.slots.where((s) => !t.isSlotLocked(s)).toList()
      ..remove(slot)
      ..insert(0, slot);
    await reorderUnlocked(unlocked.map((s) => s.id).toList());
  }

  /// Échange l'associé : la demi-main [keep] du tour [a] est désormais
  /// associée à la demi-main [partner] du tour [b] (les deux autres
  /// demi-mains sont associées ensemble).
  Future<void> changePartner(
      Slot a, SlotShare keep, Slot b, SlotShare partner) async {
    final aOther = a.shares.where((s) => s != keep).toList();
    final bOther = b.shares.where((s) => s != partner).toList();
    a.shares = [keep, partner];
    b.shares = [...aOther, ...bOther];
    final c = t.cycle;
    if (b.shares.isEmpty) c.slots.remove(b);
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
    if (kind == PaymentKind.cotisation) _refreshStart(t);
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

  /// Enregistre la remise de la cagnotte à un bénéficiaire du tour.
  Future<void> addRemise({
    required Slot slot,
    required SlotShare share,
    required String method,
    required String reference,
    required DateTime date,
  }) async {
    final c = t.cycleOfSlot(slot.id)!;
    t.payments.add(Payment(
      id: _newId(),
      memberId: share.memberId,
      kind: PaymentKind.remise,
      slotId: slot.id,
      amount: t.shareAmount(c, share),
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

  // ---------- Fin de cycle ----------

  /// Relance un nouveau cycle avec les membres actifs (ordre d'inscription).
  Future<void> relaunch() async {
    final prev = t.cycle;
    final cw = t.currentWeek(now());
    t.cycles.add(t.newCycle(
      number: prev.number + 1,
      startWeek: max(prev.endWeek, cw),
      idGen: _newId,
    ));
    await _save();
  }

  /// Clôture la tontine : elle reste consultable mais n'est plus modifiable.
  Future<void> closeTontine() async {
    t.closed = true;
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
