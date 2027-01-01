/// Expenses told to Gemini, from the line in Google Tasks to the family book.
library;

import 'package:family_book/gemini.dart';
import 'package:family_book/google.dart';
import 'package:family_book/money.dart';
import 'package:family_book/records.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Tab;

import 'fake_google.dart';
import 'home_family.dart';
import 'screens_test.dart' show tap, keys;

const veg = 'FB | Expense | 640 | Groceries: Vegetables | Cash | 2026-12-17 | from the market';

Map<String, Object?> task(String id, String title, {String notes = '', bool done = false}) => {
  'id': id,
  'title': title,
  if (notes.isNotEmpty) 'notes': notes,
  'status': done ? 'completed' : 'needsAction',
};

void main() {
  setUpAll(loadFonts);

  group('reading a line', () {
    late TestPhone p;
    setUp(() async {
      p = TestPhone();
      await p.samples();
    });
    tearDown(() => p.family.store.close());

    Draft read(String line) => understand(p.family, Spoken.inTask(task('t', line)).single);
    String acc(String id) => p.family.account(id);

    test('exactly as the rules say', () {
      final d = read(veg);
      expect(d.missing, isEmpty);
      expect(d.remark, '');
      expect(
        [d.id, d.kind, d.amount, d.category, acc(d.from), dayKey(d.date!), d.what],
        ['task-t', 'Expense', 640, 'groceries.vegetables', 'Cash', '2026-12-17', 'from the market'],
      );
    });

    test('"for Meena" in the note is for her, if she is someone outside the book', () async {
      final meena = await p.family.addOutsider('Meena', p.family.me!.id);
      String who(String note) =>
          read('FB | Expense | 640 | Money given | Cash | 2026-12-17 | $note').forWhom;
      expect(who('for Meena'), meena);
      expect(who('Given to meena, for the doctor'), meena);
      expect(who('from Meena\'s shop'), everyone);
      expect(who('Meena came home'), everyone);
      expect(who('for Meenakshi'), everyone);
      expect(who('for Meena and for Suresh'), everyone);
      expect(who('for Priya'), everyone);
    });

    test('small differences in writing do not matter', () {
      for (final line in [
        'fb|expense|₹640|groceries : vegetables|cash|2026-12-17|from the market',
        '- FB | Expense | Rs. 640.00 | GROCERIES:  Vegetables | CASH | 2026-12-17 | from the market',
        r'FB \| Expense \| 640/- \| Vegetables \| paid in cash \| 2026-12-17 \| from the market',
        '**FB | Expense | Rs640 | Groceries > Vegetables | Cash | 2026-12-17 | from  the market',
      ]) {
        final d = read(line);
        expect(d.missing, isEmpty, reason: line);
        expect(
          [d.amount, d.category, acc(d.from), d.what],
          [
            '640',
            'groceries.vegetables',
            'Cash',
            'from the market',
          ].indexed.map((x) => x.$1 == 0 ? int.parse(x.$2) : x.$2),
          reason: line,
        );
      }
      expect(read('FB | Expense | 1,27,050 | School: Fees | Cash | 2026-12-17').amount, 127050);
      expect(read('FB | Expense | 99.50 | School | Cash | 2026-12-17').amount, 100);
    });

    test('ways to pay: only when one account can be meant', () {
      String from(String how) => acc(read('FB | Expense | 5 | School | $how | 2026-12-17').from);
      expect(from('UPI'), 'Ravi\'s bank');
      expect(from('GPay'), 'Ravi\'s bank');
      expect(from('debit card'), 'Ravi\'s bank');
      expect(from('card'), 'Credit card');
      expect(from('credit card of the bank'), 'Credit card');
      expect(from('Priya’s bank'), 'Priya\'s bank');
      // Not a way to pay, unknown, or an account that can't pay.
      for (final how in ['', 'Paytmy', 'gold', 'House', 'Suresh', 'Fixed deposit']) {
        final d = read('FB | Expense | 5 | School | $how | 2026-12-17');
        expect([d.from, d.missing.length], ['', 1], reason: how);
      }
    });

    test('two own banks: it asks which one', () async {
      await p.family.addAccount('Second bank', AccountType.bank, p.family.me!.id, 0);
      final d = read('FB | Expense | 5 | School | UPI | 2026-12-17');
      expect([d.from, d.missing.single], ['', 'More than one account can be “UPI”.']);
      expect(acc(read('FB | Expense | 5 | School | Second bank | 2026-12-17').from), 'Second bank');
    });

    test('what the app does not know is never guessed', () {
      Draft d = read('FB | Expense | 800 | Gifts for Anu | Cash | 2026-12-17');
      expect(
        [d.category, d.missing.single],
        [
          '', '“Gifts for Anu” is not in your list of categories.', //
        ],
      );
      // An income category is not for spending.
      expect(read('FB | Expense | 800 | Salary | Cash | 2026-12-17').category, '');
      d = read('FB | Expense | 800 | Food: Vegetables | Cash | 2026-12-17');
      expect([d.category, d.missing.length], ['', 1]);
      // The category is right and the sub-category is not: it says so.
      d = read('FB | Expense | 800 | Groceries: Mushrooms | Cash | 2026-12-17');
      expect([d.category, d.missing, d.remark.isEmpty], ['groceries', isEmpty, false]);
    });

    test('a removed category can\'t come back this way', () async {
      final f = p.family;
      await f.removeCategory(f.subCategories('groceries').firstWhere((c) => c.name == 'Fruit'));
      final d = read('FB | Expense | 5 | Groceries: Fruit | Cash | 2026-12-17');
      expect([d.category, d.remark.isEmpty], ['groceries', false]);
      expect(read('FB | Expense | 5 | Fruit | Cash | 2026-12-17').category, '');
    });

    test('strange amounts and dates are not used', () {
      for (final n in [
        '',
        '0',
        '-640',
        'six hundred',
        '1.5k',
        '0x10',
        '1e5',
        '99999999999',
        '640 or 460',
        '1.200', //
      ]) {
        final d = read('FB | Expense | $n | School | Cash | 2026-12-17');
        expect([d.amount, d.missing.length], [0, 1], reason: n);
      }
      for (final day in ['', 'today', '17-12-2026', '2026-02-31', '2062-12-17', '1926-12-17']) {
        final d = read('FB | Expense | 5 | School | Cash | $day');
        expect([d.date, d.missing.length], [null, 1], reason: day);
      }
    });

    test('income, transfers and lines in another form are never ready', () {
      for (final line in [
        'FB | Income | 72000 | Salary | Cash | 2026-12-17',
        'FB | Transfer | 500 | Cash | Bank | 2026-12-17',
        'FB | 640 | Groceries',
        'FB | Expense',
        'FB |',
      ]) {
        expect(read(line).missing, isNotEmpty, reason: line);
      }
    });

    test('other tasks are passed over; a line in the notes is found once', () {
      List<String> lines(Map<String, Object?> t) => [
        for (final s in Spoken.inTask(t)) '${s.id} ${s.line}',
      ];
      for (final t in [
        'Call the bank', 'FB', 'FBI | film', 'Ask about FB | Expense | 5', '', //
      ]) {
        expect(lines(task('a', t)), isEmpty, reason: t);
      }
      expect(lines(task('a', 'New expense', notes: 'Today:\nFB | Expense | 5')), [
        'task-a Expense | 5',
      ]);
      expect(lines(task('a', 'FB | Expense | 5', notes: 'FB | Expense | 5\nFB | Expense | 7')), [
        'task-a Expense | 5',
        'task-a-2 Expense | 7',
      ]);
    });

    test('a very long note is cut to what the app allows', () {
      expect(read('$veg ${'word ' * 90}').what.length, lessThanOrEqualTo(60));
    });
  });

  group('between Google Tasks and the book', () {
    late FakeGoogle google;
    late TestPhone ravi;
    late List<Map<String, Object?>> mine;

    setUp(() async {
      google = FakeGoogle();
      ravi = TestPhone(google: google);
      await ravi.samples();
      await ravi.sync.startSheets('ravi@example.com');
      mine = [task('veg', veg), task('own', 'Call the bank')];
      google.tasks['ravi@example.com'] = {'My Tasks': mine, 'Home list': []};
    });
    tearDown(() => ravi.family.store.close());

    Iterable<String> taskCalls() => google.calls.where((c) => c.contains('/tasks/'));

    Future<Entry> save(TestPhone p, Spoken s) {
      final d = understand(p.family, s);
      return p.family.addEntry(
        id: d.id,
        kind: d.kind,
        amount: d.amount,
        date: d.date!,
        what: d.what,
        from: d.from, //
        person: p.family.me!.id,
        month: monthKey(d.date!),
        parts: [Part(d.category, d.amount)],
      );
    }

    test('off until someone turns it on: nothing is asked and nothing is read', () async {
      await ravi.sync.run(mayAsk: true);
      expect(taskCalls(), isEmpty);
      expect([ravi.access.askedTasks, ravi.sync.waiting.length], [0, 0]);
    });

    test('it only reads, finds every list, and does not add anything by itself', () async {
      google.tasks['ravi@example.com']!['Home list']!.add(
        task('bus', 'FB | Expense | 40 | Fuel and travel: Bus and train | Cash | 2026-12-18'),
      );
      final used = ravi.family.use('2026-12').used;
      await ravi.sync.startListening();
      expect([for (final s in ravi.sync.waiting) s.id], ['task-veg', 'task-bus']);
      expect(taskCalls().every((c) => c.startsWith('GET ')), true);
      await ravi.sync.run();
      expect(ravi.family.use('2026-12').used, used);
      expect(google.tab('Spending').where((r) => r.contains(640)).length, 1); // Priya's own
      // Nor is any task of theirs kept on the phone or in the sheets.
      final kept = '${await ravi.family.store.allSettings()} ${google.files}';
      expect([kept.contains('Call the bank'), kept.contains('from the market')], [false, false]);
    });

    test('more than a hundred tasks: all pages are read', () async {
      mine.insertAll(0, [for (var i = 0; i < 250; i++) task('x$i', 'Task $i')]);
      await ravi.sync.startListening();
      expect(ravi.sync.waiting.single.id, 'task-veg');
    });

    test('saved once: not again after a sync, a new login, or a delete', () async {
      await ravi.sync.startListening();
      final e = await save(ravi, ravi.sync.waiting.single);
      expect(ravi.sync.waiting, isEmpty);
      await ravi.sync.run();
      expect(ravi.sync.waiting, isEmpty);
      expect(google.tab('Spending').where((r) => r.contains('task-veg')).length, 1);

      final again = TestPhone(google: google);
      again.access.tasksAllowed = true;
      await again.family.load();
      await again.sync.open('ravi@example.com', (await again.sync.find('ravi@example.com')).single);
      expect(again.sync.listens, false); // each phone turns it on itself
      await again.sync.startListening();
      expect(again.sync.waiting, isEmpty);

      await ravi.family.removeEntry(e);
      expect(ravi.sync.waiting, isEmpty);
      await ravi.sync.run();
      await again.sync.run();
      expect(again.sync.waiting, isEmpty);
      await again.family.store.close();
    });

    test('two phones that both save it end with one entry', () async {
      final other = TestPhone(google: google);
      other.access.tasksAllowed = true;
      await other.family.load();
      await other.sync.open('ravi@example.com', (await other.sync.find('ravi@example.com')).single);
      await ravi.sync.startListening();
      await other.sync.startListening();
      final used = ravi.family.use('2026-12').used;
      await save(ravi, ravi.sync.waiting.single);
      other.later();
      await save(other, other.sync.waiting.single);
      for (final p in [ravi, other, ravi, other]) {
        await p.sync.run();
      }
      for (final p in [ravi, other]) {
        expect(p.family.use('2026-12').used, used + 640);
        expect(p.family.entries.where((e) => e.id == 'task-veg').length, 1);
      }
      expect(google.tab('Spending').where((r) => r.contains('task-veg')).length, 1);
      await other.family.store.close();
    });

    test('refused: it stays away, can be undone, and is forgotten when ticked off', () async {
      await ravi.sync.startListening();
      await ravi.sync.dontAdd('task-veg');
      await ravi.sync.run();
      expect(ravi.sync.waiting, isEmpty);
      await ravi.sync.askAgain('task-veg');
      expect(ravi.sync.waiting.length, 1);
      await ravi.sync.dontAdd('task-veg');
      mine.first['status'] = 'completed';
      await ravi.sync.run();
      expect(ravi.family.setting('geminiNo'), '');
      expect(ravi.sync.waiting, isEmpty);
    });

    test('ticked off in Google Tasks before the app saw it: it is not shown', () async {
      mine.first['status'] = 'completed';
      await ravi.sync.startListening();
      expect(ravi.sync.waiting, isEmpty);
    });

    test('the person says no, or the admin has not turned on Google Tasks: it stays off', () async {
      ravi.access.sayYes = false;
      await expectLater(
        ravi.sync.startListening(),
        throwsA(isA<GoogleTrouble>().having((e) => e.kind, 'kind', Trouble.cancelled)),
      );
      ravi.access.sayYes = true;
      google.tasksOn = false;
      await expectLater(
        ravi.sync.startListening(),
        throwsA(isA<GoogleTrouble>().having((e) => e.kind, 'kind', Trouble.tasksOff)),
      );
      expect(ravi.sync.listens, false);
      await ravi.sync.run();
      expect([ravi.sync.trouble, ravi.sync.tasksTrouble], [null, null]);
    });

    test('permission taken back later: the sheets go on, and it can be given again', () async {
      await ravi.sync.startListening();
      ravi.access.tasksAllowed = false;
      ravi.later();
      await ravi.spend('Ravi', 18, 77, 'other', 'Typed by hand', 'Cash');
      await ravi.sync.run();
      expect(ravi.sync.tasksTrouble!.kind, Trouble.tasksNo);
      expect([ravi.sync.trouble, ravi.family.unsent], [null, 0]);
      await ravi.sync.run(mayAsk: true);
      expect([ravi.sync.tasksTrouble, ravi.sync.waiting.length], [null, 1]);
    });

    test('an entry typed while the tasks are read is sent in the same go', () async {
      await ravi.sync.startListening();
      google.duringTasks = () async {
        google.duringTasks = null;
        ravi.later();
        await ravi.spend('Ravi', 18, 78, 'other', 'Meanwhile', 'Cash');
        await ravi.sync.run(); // what the app does after typing
      };
      await ravi.sync.run();
      expect(ravi.family.unsent, 0);
      expect(google.tab('Spending').where((r) => r.contains('Meanwhile')).length, 1);
    });

    test('an old login is renewed for tasks too', () async {
      await ravi.sync.startListening();
      google.expiredTokens = 1;
      await ravi.sync.sheets.spoken();
      expect(ravi.access.forgotten, 1);
    });

    test('turning it off, or logging out, takes the list away', () async {
      await ravi.sync.startListening();
      await ravi.sync.stopListening();
      expect(ravi.sync.waiting, isEmpty);
      final before = taskCalls().length;
      await ravi.sync.run();
      expect(taskCalls().length, before);
      await ravi.sync.startListening();
      await ravi.family.clear();
      expect([ravi.sync.waiting.length, ravi.sync.listens], [0, false]);
    });

    test('another member sees only their own', () async {
      final priya = TestPhone(google: google, account: 'priya@example.com');
      final f = ravi.family;
      await ravi.sync.invite('Priya', 'Adult', 'priya@example.com');
      expect(f.members.where((m) => m.name == 'Priya'), isNotEmpty);
      await priya.family.load();
      await priya.sync.join('priya@example.com');
      expect(taskCalls(), isEmpty);
      await ravi.sync.startListening();
      await priya.sync.startListening();
      expect([ravi.sync.waiting.length, priya.sync.waiting.length], [1, 0]);
      await priya.family.store.close();
    });
  });

  group('the page', () {
    late FakeGoogle google;
    late TestPhone p;
    late List<Map<String, Object?>> mine;

    Future<void> begin(WidgetTester t, List<Map<String, Object?>> tasks, {bool on = true}) async {
      google = FakeGoogle();
      p = TestPhone(google: google);
      await p.samples();
      await p.sync.startSheets('ravi@example.com');
      mine = tasks;
      google.tasks['ravi@example.com'] = {'My Tasks': mine};
      if (on) await p.sync.startListening();
      await p.show(t);
    }

    testWidgets('turning it on from the Family page, then saving', (t) async {
      await begin(t, [task('veg', veg)], on: false);
      expect(find.textContaining('for your OK'), findsNothing);
      await tap(t, 'Family');
      await tap(t, 'Entries from Gemini');
      expect(find.textContaining('can\'t change any'), findsOneWidget);
      await tap(t, 'No');
      expect(p.access.askedTasks, 0);
      await tap(t, 'Entries from Gemini');
      await tap(t, 'Go on');
      expect(p.access.askedTasks, 1);
      expect(find.text('Waiting for your OK'), findsOneWidget);
      expect(find.text('from the market'), findsOneWidget);
      expect(find.text('Groceries: Vegetables. Cash. Yesterday, 17 December'), findsOneWidget);
      expect(p.family.use('2026-12').used, 53740);
      await tap(t, 'Save');
      expect(p.family.use('2026-12').used, 54380);
      expect(find.textContaining('₹7,620 left in the December budget'), findsOneWidget);
      expect(find.text('Save'), findsNothing);
      final e = p.family.entries.firstWhere((e) => e.id == 'task-veg');
      expect(
        [e.what, p.family.account(e.from), p.family.person(e.person), e.forWhom],
        ['from the market', 'Cash', 'Ravi', everyone],
      );
      await tap(t, find.byType(BackButton));
      await tap(t, 'Home');
      expect(find.textContaining('for your OK'), findsNothing);
      await p.close(t);
    });

    testWidgets('Home says how many wait, without an amount', (t) async {
      await begin(t, [
        task('veg', veg),
        task('gift', 'FB | Expense | 813 | Presents | Cash | 2026-12-18 | birthday'),
      ]);
      expect(find.text('2 entries wait for your OK'), findsOneWidget);
      expect(shownText(t).contains('813'), false);
      await tap(t, '2 entries wait for your OK');
      await tap(t, 'Don\'t add');
      expect(find.text('from the market'), findsNothing);
      await tap(t, 'Undo');
      expect(find.text('from the market'), findsOneWidget);
      await tap(t, 'Don\'t add');
      await tap(t, find.byType(BackButton));
      expect(find.text('1 entry waits for your OK'), findsOneWidget);
      expect(p.family.use('2026-12').used, 53740);
      await p.close(t);
    });

    testWidgets('an unknown category must be chosen first', (t) async {
      await begin(t, [
        task('gift', 'FB | Expense | 813 | Presents | Cash | 2026-12-17 | birthday'),
      ]);
      await tap(t, '1 entry waits for your OK');
      expect(find.text('“Presents” is not in your list of categories.'), findsOneWidget);
      expect(find.text('Save'), findsNothing);
      await tap(t, 'Complete it');
      expect(find.text('₹813'), findsOneWidget);
      expect(find.text('Yesterday, 17 December'), findsOneWidget);
      await tap(t, 'Save');
      expect(find.text('Choose a category.'), findsOneWidget);
      await tap(t, 'Category');
      await tap(t, 'Clothes and gifts');
      await tap(t, 'Gifts');
      await tap(t, 'Save');
      expect(find.textContaining('Saved: ₹813, birthday.'), findsOneWidget);
      final e = p.family.entries.firstWhere((e) => e.id == 'task-gift');
      expect(e.parts, const [Part('clothes.gifts', 813)]);
      expect(p.sync.waiting, isEmpty);
      await p.close(t);
    });

    testWidgets('changing the amount before saving', (t) async {
      await begin(t, [task('veg', veg)]);
      await tap(t, '1 entry waits for your OK');
      await tap(t, 'Change');
      expect(find.text('Check the entry'), findsOneWidget);
      await tap(t, find.byType(BackButton));
      expect(p.sync.waiting.length, 1);
      await tap(t, 'Change');
      await keys(t, '5');
      await tap(t, 'Save');
      expect(p.family.entries.firstWhere((e) => e.id == 'task-veg').amount, 6405);
      expect(find.textContaining('₹1,855 left'), findsOneWidget);
      await p.close(t);
    });

    testWidgets('the same amount on the same day: it asks if it is the same one', (t) async {
      await begin(t, [
        task('a', 'FB | Expense | 640 | Groceries: Vegetables | Cash | 2026-12-18'),
        task('b', veg),
        task('c', veg),
      ]);
      // Typed on Priya's own phone, not by Ravi for her.
      final f = p.family, hers = f.entries.firstWhere((e) => e.amount == 640).r;
      final priya = f.members.firstWhere((m) => m.name == 'Priya').id;
      await f.take([
        hers.change({'typed': priya}, now: hers.at, by: priya),
      ]);
      await tap(t, '3 entries wait for your OK');
      expect(find.textContaining('Priya already added ₹640'), findsOneWidget);
      expect(find.text('Save anyway'), findsOneWidget);
      await tap(t, 'Save');
      expect(find.textContaining('You already added ₹640'), findsOneWidget);
      expect(find.text('Save anyway'), findsNWidgets(2));
      await p.close(t);
    });

    testWidgets('income stays hidden here too', (t) async {
      await begin(t, [
        task('i', 'FB | Income | 72345 | Salary | Ravi\'s bank | 2026-12-17 | extra'),
      ]);
      await tap(t, '1 entry waits for your OK');
      expect(shownText(t).contains('72,345'), false);
      expect(find.text('Gemini can add only expenses.'), findsOneWidget);
      await tap(t, 'Complete it');
      await tap(t, 'Save');
      final e = p.family.entries.firstWhere((e) => e.id == 'task-i');
      expect([e.kind, e.amount, e.parts.single.category], ['Income', 72345, 'salary']);
      expect(shownText(t).contains('72,345'), false);
      expect(p.sync.waiting, isEmpty);
      await p.close(t);
    });

    testWidgets('permission taken back: Home says so, and Look again asks Google', (t) async {
      await begin(t, [task('veg', veg)]);
      p.access.tasksAllowed = false;
      mine.clear();
      await p.sync.stopListening();
      await p.family.set('gemini', 'on');
      await p.sync.run();
      await t.pumpAndSettle();
      await tap(t, 'Entries from Gemini can\'t be read');
      expect(find.textContaining('did not let the app look'), findsOneWidget);
      mine.add(task('veg', veg));
      await tap(t, 'Look again');
      expect(p.access.askedTasks, 2);
      expect(find.text('from the market'), findsOneWidget);
      await p.close(t);
    });

    testWidgets('Google Tasks not set up yet: it says where to look, and stays off', (t) async {
      await begin(t, [], on: false);
      google.tasksOn = false;
      await tap(t, 'Family');
      await tap(t, 'Entries from Gemini');
      await tap(t, 'Go on');
      expect(find.textContaining('Part 4 of the setup guide'), findsOneWidget);
      await tap(t, 'OK');
      expect(p.sync.listens, false);
      await p.close(t);
    });

    testWidgets('nothing waiting', (t) async {
      await begin(t, []);
      await tap(t, 'Family');
      await tap(t, 'Waiting for your OK');
      expect(find.text('Nothing is waiting'), findsNWidgets(1));
      await p.close(t);
    });
  });
}
