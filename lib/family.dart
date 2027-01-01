/// The family book: what is in it, what it adds up to, and who may change what.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' hide Category;

import 'categories.dart';
import 'money.dart';
import 'records.dart';
import 'store.dart';

/// The time given to the categories every book starts with. Being older than
/// anything a person did, they never undo a new name or a removal.
const _builtInAt = 1;

/// What the family used from one month's budget.
class MonthUse {
  MonthUse(this.month, this.budget);
  final String month;

  /// Null until someone sets a budget.
  final int? budget;
  int used = 0;
  final byPerson = <String, int>{};
  int get left => (budget ?? 0) - used;
}

/// What went to one category, and to each sub-category in it.
class Spent {
  Spent(this.category);
  final String category;
  int amount = 0;
  final _subs = <String, int>{};

  /// The largest first. The empty id is what has no sub-category; it is last.
  List<(String, int)> get subs => [for (final e in _subs.entries) (e.key, e.value)]
    ..sort((a, b) {
      if (a.$1.isEmpty != b.$1.isEmpty) return a.$1.isEmpty ? 1 : -1;
      return b.$2.compareTo(a.$2);
    });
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
    if (started) await addBuiltIn();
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

  /// The sheets are in the app's folder in this person's own Google Drive.
  bool get hasFolder => setting('folder') == 'mine';

  // ---- reading ----

  Iterable<Rec> _live(Tab t) => _all[t]!.values.where((r) => !r.removed);
  Rec? find(Tab t, String id) => _all[t]![id];
  Iterable<Rec> all(Tab t) => _all[t]!.values;

  /// What a person typed here and the family can't see yet.
  int get unsent =>
      _all.values.expand((m) => m.values).where((r) => !r.sent && r.at > _builtInAt).length;

  Member? get me {
    final r = find(Tab.lists, setting('me'));
    return r == null || r.removed ? null : Member(r);
  }

  List<Member> get members => [
    for (final r in _live(Tab.lists))
      if (r.text('type') == 'Member') Member(r),
  ]..sort((a, b) => a.r.number('order').compareTo(b.r.number('order')));

  Iterable<Category> get _categories => [
    for (final r in _live(Tab.lists))
      if (r.text('type') == 'Category') Category(r),
  ]..sort((a, b) => a.r.number('order').compareTo(b.r.number('order')));

  static const _last = {'other', 'otherin'};

  /// Without the sub-categories. "Something else" always comes last.
  List<Category> categories({required bool income}) {
    final all = _categories.where((c) => c.isIncome == income && c.under.isEmpty);
    return [...all.where((c) => !_last.contains(c.id)), ...all.where((c) => _last.contains(c.id))];
  }

  List<Category> subCategories(String of) => [..._categories.where((c) => c.under == of)];

  /// The category [id] belongs to: itself, unless it is a sub-category.
  String mainOf(String id) {
    final r = find(Tab.lists, id);
    if (r == null || r.text('type') != 'Category') return id;
    final under = Category(r).under;
    return under.isEmpty || find(Tab.lists, under) == null ? id : under;
  }

  List<Account> get accounts =>
      [for (final r in _live(Tab.accounts)) Account(r)]
        ..sort((a, b) => a.r.number('order').compareTo(b.r.number('order')));

  /// People who have no part in the book, such as parents who live elsewhere,
  /// relatives and friends. We give them money for good, or lend it. Each is an
  /// account that holds only what they still owe us.
  List<Account> get outsiders => [...accounts.where((a) => a.type == AccountType.lent)];

  bool isOutsider(String id) => switch (find(Tab.accounts, id)) {
    final r? => Account(r).type == AccountType.lent,
    null => false,
  };

  /// Who outside the book gets the money of a plan. Empty for any other plan.
  String outsiderOf(Planned p) => p.forWhom.isNotEmpty ? p.forWhom : (isOutsider(p.to) ? p.to : '');

  /// All that was given to, paid for, lent to or paid back by someone outside
  /// the book. The newest first.
  List<Entry> entriesWith(String who) => [
    ...entries.where((e) => e.from == who || e.to == who || e.isExpense && e.forWhom == who),
  ];

  /// What someone outside the book got for good since the day [since]: also
  /// what was paid for them, and lent money that they never paid back.
  int givenTo(String who, DateTime since) =>
      entriesWith(who)
          .where((e) => e.isExpense && !e.date.isBefore(since))
          .fold(0, (n, e) => n + e.amount);

  /// The category that money given to [who] starts with: the one it had the
  /// last time. For parents who get money every month, anything more is extra.
  String giftCategory(String who, {bool planned = false}) {
    final plan = plans.where((p) => p.forWhom == who).firstOrNull?.category;
    final last = entriesWith(who).where((e) => e.isGift && !e.isPlanned).firstOrNull;
    final wanted = planned
        ? [?plan, 'elders.monthly', 'elders', 'people']
        : [
            ?last?.parts.first.category,
            if (plan != null && mainOf(plan) == 'elders') 'elders.extra',
            ?plan,
            'people',
          ];
    return wanted.firstWhere((id) => find(Tab.lists, id)?.removed == false, orElse: () => '');
  }

  List<Planned> get plans =>
      [for (final r in _live(Tab.plans)) Planned(r)]
        ..sort((a, b) => a.day != b.day ? a.day.compareTo(b.day) : a.name.compareTo(b.name));

  /// Newest day first. On the same day, the last typed comes first.
  List<Entry> get entries =>
      [for (final r in _live(Tab.spending)) Entry(r), for (final r in _live(Tab.moves)) Entry(r)]
        ..sort((a, b) {
          final d = b.r.text('date').compareTo(a.r.text('date'));
          return d != 0 ? d : b.r.at.compareTo(a.r.at);
        });

  /// A name also for people, accounts and categories that were removed.
  String nameOf(Tab t, String id) => find(t, id)?.text('name') ?? '';

  /// Also for someone outside the book.
  String person(String id) => id == everyone
      ? 'Everyone'
      : nameOf(find(Tab.lists, id) == null ? Tab.accounts : Tab.lists, id);
  String category(String id) => nameOf(Tab.lists, id);

  /// "Groceries: Vegetables"
  String categoryInFull(String id) {
    final main = mainOf(id);
    return main == id ? category(id) : '${category(main)}: ${category(id)}';
  }

  String account(String id) => nameOf(Tab.accounts, id);

  String titleOf(Entry e) {
    if (e.what.isNotEmpty) return e.what;
    if (e.isTransfer) return _moveName(e);
    return e.parts.map((p) => category(p.category)).join(' and ');
  }

  String _moveName(Entry e) {
    AccountType? type(String id) => switch (find(Tab.accounts, id)) {
      final r? => Account(r).type,
      null => null,
    };
    final a = type(e.from), b = type(e.to);
    if (a == AccountType.lent) return '${account(e.from)} paid back';
    return switch (b) {
      AccountType.lent => 'Lent to ${account(e.to)}',
      AccountType.card => 'Card bill paid',
      AccountType.loan => 'Loan paid',
      AccountType.cash when a == AccountType.bank || a == AccountType.card => 'Cash withdrawn',
      _ => 'Transfer',
    };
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
    }
    return u;
  }

  /// Where [month]'s budget went, the largest first. For one person with [who].
  List<Spent> spentOn(String month, {String who = ''}) {
    final all = <String, Spent>{};
    for (final r in _live(Tab.spending)) {
      final e = Entry(r);
      if (e.month != month || who.isNotEmpty && e.person != who) continue;
      for (final p in e.parts) {
        if (p.amount == 0) continue;
        final main = mainOf(p.category), s = all.putIfAbsent(main, () => Spent(main));
        s.amount += p.amount;
        s._subs.update(
          p.category == main ? '' : p.category,
          (n) => n + p.amount,
          ifAbsent: () => p.amount,
        );
      }
    }
    return all.values.toList()..sort((a, b) {
      final d = b.amount.compareTo(a.amount);
      return d != 0 ? d : category(a.category).compareTo(category(b.category));
    });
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

  /// Every entry that took from this account or gave to it.
  Iterable<Entry> entriesOf(String account) =>
      _live(Tab.spending)
          .followedBy(_live(Tab.moves))
          .map(Entry.new)
          .where((e) => e.from == account || e.to == account);

  /// What was paid for the plan or loan [of] in [month] through its own button.
  List<Entry> paidFor(String of, String month) => [
    for (final r in _live(Tab.spending).followedBy(_live(Tab.moves)))
      if (r.id.startsWith(dueId(of, month))) Entry(r),
  ];

  /// An id for the next payment of the same month, also after one was deleted.
  String nextDueId(String of, String month) {
    final start = dueId(of, month);
    final n = _all[Tab.spending]!.keys
        .followedBy(_all[Tab.moves]!.keys)
        .where((id) => id.startsWith(start))
        .length;
    return n == 0 ? start : '$start-${n + 1}';
  }

  List<Entry> incomeFor(String month) => [
    for (final r in _live(Tab.moves))
      if (Entry(r).isIncome && Entry(r).month == month) Entry(r),
  ];

  // ---- who may do what ----

  bool get canSetBudget => me?.isAdult ?? false;
  bool get canInvite => me?.isAdmin ?? false;
  bool get canSetCategories => me?.isAdult ?? false;
  bool get canPlan => me?.isAdult ?? false;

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
    final admin = _new(Tab.lists, {
      'type': 'Member',
      'name': name.trim(),
      'role': 'Admin',
      'email': email,
      'joined': 'yes',
      'order': 0, //
    });
    await set('me', admin.id);
    await addBuiltIn();
    await _save([Rec(admin.tab, admin.id, admin.v, at: admin.at, by: admin.id)]);
  }

  // ---- categories ----

  static String _use(String under) => under.isEmpty ? 'Spending' : 'Under $under';

  /// Adds the categories this book does not have yet, such as after an
  /// update. They are the same on every phone, so it does not matter if two
  /// phones add them. Returns what was added.
  Future<List<Rec>> addBuiltIn() async {
    var n = 0;
    Rec cat(String id, String name, String use, {String under = ''}) => Rec(
      Tab.lists,
      id,
      {'type': 'Category', 'name': name, 'role': use, 'order': n++, 'joined': under},
      at: _builtInAt,
      by: '',
    );
    final missing = [
      for (final c in spendingCategories.entries) cat(c.key, c.value.$1, _use('')),
      for (final c in incomeCategories.entries) cat(c.key, c.value, 'Income'),
      for (final c in spendingCategories.entries)
        for (final s in c.value.$2.entries)
          cat('${c.key}.${s.key}', s.value, _use(c.value.$1), under: c.key),
    ].where((r) => find(Tab.lists, r.id) == null).toList();
    if (missing.isEmpty) return missing;
    await store.put(missing);
    for (final r in missing) {
      _all[r.tab]![r.id] = r;
    }
    notifyListeners();
    return missing;
  }

  /// These signs part the words in the sheet and in what Gemini writes.
  static String _clean(String name) =>
      name.replaceAll(RegExp(r'[|:]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  Iterable<Rec> _named(String name, String under, bool income) => _all[Tab.lists]!.values.where(
    (r) =>
        r.text('type') == 'Category' &&
        Category(r).isIncome == income &&
        Category(r).under == under &&
        r.text('name').toLowerCase() == name.toLowerCase(),
  );

  /// Adds a category, or a sub-category of [under]. Income has only
  /// categories. Returns what is wrong, in words, or null when it worked.
  Future<String?> addCategory(String name, {String under = '', bool income = false}) async {
    if (!canSetCategories) throw StateError('Only adults');
    name = _clean(name);
    if (name.isEmpty) return 'Type a name first.';
    final same = _named(name, under, income).toList();
    if (same.any((r) => !r.removed)) return '$name is already there.';
    if (same.isNotEmpty) {
      // It was removed before: bring it back with its old entries.
      await _save([
        same.first.change({'name': name}, now: _stamp, by: setting('me'), removed: false),
      ]);
      return null;
    }
    final last = _categories.fold(0, (n, c) => max(n, c.r.number('order')));
    await _save([
      _new(Tab.lists, {
        'type': 'Category', 'name': name, 'role': income ? 'Income' : _use(category(under)),
        'order': last + 1, 'joined': under, //
      }),
    ]);
    return null;
  }

  Future<String?> renameCategory(Category c, String name) async {
    if (!canSetCategories) throw StateError('Only adults');
    name = _clean(name);
    if (name.isEmpty) return 'Type a name first.';
    if (name == c.name) return null;
    if (_named(name, c.under, c.isIncome).any((r) => !r.removed && r.id != c.id)) {
      return '$name is already there.';
    }
    await _save([
      c.r.change({'name': name}, now: _stamp, by: setting('me')),
      // The sheet says "Under Groceries" next to each sub-category.
      for (final s in subCategories(c.id))
        s.r.change({'role': _use(name)}, now: _stamp, by: setting('me')),
    ]);
    return null;
  }

  /// Nobody can choose it any more. Entries that have it keep its name.
  Future<String?> removeCategory(Category c) async {
    if (!canSetCategories) throw StateError('Only adults');
    if (c.under.isEmpty && categories(income: c.isIncome).length == 1) {
      return 'Keep at least one category.';
    }
    await _save([c.r.change({}, now: _stamp, by: setting('me'), removed: true)]);
    return null;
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

  /// Also true for an entry that was deleted.
  bool hasEntry(String id) => find(Tab.spending, id) != null || find(Tab.moves, id) != null;

  /// With [id] for one that comes from somewhere else, such as Google Tasks.
  Future<Entry> addEntry({
    String? id,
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
    }, id: id);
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
      e.isTransfer ? '' : e.parts.map((p) => categoryInFull(p.category)).join(' and ');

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
  /// [facts] are what a card or a loan has besides, such as its limit.
  Future<void> addAccount(
    String name,
    AccountType type,
    String person,
    int balance, {
    Map<String, Object?> facts = const {},
  }) => _save([
    _new(Tab.accounts, {
      'name': name.trim(), 'type': type.name, 'person': person, 'opening': balance * type.sign,
      'date': dayKey(now()), 'order': accounts.length, ...facts, //
    }),
  ]);

  /// Writes down what the bank's bill of the day [made] says, or with null
  /// goes back to adding up the entries.
  Future<void> setBill(Account card, DateTime made, int? amount) => _save([
    card.r.change(
      {'billed': amount ?? 0, 'billedOn': amount == null ? '' : dayKey(made)},
      now: _stamp,
      by: setting('me'),
    ),
  ]);

  /// Someone outside the book whom we give or lend money. Returns their
  /// account; it is the one already there if the name is. It starts at nothing
  /// and counts every entry, also one with a date before today.
  Future<String> addOutsider(String name, String whose) async {
    name = name.trim();
    for (final a in accounts) {
      if (isOutsider(a.id) && a.name.toLowerCase() == name.toLowerCase()) return a.id;
    }
    final r = _new(Tab.accounts, {
      'name': name, 'type': AccountType.lent.name, 'person': whose, 'opening': 0,
      'date': '2000-01-01', 'order': accounts.length, //
    });
    await _save([r]);
    return r.id;
  }

  /// Moves the opening balance so that the balance today is what was typed.
  Future<void> changeAccount(
    Account a, {
    required String name,
    required String person,
    required int balance,
    Map<String, Object?> facts = const {},
  }) async {
    final current = balances()[a.id] ?? 0, wanted = balance * a.type.sign;
    await _save([
      a.r.change(
        {'name': name.trim(), 'person': person, 'opening': a.opening + wanted - current, ...facts},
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

  bool accountIsUsed(String id) =>
      entriesWith(id).isNotEmpty ||
      plans.any((p) => p.from == id || p.to == id || p.forWhom == id) ||
      accounts.any((a) => a.autoFrom == id);

  /// Adds a planned payment, or changes [old].
  Future<void> savePlan(Map<String, Object?> v, {Planned? old}) async {
    if (!canPlan) throw StateError('Only adults');
    await _save([
      old == null
          ? _new(Tab.plans, {...v, 'order': plans.length})
          : old.r.change(v, now: _stamp, by: setting('me')),
    ]);
  }

  /// Payments that were made stay in the book.
  Future<void> removePlan(Planned p) async {
    if (!canPlan) throw StateError('Only adults');
    await _save([p.r.change({}, now: _stamp, by: setting('me'), removed: true)]);
  }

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
