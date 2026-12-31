/// The family book: what is in it, what it adds up to, and who may change what.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' hide Category;

import 'money.dart';
import 'records.dart';
import 'store.dart';

const _categories = {
  'groceries': 'Groceries', 'eating': 'Eating out', 'travel': 'Fuel and travel', //
  'school': 'School', 'health': 'Health', 'clothes': 'Clothes and gifts',
  'bills': 'Bills',
  'rent': 'Rent and loan interest',
  'home': 'Home and repairs',
  'fun': 'Fun and trips',
  'other': 'Something else',
};
const _incomes = {
  'salary': 'Salary',
  'pension': 'Pension',
  'bonus': 'Bonus',
  'interest': 'Interest',
  'rentin': 'Rent received',
  'otherin': 'Other income',
};

/// What the family used from one month's budget.
class MonthUse {
  MonthUse(this.month, this.budget);
  final String month;

  /// Null until someone sets a budget.
  final int? budget;
  int used = 0;
  final byPerson = <String, int>{};
  final byCategory = <String, int>{};
  int get left => (budget ?? 0) - used;
}

class Family extends ChangeNotifier {
  Family(this.store, {DateTime Function()? now}) : now = now ?? DateTime.now;

  final Store store;
  final DateTime Function() now;

  /// Called after something is typed on this phone, so it can be sent.
  void Function()? onTyped;

  final _all = <Tab, Map<String, Rec>>{for (final t in Tab.values) t: {}};
  Map<String, String> _settings = {};

  Future<void> load() async {
    for (final m in _all.values) {
      m.clear();
    }
    for (final r in await store.everything()) {
      _all[r.tab]![r.id] = r;
    }
    _settings = await store.allSettings();
    notifyListeners();
  }

  // ---- settings on this phone ----

  String setting(String key) => _settings[key] ?? '';
  Future<void> set(String key, String value) async {
    await store.set(key, value);
    _settings[key] = value;
    notifyListeners();
  }

  bool get started => me != null;
  bool get connected => setting('budgetSheet').isNotEmpty && setting('keptSheet').isNotEmpty;

  // ---- reading ----

  Iterable<Rec> _live(Tab t) => _all[t]!.values.where((r) => !r.removed);
  Rec? find(Tab t, String id) => _all[t]![id];
  Iterable<Rec> all(Tab t) => _all[t]!.values;
  int get unsent => _all.values.expand((m) => m.values).where((r) => !r.sent).length;

  Member? get me {
    final r = find(Tab.lists, setting('me'));
    return r == null || r.removed ? null : Member(r);
  }

  List<Member> get members => [
    for (final r in _live(Tab.lists))
      if (r.text('type') == 'Member') Member(r),
  ]..sort((a, b) => a.r.number('order').compareTo(b.r.number('order')));

  List<Category> categories({required bool income}) => [
    for (final r in _live(Tab.lists))
      if (r.text('type') == 'Category' && Category(r).isIncome == income) Category(r),
  ]..sort((a, b) => a.r.number('order').compareTo(b.r.number('order')));

  List<Account> get accounts =>
      [for (final r in _live(Tab.accounts)) Account(r)]
        ..sort((a, b) => a.r.number('order').compareTo(b.r.number('order')));

  /// Newest day first. On the same day, the last typed comes first.
  List<Entry> get entries =>
      [for (final r in _live(Tab.spending)) Entry(r), for (final r in _live(Tab.moves)) Entry(r)]
        ..sort((a, b) {
          final d = b.r.text('date').compareTo(a.r.text('date'));
          return d != 0 ? d : b.r.at.compareTo(a.r.at);
        });

  /// A name also for people, accounts and categories that were removed.
  String nameOf(Tab t, String id) => find(t, id)?.text('name') ?? '';
  String person(String id) => id == everyone ? 'Everyone' : nameOf(Tab.lists, id);
  String category(String id) => nameOf(Tab.lists, id);
  String account(String id) => nameOf(Tab.accounts, id);

  String titleOf(Entry e) {
    if (e.what.isNotEmpty) return e.what;
    if (e.isTransfer) return 'Transfer';
    return e.parts.map((p) => category(p.category)).join(' and ');
  }

  String countsIn(String month) =>
      month == outsideBudget ? 'Not in the budget' : '${monthName(month, now())} budget';

  // ---- adding up ----

  /// The budget set for [month], or the last one before it: a budget stays
  /// until someone changes it.
  int? budgetFor(String month) {
    Rec? best;
    for (final r in _live(Tab.budgets)) {
      final m = r.text('month');
      if (m.compareTo(month) <= 0 && (best == null || m.compareTo(best.text('month')) > 0)) {
        best = r;
      }
    }
    return best?.number('amount');
  }

  /// Only expenses use the budget. Income never makes it bigger, moving money
  /// between accounts never makes it smaller, and a card counts on the day it
  /// is swiped, not when its bill is paid.
  MonthUse use(String month) {
    final u = MonthUse(month, budgetFor(month));
    for (final r in _live(Tab.spending)) {
      final e = Entry(r);
      if (e.month != month) continue;
      u.used += e.amount;
      u.byPerson.update(e.person, (n) => n + e.amount, ifAbsent: () => e.amount);
      for (final p in e.parts) {
        u.byCategory.update(p.category, (n) => n + p.amount, ifAbsent: () => p.amount);
      }
    }
    return u;
  }

  /// What is left for each remaining day of this month, today included.
  int perDay(MonthUse u) {
    final d = now();
    return u.left <= 0 ? 0 : u.left ~/ (daysIn(u.month) - d.day + 1);
  }

  /// Always worked out from the entries, never stored. Entries dated before
  /// the opening balance are already inside it.
  Map<String, int> balances() {
    final b = {for (final a in accounts) a.id: a.opening};
    void move(String id, String date, int amount) {
      final a = find(Tab.accounts, id);
      if (a != null && b.containsKey(id) && date.compareTo(Account(a).since) >= 0) {
        b[id] = b[id]! + amount;
      }
    }

    for (final r in _live(Tab.spending).followedBy(_live(Tab.moves))) {
      final e = Entry(r), date = r.text('date');
      if (e.isExpense || e.isTransfer) move(e.from, date, -e.amount);
      if (e.isIncome || e.isTransfer) move(e.to, date, e.amount);
    }
    return b;
  }

  List<Entry> incomeFor(String month) => [
    for (final r in _live(Tab.moves))
      if (Entry(r).isIncome && Entry(r).month == month) Entry(r),
  ];

  // ---- who may do what ----

  bool get canSetBudget => me?.isAdult ?? false;
  bool get canInvite => me?.isAdmin ?? false;

  /// People change only their own entries. An adult also looks after the
  /// entries of someone who has no phone.
  bool canChange(Entry e) {
    final m = me;
    if (m == null) return false;
    if (e.typed == m.id || e.person == m.id) return true;
    final who = find(Tab.lists, e.person);
    return m.isAdult && who != null && Member(who).isProfile;
  }

  List<Member> get canAddFor {
    final m = me;
    if (m == null) return [];
    return m.isAdult ? members : [m];
  }

  // ---- changing ----

  int get _stamp => now().toUtc().millisecondsSinceEpoch;

  Rec _new(Tab t, Map<String, Object?> v, {String? id}) =>
      Rec(t, id ?? newId(), v, at: _stamp, by: setting('me'));

  Future<void> _save(List<Rec> recs) async {
    await store.put(recs);
    for (final r in recs) {
      _all[r.tab]![r.id] = r;
    }
    notifyListeners();
    onTyped?.call();
  }

  /// Takes in what the family's sheets hold. Does not count as typing.
  Future<void> take(List<Rec> recs) async {
    if (recs.isEmpty) return;
    // Something typed while the sheets were being read is newer: keep it.
    // Anything already sent follows the sheet, even back to an older version
    // that someone restored in Google.
    final keep = [
      for (final r in recs)
        if (_all[r.tab]![r.id] case final mine when mine == null || mine.sent || mine.at <= r.at) r,
    ];
    await store.put(keep);
    for (final r in keep) {
      _all[r.tab]![r.id] = r;
    }
    notifyListeners();
  }

  /// Marks [recs] as sent, unless they changed again in the meantime.
  Future<void> markSent(Iterable<Rec> recs) async {
    final done = [
      for (final r in recs)
        if (_all[r.tab]![r.id] case final mine? when mine.at == r.at && mine.by == r.by)
          mine.marked(sent: true),
    ];
    await store.put(done);
    for (final r in done) {
      _all[r.tab]![r.id] = r;
    }
    notifyListeners();
  }

  /// The first person becomes the admin. Works before any Google login.
  Future<void> start(String name, {String email = ''}) async {
    var n = 0;
    final admin = _new(Tab.lists, {
      'type': 'Member',
      'name': name.trim(),
      'role': 'Admin',
      'email': email,
      'joined': 'yes',
      'order': 0, //
    });
    Rec cat(String id, String name, String use) => Rec(
      Tab.lists,
      id,
      {'type': 'Category', 'name': name, 'role': use, 'order': n++},
      at: _stamp,
      by: admin.id,
    );
    await set('me', admin.id);
    await _save([
      Rec(admin.tab, admin.id, admin.v, at: admin.at, by: admin.id),
      for (final c in _categories.entries) cat(c.key, c.value, 'Spending'),
      for (final c in _incomes.entries) cat(c.key, c.value, 'Income'),
    ]);
  }

  Future<void> setBudget(String month, int amount) async {
    // The same id on every phone, so two people can't make two budgets.
    final id = 'budget-$month', old = find(Tab.budgets, id), before = budgetFor(month);
    if (old != null && !old.removed && old.number('amount') == amount) return;
    final next = old == null
        ? _new(Tab.budgets, {'month': month, 'amount': amount}, id: id)
        : old.change({'amount': amount}, now: _stamp, by: setting('me'), removed: false);
    await _save([
      next,
      _history(
        id,
        '${monthName(month, now())} budget',
        before == null ? 'Set to ${rupees(amount)}' : '${rupees(before)} to ${rupees(amount)}',
      ),
    ]);
  }

  Rec _history(String about, String title, String what) => _new(Tab.history, {
    'when': clock(now()), 'about': title, 'what': what, 'entry': about, 'person': setting('me'), //
  });

  List<Rec> historyOf(String id) =>
      _live(Tab.history).where((r) => r.text('entry') == id).toList()
        ..sort((a, b) => a.at.compareTo(b.at));

  Future<Entry> addEntry({
    required String kind,
    required int amount,
    required DateTime date,
    String what = '',
    String from = '',
    String to = '',
    required String person,
    String forWhom = everyone,
    required String month,
    List<Part> parts = const [],
  }) async {
    assert(amount > 0);
    assert(kind == 'Transfer' || parts.fold(0, (s, p) => s + p.amount) == amount);
    final tab = kind == 'Expense' ? Tab.spending : Tab.moves;
    final r = _new(tab, {
      if (tab == Tab.moves) 'kind': kind,
      if (tab == Tab.spending) 'for': forWhom,
      'date': dayKey(date),
      'amount': amount,
      'what': what.trim(),
      'from': from,
      'person': person,
      'month': month,
      'typed': setting('me'),
      if (tab == Tab.moves) 'to': to,
      if (kind != 'Transfer') 'split': writeParts(parts),
    });
    await _save([r]);
    return Entry(r);
  }

  /// Saves a correction and writes down what changed. An expense stays an
  /// expense: a wrong type is deleted and added again.
  Future<void> changeEntry(Entry old, Map<String, Object?> with_) async {
    if (!canChange(old)) throw StateError('Only their own entries');
    final next = old.r.change(with_, now: _stamp, by: setting('me'));
    final e = Entry(next);
    final said = [
      if (old.amount != e.amount) '${rupees(old.amount)} to ${rupees(e.amount)}',
      if (old.r.text('date') != next.text('date'))
        '${longDay(old.date, now())} to ${longDay(e.date, now())}',
      if (_catNames(old) != _catNames(e)) '${_catNames(old)} to ${_catNames(e)}',
      if (old.from != e.from) '${account(old.from)} to ${account(e.from)}',
      if (old.to != e.to) '${account(old.to)} to ${account(e.to)}',
      if (old.person != e.person) '${person(old.person)} to ${person(e.person)}',
      if (old.forWhom != e.forWhom) 'for ${person(old.forWhom)} to for ${person(e.forWhom)}',
      if (old.month != e.month && !(old.month == _ownMonth(old) && e.month == _ownMonth(e)))
        '${countsIn(old.month)} to ${countsIn(e.month)}',
      if (old.what != e.what) 'note changed',
      if (old.amount == e.amount &&
          old.r.text('split') != next.text('split') &&
          _catNames(old) == _catNames(e))
        'split changed',
    ];
    if (said.isEmpty) return;
    await _save([next, _history(old.id, titleOf(e), said.join('. '))]);
  }

  String _ownMonth(Entry e) => monthKey(e.date);
  String _catNames(Entry e) =>
      e.isTransfer ? '' : e.parts.map((p) => category(p.category)).join(' and ');

  Future<void> removeEntry(Entry e) async {
    if (!canChange(e)) throw StateError('Only their own entries');
    await _save([
      e.r.change({}, now: _stamp, by: setting('me'), removed: true),
      _history(e.id, titleOf(e), 'Deleted. It was ${rupees(e.amount)}'),
    ]);
  }

  Future<void> restoreEntry(Entry e) async {
    final gone = find(e.r.tab, e.id)!;
    await _save([
      gone.change({}, now: _stamp, by: setting('me'), removed: false),
      _history(e.id, titleOf(e), 'Put back'),
    ]);
  }

  /// [balance] is typed as a plain amount; what we owe is kept below zero.
  Future<void> addAccount(String name, AccountType type, String person, int balance) => _save([
    _new(Tab.accounts, {
      'name': name.trim(), 'type': type.name, 'person': person, 'opening': balance * type.sign,
      'date': dayKey(now()), 'order': accounts.length, //
    }),
  ]);

  /// Moves the opening balance so that the balance today is what was typed.
  Future<void> changeAccount(
    Account a, {
    required String name,
    required String person,
    required int balance,
  }) async {
    final current = balances()[a.id] ?? 0, wanted = balance * a.type.sign;
    await _save([
      a.r.change(
        {'name': name.trim(), 'person': person, 'opening': a.opening + wanted - current},
        now: _stamp,
        by: setting('me'),
      ),
      if (current != wanted)
        _history(
          a.id,
          name.trim(),
          'Balance corrected from ${rupees(current)} to ${rupees(wanted)}',
        ),
    ]);
  }

  bool accountIsUsed(String id) => entries.any((e) => e.from == id || e.to == id);

  Future<void> removeAccount(Account a) =>
      _save([a.r.change({}, now: _stamp, by: setting('me'), removed: true)]);

  Future<Member> addMember(String name, String role, {String email = ''}) async {
    final r = _new(Tab.lists, {
      'type': 'Member', 'name': name.trim(), 'role': role, 'email': email.trim().toLowerCase(),
      'joined': '', 'order': members.fold(0, (n, m) => max(n, m.r.number('order'))) + 1, //
    });
    await _save([r]);
    return Member(r);
  }

  Future<void> changeMember(Member m, Map<String, Object?> with_, {bool? removed}) =>
      _save([m.r.change(with_, now: _stamp, by: setting('me'), removed: removed)]);

  /// Empties this phone. The family's sheets are not touched.
  Future<void> clear() async {
    await store.clear();
    await load();
  }
}
