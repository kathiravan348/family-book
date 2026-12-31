import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:family_book/family.dart';
import 'package:family_book/google.dart';
import 'package:family_book/money.dart';
import 'package:family_book/records.dart';
import 'package:family_book/store.dart';
import 'package:family_book/sync.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_google.dart';

class Phone {
  Phone(this.google, this.account, this.clock) {
    access = FakeAccess(google, account);
    family = Family(Store(NativeDatabase.memory()), now: () => clock());
    sync = Syncer(family, Sheets(access, google.client()));
  }
  final FakeGoogle google;
  final String account;
  final DateTime Function() clock;
  late final FakeAccess access;
  late final Family family;
  late final Syncer sync;

  Future<Entry> spend(int n, {String? from, String what = ''}) => family.addEntry(
    kind: 'Expense',
    amount: n,
    date: clock(),
    what: what,
    from: from ?? family.accounts.first.id,
    person: family.me!.id,
    month: monthKey(clock()),
    parts: [Part('groceries', n)],
  );
  int get used => family.use('2026-12').used;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late FakeGoogle google;
  late Phone ravi, priya;
  var now = DateTime(2026, 12, 18, 9);
  DateTime tick() => now = now.add(const Duration(seconds: 1));

  setUp(() async {
    now = DateTime(2026, 12, 18, 9);
    google = FakeGoogle();
    ravi = Phone(google, 'ravi@example.com', tick);
    priya = Phone(google, 'priya@example.com', tick);
    await ravi.family.load();
    await priya.family.load();
    await ravi.family.start('Ravi');
    await ravi.family.addAccount('Ravi\'s bank', AccountType.bank, ravi.family.me!.id, 100000);
    await ravi.family.setBudget('2026-12', 62000);
    final who = await ravi.sync.login();
    await ravi.sync.startSheets(who.email);
    await ravi.sync.invite('Priya', 'Adult', 'priya@example.com');
    await priya.sync.join((await priya.sync.login()).email);
    await ravi.sync.run();
  });
  tearDown(() async {
    await ravi.family.store.close();
    await priya.family.store.close();
  });

  void same() {
    for (final t in Tab.values) {
      List<String> of(Phone p) => [
        for (final r in p.family.all(t))
          '${r.id} ${r.at} ${r.removed} ${r.v['amount']} ${r.v['what']}',
      ]..sort();
      expect(of(ravi), of(priya), reason: t.title);
    }
    expect([ravi.used, ravi.family.unsent, priya.family.unsent], [priya.used, 0, 0]);
    expect(ravi.family.balances(), priya.family.balances());
  }

  test('starting and joining: both phones hold the same family', () {
    expect(ravi.sync.trouble, null);
    expect(priya.family.me!.name, 'Priya');
    expect(priya.family.members.map((m) => (m.name, m.joined)), [('Ravi', true), ('Priya', true)]);
    expect(ravi.family.members.last.joined, true);
    expect(priya.family.use('2026-12').left, 62000);
    same();
  });

  test('STEP 1 IS DONE WHEN: two phones show the same totals after offline entries', () async {
    google.online = false;
    await ravi.spend(1200, what: 'Dinner');
    await ravi.spend(1500, what: 'Petrol');
    await priya.spend(640, what: 'Vegetables');
    final e = await priya.spend(3050);
    await priya.family.changeEntry(e, {
      'amount': 3500,
      'split': writeParts(const [Part('groceries', 2300), Part('clothes', 1200)]),
    });
    await ravi.sync.run();
    await priya.sync.run();
    expect(
      [ravi.sync.trouble!.kind, ravi.family.unsent, ravi.used, priya.used],
      [Trouble.offline, 2, 2700, 4140],
    );
    google.online = true;
    await ravi.sync.run();
    await priya.sync.run();
    await ravi.sync.run();
    expect(ravi.used, 6840);
    expect(ravi.family.use('2026-12').left, 55160);
    same();
  });

  test('an answer lost on the way back does not add the entry twice', () async {
    await ravi.spend(640);
    google.loseNextAppendAnswer = true;
    await ravi.sync.run();
    expect(ravi.family.unsent, greaterThan(0));
    await ravi.sync.run();
    await priya.sync.run();
    expect(google.tab('Spending').length, 2);
    same();
  });

  test(
    'both change the same entry offline: the last change stays, both are in the history',
    () async {
      final grandpa = await ravi.family.addMember('Grandpa', 'Profile');
      final e = await ravi.family.addEntry(
        kind: 'Expense',
        amount: 1000,
        date: now,
        from: ravi.family.accounts.first.id,
        person: grandpa.id,
        month: '2026-12',
        parts: const [Part('health', 1000)],
      );
      await ravi.sync.run();
      await priya.sync.run();
      Future<void> change(Phone p, int n) =>
          p.family.changeEntry(Entry(p.family.find(Tab.spending, e.id)!), {
            'amount': n,
            'split': writeParts([Part('health', n)]),
          });
      await ravi.family.set('x', '');
      await change(ravi, 1100);
      await change(priya, 1250);
      await priya.sync.run();
      await ravi.sync.run();
      await priya.sync.run();
      expect(ravi.used, 1250);
      expect(priya.family.historyOf(e.id).map((h) => h.text('what')), [
        '₹1,000 to ₹1,100',
        '₹1,000 to ₹1,250',
      ]);
      same();
    },
  );

  test('a delete reaches the other phone and the row stays in the sheet, marked', () async {
    final e = await ravi.spend(900);
    await ravi.sync.run();
    await priya.sync.run();
    expect(priya.used, 900);
    await ravi.family.removeEntry(e);
    await ravi.sync.run();
    await priya.sync.run();
    expect(priya.used, 0);
    final status = Tab.spending.cols.indexWhere((c) => c.key == 'status');
    expect(google.tab('Spending')[1][status], 'Deleted');
    same();
  });

  test('income goes only to the Kept aside sheet', () async {
    await ravi.family.addEntry(
      kind: 'Income',
      amount: 72000,
      date: now,
      to: ravi.family.accounts.first.id,
      person: ravi.family.me!.id,
      month: '2026-12',
      parts: const [Part('salary', 72000)],
    );
    await ravi.sync.run();
    await priya.sync.run();
    final budget = google.files.values.firstWhere((f) => f.containsKey('Spending'));
    expect(budget.toString().contains('72000'), false);
    expect(google.tab('Income and moves')[1][1], 72000);
    expect(priya.family.balances().values.single, 172000);
    same();
  });

  test('the Report tab holds the budget totals and no balance or income', () async {
    await ravi.spend(640);
    await ravi.sync.run();
    final report = google.tab('Report');
    expect(report.take(5), [
      ['Report for', 'December 2026'],
      ['Budget', 62000],
      ['Used', 640],
      ['Left', 61360],
      ['Left for each day', 4382],
    ]);
    expect(report.toString().contains('100000'), false);
    expect(report.any((r) => r[0] == 'Groceries' && r[1] == 640), true);
  });

  test('someone types over an amount in the sheet: every phone follows the sheet', () async {
    await ravi.spend(640);
    await ravi.sync.run();
    google.tab('Spending')[1][1] = '₹700';
    await ravi.sync.run();
    await priya.sync.run();
    expect([ravi.used, priya.used], [700, 700]);
    expect(ravi.family.entries.single.parts, const [Part('groceries', 700)]);
  });

  test('a row that makes no sense is counted, not used, and stops nothing', () async {
    await ravi.spend(640);
    await ravi.sync.run();
    google.tab('Spending').add(['tomorrow', 'lots', 'typed by hand']);
    await priya.spend(100);
    await priya.sync.run();
    await ravi.sync.run();
    expect([ravi.used, ravi.sync.unreadable, ravi.sync.trouble], [740, 1, null]);
  });

  test('a row deleted by hand in the sheet is sent again, not lost', () async {
    await ravi.spend(640);
    await ravi.spend(60);
    await ravi.sync.run();
    google.tab('Spending').removeAt(1);
    await ravi.sync.run();
    await priya.sync.run();
    expect([google.tab('Spending').length, priya.used], [3, 700]);
    same();
  });

  test('an older version of the sheet restored in Google reaches every phone', () async {
    final e = await ravi.spend(640);
    await ravi.sync.run();
    final before = [
      for (final r in google.tab('Spending')) [...r],
    ];
    await ravi.family.changeEntry(e, {
      'amount': 6400,
      'split': writeParts(const [Part('groceries', 6400)]),
    });
    await ravi.sync.run();
    await priya.sync.run();
    expect(priya.used, 6400);
    google.tab('Spending')
      ..clear()
      ..addAll(before);
    await ravi.sync.run();
    await priya.sync.run();
    expect([ravi.used, priya.used], [640, 640]);
    same();
  });

  test('a row spoiled by hand is sent again in good order', () async {
    await ravi.spend(640);
    await ravi.sync.run();
    google.tab('Spending')[1][0] = 'some day';
    await ravi.sync.run();
    await priya.sync.run();
    await ravi.sync.run();
    expect(
      [ravi.used, priya.used, google.tab('Spending').length, ravi.sync.unreadable],
      [640, 640, 3, 1],
    );
  });

  test('the same row twice counts once, and the copy is marked deleted for good', () async {
    await ravi.spend(640);
    await ravi.sync.run();
    google.tab('Spending').add([...google.tab('Spending')[1]]);
    await ravi.sync.run();
    await priya.sync.run();
    await ravi.sync.run();
    expect([ravi.used, priya.used, google.tab('Spending').length], [640, 640, 3]);
    same();
    final before = google.calls.where((c) => c.contains('batchUpdate')).length;
    await ravi.sync.run();
    expect(google.calls.where((c) => c.contains('batchUpdate')).length, before);
  });

  test('typing during a sync is not lost', () async {
    await ravi.spend(100);
    final running = ravi.sync.run();
    await ravi.spend(200);
    await ravi.sync.run();
    await running;
    await priya.sync.run();
    expect(priya.used, 300);
    same();
  });

  test('an old login is renewed without asking', () async {
    google.expiredTokens = 1;
    await ravi.sync.run();
    expect([ravi.sync.trouble, ravi.access.forgotten], [null, 1]);
  });

  group('a book made with version 1.0.2', () {
    const old = [
      'groceries', 'eating', 'travel', 'school', 'health', 'clothes', 'bills', 'rent', 'home', //
      'fun', 'other', 'salary', 'pension', 'bonus', 'interest', 'rentin', 'otherin',
    ];

    /// Leaves in the sheet only what 1.0.2 wrote there.
    void goBack() {
      google.tab('Lists').removeWhere((r) => r[0] == 'Category' && !old.contains(r[5]));
      for (final r in google.tab('Lists').where((r) => r[0] == 'Category')) {
        r[6] = '2026-12-01T03:30:00.000Z';
        r[7] = ravi.family.setting('me');
        if (r.length > 9) r[9] = '';
      }
    }

    test('gets the new ones; entries, totals and own names stay', () async {
      await ravi.spend(640, what: 'Milk');
      await ravi.sync.run();
      goBack();
      google.tab('Lists').firstWhere((r) => r[5] == 'fun')[1] = 'Outings';
      google.tab('Lists').firstWhere((r) => r[5] == 'clothes')[4] = 'Deleted';
      final spending = google.tab('Spending').map((r) => r.join('|')).toList();
      await ravi.family.clear();
      final found = await ravi.sync.find('ravi@example.com');
      await ravi.sync.open('ravi@example.com', found.single);
      expect([ravi.sync.trouble, ravi.used, ravi.family.unsent], [null, 640, 0]);
      final names = [for (final c in ravi.family.categories(income: false)) c.name];
      expect(
        [names.length, names.contains('Outings'), names.contains('Fun and trips')],
        [20, true, false],
      );
      expect(names.contains('Clothes and gifts'), false);
      expect(ravi.family.categories(income: true).length, 14);
      expect(ravi.family.subCategories('groceries').length, 8);
      expect(google.tab('Spending').map((r) => r.join('|')).toList(), spending);
      final milk = google.tab('Lists').singleWhere((r) => r.length > 5 && r[5] == 'groceries.milk');
      expect([milk[1], milk[2], milk[9]], ['Milk and curd', 'Under Groceries', 'groceries']);
    });

    test('two phones that both add them end with one of each', () async {
      goBack();
      for (final p in [ravi, priya]) {
        // Both have the new version, and read the sheet before the other wrote.
        await p.family.load();
      }
      final sheet = google.tab('Lists');
      await ravi.sync.run();
      final once = sheet.length;
      sheet.addAll([
        for (final r in sheet.skip(1).where((r) => '${r[2]}'.startsWith('Under')).toList()) [...r],
      ]);
      await priya.sync.run();
      await ravi.sync.run();
      await priya.sync.run();
      expect(sheet.length, greaterThan(once));
      final live = [
        for (final r in sheet.skip(1))
          if (r[0] == 'Category' && r[4] != 'Deleted') r[5],
      ];
      expect(live.length, live.toSet().length);
      expect([ravi.sync.trouble, priya.sync.trouble], [null, null]);
      expect(ravi.family.subCategories('groceries').length, 8);
      same();
    });

    test('a new name wins over another phone that adds the usual one later', () async {
      final f = ravi.family;
      final pets = f.categories(income: false).firstWhere((c) => c.id == 'pets');
      expect(await f.renameCategory(pets, 'Our dog'), null);
      await ravi.sync.run();
      await priya.sync.run();
      expect(priya.family.category('pets'), 'Our dog');
      expect(priya.family.subCategories('pets').first.r.text('role'), 'Under Our dog');
      same();
    });
  });

  test('the report lists sub-categories within its 60 rows', () async {
    for (final c in ravi.family.categories(income: false)) {
      for (final s in ravi.family.subCategories(c.id)) {
        await ravi.family.addEntry(
          kind: 'Expense',
          amount: 10,
          date: now,
          from: ravi.family.accounts.first.id,
          person: ravi.family.me!.id,
          month: '2026-12',
          parts: [Part(s.id, 10)],
        );
      }
    }
    await ravi.spend(640);
    await ravi.family.addEntry(
      kind: 'Expense',
      amount: 500,
      date: now,
      from: ravi.family.accounts.first.id,
      person: ravi.family.me!.id,
      month: '2026-12',
      parts: const [Part('groceries.vegetables', 500)],
    );
    await ravi.sync.run();
    final report = google.tab('Report');
    expect(report.length, 60);
    expect(report.any((r) => r[0] == 'Groceries' && r[1] == 640 + 500 + 80), true);
    expect(report.any((r) => r[0] == 'Groceries: Vegetables' && r[1] == 510), true);
    expect(report.any((r) => r[0] == 'The smaller ones are in the app'), true);
    expect(google.tab('Spending').last[3], 'Groceries: Vegetables');
  });

  group('the Family book folder', () {
    List<Object?> where() => [for (final id in google.files.keys) google.about[id]!['parent']];
    List<Object?> othersMayShare() => [
      for (final id in google.files.keys) google.about[id]!['writersCanShare'],
    ];
    int changes() => google.calls.where((c) => c.startsWith('PATCH')).length;

    /// As version 1.0.3 left it: loose sheets, and no folder.
    void goBack() {
      for (final id in google.folders) {
        google.about.remove(id);
      }
      for (final id in google.files.keys) {
        google.about[id]!
          ..['parent'] = 'drive of ravi@example.com'
          ..['writersCanShare'] = true
          ..remove('appProperties');
      }
    }

    Future<void> updated(Phone p) => p.family.set('folder', '');

    test('a new family starts with it: only the sheets are shared, not the folder', () async {
      final folder = google.folders.single;
      expect(google.about[folder]!['name'], 'Family book');
      expect(where(), [folder, folder]);
      expect(othersMayShare(), [false, false]);
      expect(google.sharedWith[folder], {'ravi@example.com'});
      for (final id in google.files.keys) {
        expect(google.sharedWith[id], {'ravi@example.com', 'priya@example.com'});
      }
      expect([ravi.family.hasFolder, priya.family.hasFolder], [true, false]);
      // Done for good: the next times ask nothing about it.
      final before = google.calls.length;
      await ravi.sync.run();
      expect(google.calls.skip(before).where((c) => c.contains('/drive/')), isEmpty);
    });

    test('an older book is moved by its owner only, and everyone goes on', () async {
      goBack();
      await updated(ravi);
      await updated(priya);
      await priya.spend(640);
      await priya.sync.run();
      expect([google.folders.length, priya.sync.trouble], [0, null]);
      await ravi.spend(100);
      await ravi.sync.run();
      expect(where().toSet(), {google.folders.single});
      expect(othersMayShare(), [false, false]);
      await priya.sync.run();
      expect(ravi.used, 740);
      same();
      // The owner can still invite and remove; nobody else can share.
      await ravi.sync.invite('Anu', 'Child', 'anu@example.com');
      await expectLater(
        priya.sync.sheets.share(google.files.keys.first, 'x@example.com', ''),
        throwsA(isA<GoogleTrouble>()),
      );
      await ravi.sync.removeMember(ravi.family.members.last);
      expect(google.sharedWith[google.files.keys.first]!.length, 2);
    });

    test('a stop half way goes on with the same folder, and no entry waits for it', () async {
      goBack();
      await updated(ravi);
      google
        ..refuseMoves = 1
        ..refusal = 503;
      await ravi.spend(640);
      await ravi.sync.run();
      expect([ravi.sync.trouble, ravi.family.unsent, ravi.family.hasFolder], [null, 0, false]);
      expect(where().toSet().length, 2);
      await ravi.sync.run();
      expect(where().toSet(), {google.folders.single});
      expect(ravi.family.hasFolder, true);
    });

    test('if Google refuses, the app goes on and tries again the next day', () async {
      goBack();
      await updated(ravi);
      google
        ..refuseMoves = 2
        ..refusal = 403;
      await ravi.sync.run();
      expect(ravi.sync.trouble, null);
      final before = changes();
      await ravi.sync.run();
      expect([changes(), ravi.family.hasFolder], [before, false]);
      now = now.add(const Duration(days: 1));
      await ravi.sync.run();
      expect(ravi.family.hasFolder, true);
      expect(where().toSet(), {google.folders.single});
    });

    test('a sheet its owner moves later stays there, also after a new login', () async {
      final id = google.files.keys.first;
      google.about[id]!['parent'] = 'my own folder';
      await ravi.family.clear();
      final found = await ravi.sync.find((await ravi.sync.login()).email);
      final before = changes();
      await ravi.sync.open(ravi.account, found.single);
      expect(google.about[id]!['parent'], 'my own folder');
      expect([changes(), google.folders.length, ravi.family.hasFolder], [before, 1, true]);
    });

    test('an entry typed while the folder is made is sent in the same go', () async {
      goBack();
      await updated(ravi);
      google.duringFolder = () async {
        await ravi.spend(75);
        await ravi.sync.run();
      };
      await ravi.sync.run();
      expect([ravi.family.unsent, ravi.family.hasFolder], [0, true]);
      expect(google.tab('Spending').length, 2);
    });
  });

  group('logging in again', () {
    Future<List<FoundFamily>> again(Phone p) async {
      await p.sync.rest();
      await p.family.clear();
      return p.sync.find((await p.sync.login()).email);
    }

    test('the admin and a member each find their one book, with everything in it', () async {
      await ravi.spend(640, what: 'Milk');
      await ravi.sync.run();
      await priya.sync.run();
      for (final p in [ravi, priya]) {
        final found = await again(p);
        expect(
          [found.length, found.single.people.join(), found.single.expenses],
          [1, 'RaviPriya', 1],
        );
        await p.sync.open(p.account, found.single);
        expect([p.sync.trouble, p.used, p.family.accounts.length], [null, 640, 1]);
      }
      expect([ravi.family.me!.name, priya.family.me!.name], ['Ravi', 'Priya']);
      expect([ravi.family.me!.isAdmin, priya.family.me!.isAdmin], [true, false]);
      expect(google.files.length, 2);
      same();
    });

    test('someone invited who never chose the sheets finds nothing, and can still join', () async {
      await ravi.sync.invite('Anu', 'Child', 'anu@example.com');
      final anu = Phone(google, 'anu@example.com', tick);
      await anu.family.load();
      expect(await again(anu), isEmpty);
      await anu.sync.join('anu@example.com');
      expect(anu.family.me!.name, 'Anu');
      expect((await again(anu)).length, 1);
      await anu.family.store.close();
    });

    test('sheets in the bin, or a removed member, are not found', () async {
      await ravi.sync.removeMember(ravi.family.members.firstWhere((m) => m.name == 'Priya'));
      expect(await again(priya), isEmpty);
      google.trashed.add(google.files.keys.first);
      expect(await again(ravi), isEmpty);
    });

    test('an empty sheet left by a start that stopped half way is not a second book', () async {
      await ravi.spend(640);
      await ravi.sync.run();
      final id = ravi.family.setting('familyId');
      await ravi.sync.sheets.create(Book.budget, id);
      await ravi.sync.sheets.create(Book.kept, id);
      final found = await again(ravi);
      expect([found.length, found.single.expenses], [1, 1]);
      await ravi.sync.open(ravi.account, found.single);
      expect([ravi.used, ravi.family.accounts.length], [640, 1]);
    });

    test('two books are both shown, the last used first', () async {
      final other = Phone(google, 'ravi@example.com', tick);
      await other.family.load();
      await other.family.start('Ravi');
      await other.sync.startSheets('ravi@example.com');
      final found = await again(ravi);
      expect([for (final f in found) f.people.join()], ['Ravi', 'RaviPriya']);
      await other.family.store.close();
    });

    test('a book with a tab taken out is left alone and stops nothing', () async {
      google.files.values.first.remove('History');
      expect(await again(ravi), isEmpty);
    });
  });

  test('someone who was not invited can\'t join, and keeps nothing', () async {
    final x = Phone(google, 'x@example.com', tick);
    await x.family.load();
    x.access.picks = google.files.keys.toList();
    await expectLater(x.sync.join((await x.sync.login()).email), throwsA(isA<JoinTrouble>()));
    for (final p in google.sharedWith.values) {
      p.add('x@example.com');
    }
    await expectLater(x.sync.join('x@example.com'), throwsA(isA<JoinTrouble>()));
    expect([x.family.connected, x.family.started, x.family.entries.length], [false, false, 0]);
    await x.family.store.close();
  });

  test('joining with one sheet, or some other file, explains what to do', () async {
    final p = Phone(google, 'priya@example.com', tick);
    await p.family.load();
    p.access.picks = [google.files.keys.first];
    await expectLater(
      p.sync.join('priya@example.com'),
      throwsA(isA<JoinTrouble>().having((e) => e.say, 'say', contains('both'))),
    );
    p.access.picks = [];
    await expectLater(p.sync.join('priya@example.com'), throwsA(isA<JoinTrouble>()));
    await p.family.store.close();
  });

  test('a removed person loses the sheets; their entries stay in the total', () async {
    await priya.spend(640);
    await priya.sync.run();
    await ravi.sync.run();
    await ravi.sync.removeMember(ravi.family.members.last);
    expect(google.sharedWith.values.expand((s) => s).toSet(), {'ravi@example.com'});
    expect([ravi.used, ravi.family.members.length], [640, 1]);
    expect(ravi.family.person(ravi.family.entries.single.person), 'Priya');
    await priya.sync.run();
    expect(priya.sync.trouble!.kind, Trouble.notShared);
  });

  test('making the sheets again after a stop does not make a third one', () async {
    final p = Phone(google, 'new@example.com', tick);
    await p.family.load();
    await p.family.start('New');
    final before = google.files.length;
    final id = await p.sync.sheets.create(Book.budget, 'f');
    await p.family.set('familyId', 'f');
    await p.family.set('budgetSheet', id);
    await p.sync.startSheets('new@example.com');
    expect(google.files.length, before + 2);
    await p.family.store.close();
  });
}
