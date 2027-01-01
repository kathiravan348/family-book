/// The web version: who gets in, what stays in the browser, and the lock.
library;

import 'package:family_book/app.dart';
import 'package:family_book/browser/access.dart';
import 'package:family_book/google.dart';
import 'package:family_book/place.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_browser.dart';
import 'fake_google.dart';

const pin = 'mango-42';
Matcher trouble(Trouble kind) => throwsA(isA<GoogleTrouble>().having((e) => e.kind, 'kind', kind));

void main() {
  setUp(() => inBrowser = true);
  tearDown(() => inBrowser = false);

  group('what stays in the browser', () {
    test('nothing before a PIN is set, and then nothing readable', () async {
      final t = await TestTab.open(await googleWithBook());
      await t.login();
      await t.spend(1250, 'Medicine');
      expect([t.shelf.text, t.lock.mustChoose], [null, true]);
      await t.lock.usePin(pin);
      expect(t.lock.mustChoose, false);
      for (final word in ['Medicine', 'Ravi', 'ravi@example.com', 'token', 'sheet-number', pin]) {
        expect(t.shelf.text, isNot(contains(word)));
      }
    });

    test('the page is loaded again: the PIN brings back everything, also unsent', () async {
      final google = await googleWithBook(), a = await TestTab.open(google);
      await a.login();
      await a.lock.usePin(pin);
      google.online = false;
      await a.spend(1250, 'Medicine');
      await a.sync.run();

      final b = await TestTab.open(google, shelf: a.shelf);
      expect([b.lock.locked, b.family.started, b.family.entries.length], [true, false, 0]);
      expect(await b.lock.open('mango-43'), false);
      expect([b.lock.locked, b.family.started], [true, false]);
      expect(await b.lock.open(pin), true);
      expect(b.family.entries.map((e) => e.what), containsAll(['Vegetables', 'Medicine']));
      expect([b.lock.locked, b.family.unsent], [false, 1]);
      google.online = true;
      await b.sync.rest();
      await b.sync.run();
      // The permission came back with the book, so Google did not ask again.
      expect([b.family.unsent, b.windows.asked.length], [0, 0]);
    });

    test('many quick changes are all kept', () async {
      final google = await googleWithBook(), a = await TestTab.open(google);
      await a.login();
      await a.lock.usePin(pin);
      await Future.wait([for (var i = 1; i <= 20; i++) a.spend(i, 'Thing $i')]);
      final b = await TestTab.open(google, shelf: a.shelf);
      await b.lock.open(pin);
      expect(b.family.entries.length, 21);
    });

    test('after five wrong PINs one has to wait, also after loading again', () async {
      final google = await googleWithBook(), a = await TestTab.open(google);
      await a.login();
      await a.lock.usePin(pin);
      await a.lock.lockNow();
      for (var i = 0; i < 4; i++) {
        await a.lock.open('wrong$i');
        expect(a.store.wait, Duration.zero);
      }
      await a.lock.open('wrong5');
      expect(a.store.wait, const Duration(seconds: 30));
      final b = await TestTab.open(google, shelf: a.shelf);
      expect(await b.lock.open(pin), false, reason: 'too early, even if it is right');
      b.now = b.now.add(const Duration(seconds: 31));
      expect(await b.lock.open('wrong6'), false);
      expect(b.store.wait, const Duration(seconds: 60));
      b.now = b.now.add(const Duration(seconds: 61));
      expect(await b.lock.open(pin), true);
      await b.lock.lockNow();
      expect(await b.lock.open('wrong'), false);
      expect(b.store.wait, Duration.zero, reason: 'the right PIN starts the count again');
    });

    test('a new PIN needs the old one, and the old one stops working', () async {
      final google = await googleWithBook(), a = await TestTab.open(google);
      await a.login();
      await a.lock.usePin(pin);
      expect(await a.lock.changePin('guess1', 'papaya-7'), false);
      expect(await a.lock.changePin(pin, 'papaya-7'), true);
      final b = await TestTab.open(google, shelf: a.shelf);
      expect([await b.lock.open(pin), await b.lock.open('papaya-7')], [false, true]);
      expect(b.family.entries.length, 1);
    });

    test('a browser that can\'t keep anything: no PIN is set, nothing is lost', () async {
      final t = await TestTab.open(await googleWithBook());
      await t.login();
      t.shelf.full = true;
      await expectLater(t.lock.usePin(pin), throwsStateError);
      expect([t.store.hasPin, t.lock.mustChoose, t.family.entries.length], [false, true, 1]);
      t.lock.useShared();
      await t.spend(5, 'Tea');
      expect([t.lock.mustChoose, t.family.entries.length, t.shelf.text], [false, 2, null]);
    });

    test('a damaged copy is not opened; one logs in again', () async {
      final t = await TestTab.open(FakeGoogle(), shelf: FakeShelf()..text = '{"salt": 3');
      expect([t.store.hasPin, t.lock.locked, t.family.started], [false, false, false]);
    });
  });

  group('Google\'s permission', () {
    test('lasts an hour, and only a tap asks for a new one', () async {
      final t = await TestTab.open(await googleWithBook());
      await t.login();
      expect(t.windows.asked.length, 1);
      t.now = t.now.add(const Duration(minutes: 58));
      await t.sync.run();
      expect([t.sync.trouble, t.windows.asked.length], [null, 1]);
      t.now = t.now.add(const Duration(minutes: 2));
      await t.sync.run();
      expect([t.sync.trouble?.kind, t.windows.asked.length], [Trouble.needsPerson, 1]);
      await t.sync.run(mayAsk: true);
      expect([t.sync.trouble, t.windows.asked.length], [null, 2]);
    });

    test('another account than the book\'s is refused and not used', () async {
      final t = await TestTab.open(await googleWithBook());
      await t.login();
      t.now = t.now.add(const Duration(hours: 2));
      t.windows.account = 'stranger@example.com';
      await t.sync.run(mayAsk: true);
      expect(t.sync.trouble?.kind, Trouble.otherAccount);
      await expectLater(t.access.token(email: 'ravi@example.com'), trouble(Trouble.needsPerson));
    });

    test('asks only for the sheets, and for tasks only with Gemini, in one window', () async {
      final t = await TestTab.open(await googleWithBook());
      await t.login();
      expect(t.windows.asked.single, {sheetsScope});
      await t.family.set('gemini', 'on');
      t.now = t.now.add(const Duration(hours: 2));
      await t.access.token(email: 'ravi@example.com', mayAsk: true);
      await t.access.token(email: 'ravi@example.com', mayAsk: true, tasks: true);
      expect(t.windows.asked, [
        {sheetsScope},
        {sheetsScope, tasksScope},
      ]);
    });

    test('a permission that was not ticked is not taken for a yes', () async {
      final t = await TestTab.open(await googleWithBook());
      t.windows.allowed = {};
      await expectLater(t.sync.login(), trouble(Trouble.cancelled));
      expect(t.store.permit, null);
    });

    test('only a real sheet id is opened', () async {
      final t = await TestTab.open(FakeGoogle());
      await t.access.openSheet('../evil?x=1');
      await t.access.openSheet('sheet-number-1');
      expect(t.windows.opened, ['sheet-number-1']);
    });
  });

  group('the lock', () {
    test('five minutes without a touch: the book leaves the memory', () async {
      final t = await TestTab.open(await googleWithBook());
      await t.login();
      await t.lock.usePin(pin);
      final before = t.lock.session;
      await t.lock.lockNow();
      expect([t.lock.locked, t.family.started, t.family.entries.length], [true, false, 0]);
      expect([t.store.permit, t.sync.sheets.email], [null, null]);
      expect(t.lock.session, isNot(before), reason: 'every open page is closed');
      // Something that was still running can't write into the locked book.
      expect(() => t.store.set('x', 'y'), throwsStateError);
    });

    test('a shared computer: after five minutes everything is gone', () async {
      final t = await TestTab.open(await googleWithBook());
      await t.login();
      t.lock.useShared();
      await t.spend(1250, 'Medicine');
      await t.lock.lockNow();
      expect([t.lock.locked, t.family.started, t.store.permit], [false, false, null]);
      expect(t.google.files.toString(), contains('Medicine'), reason: 'it was sent first');
    });

    test(
      'a shared computer with unsent entries: covered, and only the same account opens it',
      () async {
        final t = await TestTab.open(await googleWithBook());
        await t.login();
        t.lock.useShared();
        t.google.online = false;
        await t.spend(1250, 'Medicine');
        await t.lock.lockNow();
        expect([t.lock.locked, t.family.unsent, t.store.permit], [true, 1, null]);
        t.google.online = true;
        t.windows.account = 'stranger@example.com';
        await expectLater(t.lock.openWithGoogle(), trouble(Trouble.otherAccount));
        expect(t.lock.locked, true);
        t.windows.account = 'ravi@example.com';
        await t.lock.openWithGoogle();
        await t.sync.rest();
        expect([t.lock.locked, t.family.unsent], [false, 0]);
      },
    );

    test('a login that was left on the first page does not stay', () async {
      final t = await TestTab.open(await googleWithBook());
      await t.sync.login();
      expect(t.store.permit, isNotNull);
      await t.lock.lockNow();
      expect([t.store.permit, t.lock.locked], [null, false]);
    });
  });

  group('the pages', () {
    Future<void> show(WidgetTester t, TestTab tab, {Size size = const Size(390, 844)}) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      await t.pumpWidget(FamilyBook(family: tab.family, sync: tab.sync, lock: tab.lock));
      await t.pumpAndSettle();
    }

    Future<void> close(WidgetTester t) async {
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    }

    Future<void> tap(WidgetTester t, String text) async {
      await t.ensureVisible(find.text(text).last);
      await t.tap(find.text(text).last);
      await t.pumpAndSettle();
    }

    Future<void> type(WidgetTester t, String label, String text) =>
        t.enterText(find.widgetWithText(TextField, label), text);

    testWidgets('a stranger can only log in, and then has nothing to do', (t) async {
      final tab = await TestTab.open(await googleWithBook(), account: 'stranger@example.com');
      await show(t, tab);
      expect(find.text('Try it on this phone first'), findsNothing);
      await tap(t, 'Continue with Google');
      expect(find.textContaining('No family book was found'), findsOneWidget);
      expect(find.text('Start a new family'), findsNothing);
      // Even with the sheets' own ids they are not in the family list.
      tab.windows.picks = [...tab.google.files.keys];
      await tap(t, 'Join my family');
      await tap(t, 'Choose the two sheets');
      expect(find.text('That did not work'), findsOneWidget);
      expect(tab.family.started, false);
      await close(t);
    });

    testWidgets('log in, choose a PIN, leave it alone, open it again', (t) async {
      final tab = await TestTab.open(await googleWithBook());
      await show(t, tab);
      await tap(t, 'Continue with Google');
      expect(
        [find.text('Protect this browser').evaluate().length, find.text('Home').evaluate().length],
        [1, 0],
      );
      await type(t, 'New PIN or password', '1234');
      await type(t, 'The same again', '1234');
      await tap(t, 'Use this PIN');
      expect(find.textContaining('at least 6'), findsOneWidget);
      await type(t, 'New PIN or password', '111111');
      await type(t, 'The same again', '111111');
      await tap(t, 'Use this PIN');
      expect(find.textContaining('too easy'), findsOneWidget);
      await type(t, 'New PIN or password', pin);
      await type(t, 'The same again', pin);
      await tap(t, 'Use this PIN');
      expect(find.text('Vegetables'), findsNothing);
      expect(find.text('Home'), findsOneWidget);

      // Typing and tapping put it off.
      await tap(t, 'Family');
      tab.now = tab.now.add(const Duration(minutes: 4));
      await tap(t, 'Categories');
      tab.now = tab.now.add(const Duration(minutes: 4));
      await t.pump(const Duration(seconds: 16));
      expect(tab.lock.locked, false);
      tab.now = tab.now.add(const Duration(minutes: 1, seconds: 1));
      await t.pump(const Duration(seconds: 16));
      await t.pumpAndSettle();
      expect(find.text('Family book is locked'), findsOneWidget);
      expect([find.text('Categories').evaluate().length, tab.family.started], [0, false]);

      await type(t, 'PIN or password', 'not-this');
      await tap(t, 'Open');
      expect(find.text('That is not the PIN.'), findsOneWidget);
      await type(t, 'PIN or password', pin);
      await tap(t, 'Open');
      expect(
        [find.text('Family book is locked').evaluate().length, find.text('Home').evaluate().length],
        [0, 1],
      );
      await close(t);
    });

    testWidgets('a touch after a long sleep locks it instead of opening a page', (t) async {
      final tab = await TestTab.open(await googleWithBook());
      await tab.login();
      await tab.lock.usePin(pin);
      await show(t, tab);
      tab.now = tab.now.add(const Duration(hours: 3));
      await t.tap(find.text('Family'));
      await t.pumpAndSettle();
      expect(find.text('Family book is locked'), findsOneWidget);
      await close(t);
    });

    testWidgets('a forgotten PIN: the copy is taken away after a question', (t) async {
      final google = await googleWithBook(), a = await TestTab.open(google);
      await a.login();
      await a.lock.usePin(pin);
      final tab = await TestTab.open(google, shelf: a.shelf);
      await show(t, tab);
      await tap(t, 'I forgot the PIN');
      await tap(t, 'No');
      expect(tab.shelf.text, isNotNull);
      await tap(t, 'I forgot the PIN');
      await tap(t, 'Take it away');
      expect([tab.shelf.text, find.text('Continue with Google').evaluate().length], [null, 1]);
      await close(t);
    });

    testWidgets('logging out leaves nothing behind', (t) async {
      final tab = await TestTab.open(await googleWithBook());
      await tab.login();
      await tab.lock.usePin(pin);
      await show(t, tab, size: const Size(390, 1500));
      await tap(t, 'Family');
      expect(find.text('App lock'), findsNothing);
      await tap(t, 'Log out');
      await tap(t, 'Log out');
      expect(find.text('Continue with Google'), findsOneWidget);
      expect([tab.shelf.text, tab.store.hasPin, tab.store.permit], [null, false, null]);
      await close(t);
    });

    testWidgets('after an hour Home says what to do, and a tap does it', (t) async {
      final tab = await TestTab.open(await googleWithBook());
      await tab.login();
      tab.lock.useShared();
      await show(t, tab);
      expect(find.text('Up to date'), findsOneWidget);
      await t.runAsync(() => tab.store.keepPermit(null));
      await tab.sync.run();
      await t.pumpAndSettle();
      await tap(t, 'Tap to update');
      expect(find.text('Up to date'), findsOneWidget);
      await close(t);
    });

    testWidgets('on a wide screen the pages stay narrow', (t) async {
      final tab = await TestTab.open(await googleWithBook());
      await tab.login();
      tab.lock.useShared();
      await show(t, tab, size: const Size(1400, 900));
      expect(t.getSize(find.byType(Scaffold).first).width, 560);
      await close(t);
    });
  });
}
