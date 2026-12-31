/// The sample family from the plan, on a pretend phone.
library;

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:family_book/app.dart';
import 'package:family_book/family.dart';
import 'package:family_book/google.dart';
import 'package:family_book/lock.dart';
import 'package:family_book/records.dart';
import 'package:family_book/store.dart';
import 'package:family_book/sync.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Tab;

import 'fake_google.dart';

class FakeOwner implements Owner {
  bool has = true, yes = true;
  int asked = 0;
  @override
  Future<bool> canAsk() async => has;
  @override
  Future<bool> ask(String why) async {
    asked++;
    return yes;
  }
}

Future<void> loadFonts() async {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final anek = FontLoader('Anek');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    anek.addFont(rootBundle.load('assets/fonts/AnekLatin-$w.ttf'));
  }
  await anek.load();
  final root = Platform.environment['FLUTTER_ROOT']!;
  final icons = File('$root/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
  await (FontLoader(
    'MaterialIcons',
  )..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())))).load();
}

class TestPhone {
  TestPhone({FakeGoogle? google, String account = 'ravi@example.com'})
    : google = google ?? FakeGoogle() {
    family = Family(Store(NativeDatabase.memory()), now: () => now);
    access = FakeAccess(this.google, account);
    sync = Syncer(family, Sheets(access, this.google.client()));
  }
  DateTime now = DateTime(2026, 12, 18, 9);
  final FakeGoogle google;
  late final Family family;
  late final FakeAccess access;
  late final Syncer sync;
  late final Lock lock;
  final owner = FakeOwner();

  Future<void> show(WidgetTester t, {Size size = const Size(390, 844), double text = 1}) async {
    lock = Lock(family, owner, now: () => now);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(() async {
      t.view.reset();
      t.platformDispatcher.clearTextScaleFactorTestValue();
    });
    await t.pumpWidget(FamilyBook(key: ObjectKey(this), family: family, sync: sync, lock: lock));
    await t.pumpAndSettle();
  }

  /// One minute passes, so that the next entry is newer than the last.
  void later() => now = now.add(const Duration(minutes: 1));

  /// Takes the app away, so that nothing keeps running after the test.
  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
    await t.runAsync(family.store.close);
  }

  Future<Entry> spend(
    String who,
    int day,
    int n,
    String cat,
    String what,
    String from, {
    List<Part>? parts,
    String? forWhom,
  }) {
    String id(Iterable<Rec> l, String name) => l.firstWhere((r) => r.text('name') == name).id;
    return family.addEntry(
      kind: 'Expense',
      amount: n,
      date: DateTime(2026, 12, day),
      what: what,
      from: id(family.all(Tab.accounts), from),
      person: id(family.all(Tab.lists), who),
      forWhom: forWhom == null ? everyone : id(family.all(Tab.lists), forWhom),
      month: '2026-12',
      parts: parts ?? [Part(cat, n)],
    );
  }

  /// 53,740 used of 62,000: exactly the numbers on the plan's Home screen.
  Future<void> samples() async {
    final f = family;
    now = DateTime(2026, 12, 1, 8);
    await f.load();
    await f.start('Ravi');
    final priya = await f.addMember('Priya', 'Adult', email: 'priya@example.com');
    final grandpa = await f.addMember('Grandpa', 'Profile');
    await f.addMember('Anu', 'Child', email: 'anu@example.com');
    final ravi = f.me!;
    await f.addAccount('Ravi\'s bank', AccountType.bank, ravi.id, 90000);
    await f.addAccount('Priya\'s bank', AccountType.bank, priya.id, 40000);
    await f.addAccount('Grandpa\'s bank', AccountType.bank, grandpa.id, 29100);
    await f.addAccount('Cash', AccountType.cash, everyone, 9000);
    await f.addAccount('Credit card', AccountType.card, ravi.id, 2000);
    await f.addAccount('Fixed deposit', AccountType.savings, everyone, 200000);
    await f.addAccount('House', AccountType.savings, everyone, 4500000);
    await f.addAccount('Suresh', AccountType.lent, ravi.id, 10000);
    await f.addAccount('Home loan', AccountType.loan, ravi.id, 1842500);
    await f.setBudget('2026-12', 62000);
    String acc(String n) => f.accounts.firstWhere((a) => a.name == n).id;
    Future<void> income(Member who, int n, String cat, String into) => f.addEntry(
      kind: 'Income',
      amount: n,
      date: now,
      to: acc(into),
      person: who.id,
      month: '2026-12',
      parts: [Part(cat, n)],
    );
    await income(ravi, 72000, 'salary', 'Ravi\'s bank');
    await income(priya, 48000, 'salary', 'Priya\'s bank');
    await income(grandpa, 14000, 'pension', 'Grandpa\'s bank');
    void at(int day) => now = DateTime(2026, 12, day, 10);
    at(4);
    await spend('Priya', 4, 18000, 'school.fees', 'School fees', 'Priya\'s bank', forWhom: 'Anu');
    at(5);
    await spend('Ravi', 5, 13940, 'bills', 'Bills for December', 'Ravi\'s bank');
    at(9);
    await spend('Priya', 9, 9310, 'groceries', 'Monthly groceries', 'Priya\'s bank');
    await spend('Grandpa', 9, 2750, 'health.doctor', 'Doctor', 'Grandpa\'s bank');
    await spend('Anu', 9, 1530, 'clothes.shoes', 'Sports shoes', 'Cash');
    at(12);
    await spend('Ravi', 12, 1200, 'eating.restaurant', 'Dinner out', 'Credit card');
    await spend('Anu', 12, 120, 'eating.tea', 'Snacks', 'Cash');
    at(15);
    await f.addEntry(
      kind: 'Transfer',
      amount: 4000,
      date: now,
      what: 'Suresh paid back',
      from: acc('Suresh'),
      to: acc('Ravi\'s bank'),
      person: ravi.id,
      month: '2026-12',
    );
    at(16);
    final bill = await spend(
      'Priya',
      16,
      3050,
      'groceries',
      'Supermarket bill',
      'Priya\'s bank',
      parts: const [Part('groceries', 1850), Part('clothes', 1200)],
    );
    await f.changeEntry(bill, {
      'amount': 3500,
      'split': writeParts(const [Part('groceries', 2300), Part('clothes', 1200)]),
    });
    at(17);
    await spend('Grandpa', 17, 1250, 'health.medicine', 'Medicine', 'Grandpa\'s bank');
    await f.addEntry(
      kind: 'Transfer',
      amount: 5000,
      date: now,
      what: 'Cash from ATM',
      from: acc('Priya\'s bank'),
      to: acc('Cash'),
      person: priya.id,
      month: '2026-12',
    );
    at(18);
    await spend('Ravi', 18, 1500, 'travel.fuel', 'Petrol', 'Credit card');
    now = DateTime(2026, 12, 18, 11);
    await spend('Priya', 18, 640, 'groceries.vegetables', 'Vegetables and fruit', 'Cash');
    assert(f.use('2026-12').used == 53740);
  }
}

String shownText(WidgetTester t) =>
    t.widgetList<RichText>(find.byType(RichText)).map((w) => w.text.toPlainText()).join('\n');
