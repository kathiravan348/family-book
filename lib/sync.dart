/// Keeps this phone and the family's two sheets the same.
library;

import 'package:flutter/foundation.dart';

import 'family.dart';
import 'gemini.dart';
import 'google.dart';
import 'money.dart';
import 'records.dart';

/// What one tab needs, after comparing the phone with the sheet.
class Plan {
  final take = <Rec>[]; // newer in the sheet
  final done = <Rec>[]; // already there: an earlier send worked after all
  final add = <Rec>[]; // not in the sheet yet
  final replace = <int, Rec>{}; // by row number
  final extra = <int, Rec>{}; // the same record written twice
  int unreadable = 0;
}

/// The last change wins. Nothing typed on a phone is dropped because a row
/// went missing from the sheet: it is sent again.
Plan compare(Iterable<Rec> phone, List<SheetRow> sheet) {
  final plan = Plan(), best = <String, SheetRow>{};
  for (final s in sheet) {
    final r = s.rec;
    if (r == null) {
      plan.unreadable++;
      continue;
    }
    final other = best[r.id];
    if (other == null) {
      best[r.id] = s;
    } else if (r.at > other.rec!.at) {
      best[r.id] = s;
      plan.extra[other.row] = other.rec!;
    } else {
      plan.extra[s.row] = r;
    }
  }
  final mine = {for (final r in phone) r.id: r};
  for (final s in best.values) {
    final theirs = s.rec!, r = mine[theirs.id];
    if (r == null || r.sent && !r.sameAs(theirs) || !r.sent && theirs.at > r.at) {
      plan.take.add(theirs);
    } else if (!r.sent) {
      r.sameAs(theirs) ? plan.done.add(r) : plan.replace[s.row] = r;
    }
  }
  plan.add.addAll(mine.values.where((r) => !best.containsKey(r.id)));
  return plan;
}

/// A family book in someone's Google account, with them in its family list.
class FoundFamily {
  FoundFamily(this.id, this.budget, this.kept, this.rows, this.me);
  final String id, budget, kept;

  /// What the budget sheet holds.
  final List<Rec> rows;
  final Rec me;

  late final people = [
    for (final r in rows)
      if (r.tab == Tab.lists && r.text('type') == 'Member' && !r.removed) Member(r).name,
  ];
  late final expenses = rows.where((r) => r.tab == Tab.spending && !r.removed).length;
  late final last = DateTime.fromMillisecondsSinceEpoch(
    rows.fold(0, (at, r) => r.at > at ? r.at : at),
  );
}

class Syncer extends ChangeNotifier {
  Syncer(this.family, this.sheets);
  final Family family;
  final Sheets sheets;

  bool running = false;
  bool _again = false;
  GoogleTrouble? trouble;
  int unreadable = 0;

  /// Why the entries from Gemini could not be read. It never stops the sheets.
  GoogleTrouble? tasksTrouble;
  List<Spoken> _spoken = const [];

  String _id(Book b) => family.setting(b == Book.budget ? 'budgetSheet' : 'keptSheet');

  /// Waits until nothing is being read or sent.
  Future<void> rest() async {
    while (running) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  /// Nothing of the book stays here after it is locked or taken away.
  void forget() {
    _spoken = const [];
    trouble = tasksTrouble = null;
    unreadable = 0;
    sheets.email = null;
  }

  /// Reads both sheets, then sends what is waiting. Safe to call any time.
  Future<void> run({bool mayAsk = false}) async {
    if (!family.connected) return;
    if (running) {
      _again = true;
      return;
    }
    running = true;
    trouble = null;
    notifyListeners();
    var listened = false;
    try {
      sheets.email = family.setting('email');
      if (mayAsk) await sheets.access.token(email: sheets.email, mayAsk: true);
      do {
        _again = false;
        await _once();
        await _tidy();
        // After the sheets, which say what is already in the book. Inside the
        // loop, so that an entry typed meanwhile still goes out in this run.
        if (!listened) await _listen(mayAsk: mayAsk);
        listened = true;
      } while (_again);
      await family.set('lastSync', family.now().toIso8601String());
    } on GoogleTrouble catch (e) {
      trouble = e;
    } catch (e) {
      trouble = GoogleTrouble(Trouble.other, '$e');
    } finally {
      running = false;
      notifyListeners();
    }
  }

  /// Moves the two sheets into the "Family book" folder, once, on the phone of
  /// the person whose Google Drive holds them. The entries never wait for it.
  Future<void> _tidy() async {
    final today = dayKey(family.now());
    if (const ['mine', 'theirs'].contains(family.setting('folder'))) return;
    if (family.setting('folder') == today) return;
    try {
      final mine = await sheets.tidy([
        for (final b in Book.values) _id(b),
      ], family.setting('familyId'));
      await family.set('folder', mine ? 'mine' : 'theirs');
    } catch (e) {
      const soon = {Trouble.offline, Trouble.busy, Trouble.needsPerson};
      if (e is GoogleTrouble && soon.contains(e.kind)) return;
      await family.set('folder', today); // again tomorrow
    }
  }

  // ---- entries from Gemini, only on a phone where someone turned them on ----

  bool get listens => family.connected && family.setting('gemini') == 'on';

  Set<String> get _notAdded => {
    for (final id in family.setting('geminiNo').split(' '))
      if (id.isNotEmpty) id,
  };

  /// What waits for a yes: not in the book, also not deleted there, and not
  /// refused on this phone.
  List<Spoken> get waiting {
    if (!listens) return const [];
    final no = _notAdded;
    return [
      for (final s in _spoken)
        if (!no.contains(s.id) && !family.hasEntry(s.id)) s,
    ];
  }

  Future<void> _listen({required bool mayAsk}) async {
    if (!listens) return;
    try {
      if (mayAsk) await sheets.askTasks();
      final got = await sheets.spoken();
      if (!listens) return; // turned off meanwhile
      _spoken = got;
      tasksTrouble = null;
      // A task that is ticked off or gone need not be remembered.
      final no = _notAdded, still = no.intersection({for (final s in got) s.id});
      if (still.length < no.length) await family.set('geminiNo', still.join(' '));
    } on GoogleTrouble catch (e) {
      tasksTrouble = e;
    } catch (e) {
      tasksTrouble = GoogleTrouble(Trouble.other, '$e');
    }
  }

  /// Turns the entries from Gemini on for this phone. Google asks the person
  /// first; if that or the first look fails, they stay off.
  Future<void> startListening() async {
    sheets.email = family.setting('email');
    await sheets.askTasks();
    _spoken = await sheets.spoken();
    tasksTrouble = null;
    await family.set('gemini', 'on');
  }

  Future<void> stopListening() async {
    _spoken = const [];
    tasksTrouble = null;
    await family.set('gemini', '');
  }

  Future<void> dontAdd(String id) => family.set('geminiNo', {..._notAdded, id}.join(' '));
  Future<void> askAgain(String id) => family.set('geminiNo', _notAdded.difference({id}).join(' '));

  Future<void> _once() async {
    // Take everything in first, so that names are known when rows are written.
    final plans = <Tab, Plan>{};
    for (final b in Book.values) {
      final got = await sheets.read(_id(b), b);
      for (final e in got.entries) {
        plans[e.key] = compare(family.all(e.key), e.value);
      }
    }
    unreadable = plans.values.fold(0, (n, p) => n + p.unreadable);
    await family.take([for (final p in plans.values) ...p.take]);
    await family.markSent([for (final p in plans.values) ...p.done]);
    // Only now is it known which categories the family's sheet does not have.
    plans[Tab.lists]!.add.addAll(await family.addBuiltIn());

    var sentAny = false;
    for (final b in Book.values) {
      final over = <String, List<List<Object>>>{};
      final sent = <Rec>[];
      void put(Tab t, int row, List<Object> cells) =>
          over["'${t.title}'!A$row:${t.lastLetter}$row"] = [cells];
      for (final MapEntry(key: t, value: p) in plans.entries.where((e) => e.key.book == b)) {
        for (final MapEntry(key: row, value: r) in p.replace.entries) {
          put(t, row, Sheets.writeRow(r, shownName));
          sent.add(r);
        }
        for (final MapEntry(key: row, value: r) in p.extra.entries) {
          // A row is never emptied or removed: that would move the others.
          if (r.removed && r.id.endsWith('-copy$row')) continue;
          put(t, row, Sheets.writeRow(_copy(r, row), shownName));
        }
      }
      if (over.isNotEmpty) await sheets.overwrite(_id(b), over);
      await family.markSent(sent);
      for (final MapEntry(key: t, value: p) in plans.entries.where((e) => e.key.book == b)) {
        if (p.add.isEmpty) continue;
        await sheets.append(_id(b), t, [for (final r in p.add) Sheets.writeRow(r, shownName)]);
        await family.markSent(p.add);
        sentAny = true;
      }
      sentAny |= over.isNotEmpty;
    }
    if (sentAny || family.setting('reportDay') != dayKey(family.now())) await _writeReport();
  }

  /// A second copy of a row becomes its own deleted record, so that totals in
  /// the sheet do not count it.
  Rec _copy(Rec r, int row) =>
      Rec(r.tab, '${r.id}-copy$row', r.v, at: r.at, by: r.by, removed: true);

  /// The names people read in the sheet, next to the ids the app uses.
  String shownName(Rec r, String key) => switch (key) {
    'personName' => family.person(r.text('person')),
    'forName' => r.tab == Tab.budgets ? 'Everything' : family.person(r.text('for')),
    'viaName' => Planned(r).forWhom.isEmpty ? '' : Planned(r).via.title,
    'typedName' => family.person(r.text('typed')),
    'fromName' => family.account(r.text('from')),
    'toName' => family.account(r.text('to')),
    'monthName' when isMonth(r.text('month')) => monthAndYear(r.text('month')),
    'monthName' => r.text('month') == outsideBudget ? 'Not in the budget' : '',
    'typeName' => Account(r).type.title,
    'autoName' => family.account(r.text('autoFrom')),
    'repeats' => repeats[Planned(r).every] ?? 'Every ${Planned(r).every} months',
    'how' => Planned(r).isAuto ? 'Auto debit' : 'We pay it',
    'planCategory' => family.categoryInFull(r.text('category')),
    'categoryName' when Entry(r).isTransfer => '',
    'categoryName' when Entry(r).parts.length == 1 => family.categoryInFull(
      Entry(r).parts.single.category,
    ),
    'categoryName' => Entry(
      r,
    ).parts.map((p) => '${family.categoryInFull(p.category)} ${p.amount}').join(', '),
    _ => '',
  };

  static const _reportRows = 60;

  /// Ready totals for Gemini to read. Budget only: no balances, no income.
  Future<void> _writeReport() async {
    final now = family.now(), month = monthKey(now), u = family.use(month);
    final spent = family.spentOn(month);
    final rows = <List<Object>>[
      ['Report for', monthAndYear(month)],
      ['Budget', u.budget ?? 'Not set'],
      ['Used', u.used],
      ['Left', u.budget == null ? 'Not set' : u.left],
      ['Left for each day', u.budget == null ? 'Not set' : family.perDay(u)],
      ['Last update', '${clock(now)} ${now.year}'],
      ['', ''],
      ['Spent by category', ''],
      for (final s in spent) [family.category(s.category), s.amount],
      ['', ''],
      ['Spent by person', ''],
      for (final m in family.members) [m.name, u.byPerson[m.id] ?? 0],
    ];
    final subs = [
      for (final s in spent)
        for (final (id, n) in s.subs)
          if (id.isNotEmpty) (family.categoryInFull(id), n),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    // The whole report stays within the rows it always had: an earlier version
    // on another phone clears only those.
    final room = _reportRows - rows.length - 2;
    if (subs.isNotEmpty && room > 1) {
      rows.addAll([
        ['', ''],
        ['Spent by sub-category', ''],
        for (final (name, n) in subs.take(subs.length > room ? room - 1 : room)) [name, n],
        if (subs.length > room) ['The smaller ones are in the app', ''],
      ]);
    }
    while (rows.length < _reportRows) {
      rows.add(['', '']);
    }
    await sheets.overwrite(_id(Book.budget), {'Report!A1:B${rows.length}': rows});
    await family.set('reportDay', dayKey(now));
  }

  // ---- starting, joining, inviting ----

  Future<({String email, String name})> login() => sheets.login();

  /// Makes the two sheets in this person's Google Drive and fills them with
  /// what is on this phone. If it stops half way, calling it again goes on.
  Future<void> startSheets(String email) async {
    final m = family.me!, before = family.setting('email');
    if (before.isNotEmpty && before != email) {
      // An earlier try stopped half way with another Google account. A sheet
      // made there can't be opened from this one, so start both again.
      await family.set('budgetSheet', '');
      await family.set('keptSheet', '');
      await family.set('folder', '');
    }
    if (m.email != email) await family.changeMember(m, {'email': email});
    await family.set('email', email);
    sheets.email = email;
    if (family.setting('familyId').isEmpty) await family.set('familyId', newId());
    for (final b in Book.values) {
      if (_id(b).isNotEmpty) continue;
      final id = await sheets.create(b, family.setting('familyId'));
      await family.set(b == Book.budget ? 'budgetSheet' : 'keptSheet', id);
    }
    await run();
    if (trouble != null) throw trouble!;
  }

  List<Rec> _rowsOf(Map<Tab, List<SheetRow>> sheet) => [
    for (final t in sheet.values) ...compare(const [], t).take,
  ];

  /// This person in a family list, or null if they are not in it.
  Rec? _memberIn(List<Rec> rows, String email) => rows
      .where(
        (r) =>
            r.tab == Tab.lists &&
            r.text('type') == 'Member' &&
            !r.removed &&
            r.text('email').toLowerCase() == email,
      )
      .firstOrNull;

  /// Null when the sheet can't be used, such as one with a tab taken out.
  Future<List<Rec>?> _tryRows(String id, Book b) async {
    try {
      return _rowsOf(await sheets.read(id, b));
    } on GoogleTrouble catch (e) {
      if (e.kind == Trouble.other || e.kind == Trouble.notShared) return null;
      rethrow;
    }
  }

  /// The family books this person already has in Google, the last used first.
  /// Only one: it can be opened without asking. None or more: the person says.
  Future<List<FoundFamily>> find(String email) async {
    sheets.email = email;
    final ids = await sheets.mine();
    final what = await Future.wait(ids.map(sheets.identify));
    final families = <String, Map<Book, List<String>>>{};
    for (final (i, w) in what.indexed) {
      if (w == null) continue;
      final books = families.putIfAbsent(w.family, () => {for (final b in Book.values) b: []});
      books[w.book]!.add(ids[i]);
    }
    final found = <FoundFamily>[];
    for (final MapEntry(key: id, value: books) in families.entries) {
      var kept = books[Book.kept]!;
      if (kept.length > 1) {
        // Making the sheets can stop half way and leave an empty one behind.
        final full = [
          for (final k in kept)
            if ((await _tryRows(k, Book.kept) ?? const []).isNotEmpty) k,
        ];
        if (full.isNotEmpty) kept = full;
      }
      if (kept.isEmpty) continue;
      for (final budget in books[Book.budget]!) {
        final rows = await _tryRows(budget, Book.budget);
        final me = rows == null ? null : _memberIn(rows, email);
        if (me == null) continue;
        found.addAll([for (final k in kept) FoundFamily(id, budget, k, rows!, me)]);
      }
    }
    return found..sort((a, b) => b.last.compareTo(a.last));
  }

  /// Puts [f] on this phone in place of what is there, and goes on with it.
  Future<void> open(String email, FoundFamily f) async {
    sheets.email = email;
    await family.clear();
    await family.take(f.rows);
    await family.set('email', email);
    await family.set('familyId', f.id);
    await family.set('budgetSheet', f.budget);
    await family.set('keptSheet', f.kept);
    await family.set('me', f.me.id);
    if (!family.me!.joined) await family.changeMember(family.me!, {'joined': 'yes'});
    await run();
  }

  /// Opens Google's picker, then checks that both chosen files belong to the
  /// same family and that the admin invited this person.
  Future<void> join(String email) async {
    sheets.email = email;
    final found = <Book, String>{}, families = <String>{};
    for (final id in await sheets.access.pickSheets(email)) {
      final what = await sheets.identify(id);
      if (what == null) continue;
      found[what.book] = id;
      families.add(what.family);
    }
    if (found.length < 2) {
      throw JoinTrouble(
        found.isEmpty
            ? 'Those are not the family\'s sheets. Choose "Family budget" and "Kept aside".'
            : 'Choose both sheets together: "Family budget" and "Kept aside".',
      );
    }
    if (families.length > 1) {
      throw JoinTrouble(
        'Those two sheets belong to different families. Choose two from the same family.',
      );
    }
    final budget = found[Book.budget]!;
    final rows = _rowsOf(await sheets.read(budget, Book.budget)), me = _memberIn(rows, email);
    if (me == null) {
      throw JoinTrouble('$email is not in the family list. Ask the admin to invite this address.');
    }
    await open(email, FoundFamily(families.single, budget, found[Book.kept]!, rows, me));
  }

  /// Shares both sheets first. The person is added only if that worked.
  Future<void> invite(String name, String role, String email) async {
    await _share(email);
    final gone = family.all(Tab.lists).where((r) => r.removed && r.text('email') == email);
    if (gone.isNotEmpty) {
      await family.changeMember(Member(gone.first), {
        'name': name.trim(),
        'role': role,
      }, removed: false);
    } else {
      await family.addMember(name, role, email: email);
    }
    await run();
  }

  Future<void> shareAgain(Member m) => _share(m.email);

  Future<void> _share(String email) async {
    sheets.email = family.setting('email');
    for (final b in Book.values) {
      await sheets.share(
        _id(b),
        email,
        'You are invited to our Family book. Install the Family book app and log in with this Google account.',
      );
    }
  }

  /// Their past entries stay in the totals.
  Future<void> removeMember(Member m) async {
    if (m.email.isNotEmpty && family.connected) {
      sheets.email = family.setting('email');
      for (final b in Book.values) {
        await sheets.unshare(_id(b), m.email);
      }
    }
    await family.changeMember(m, {'joined': ''}, removed: true);
    await run();
  }
}

class JoinTrouble implements Exception {
  JoinTrouble(this.say);
  final String say;
}
