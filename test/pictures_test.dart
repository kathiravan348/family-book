/// Opens every screen, on a normal phone and on a small one with large
/// letters. Anything that does not fit makes the test fail. With PICTURES
/// set to a folder, it also saves what each screen looks like.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:family_book/dues.dart';
import 'package:family_book/records.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Tab;

import 'fake_google.dart';
import 'home_family.dart';
import 'screens_test.dart' show tap, keys, field;

final folder = Platform.environment['PICTURES'];

class Camera {
  Camera(this.t, this.size);
  final WidgetTester t;
  final Size size;
  final shots = <ui.Image>[];

  Future<void> shoot() async {
    await t.pumpAndSettle();
    if (folder == null) return;
    await t.runAsync(() async {
      final layer = t.binding.renderViews.first.debugLayer! as OffsetLayer;
      shots.add(await layer.toImage(Offset.zero & size));
    });
  }

  Future<void> save(String name) async {
    if (folder == null) return;
    await t.runAsync(() async {
      final w = size.width, h = size.height, r = ui.PictureRecorder();
      final c = Canvas(r)..drawColor(const Color(0xFF888888), BlendMode.src);
      for (final (i, s) in shots.indexed) {
        c.drawImage(s, Offset(i * (w + 14), 0), Paint());
      }
      final all = await r.endRecording().toImage((shots.length * (w + 14)).round() - 14, h.round());
      final png = (await all.toByteData(format: ui.ImageByteFormat.png))!;
      File('$folder/$name.png').writeAsBytesSync(png.buffer.asUint8List());
    });
  }
}

/// Taps a row of the form that may be scrolled away on a small phone.
Future<void> reach(WidgetTester t, String what) async {
  final form = find.byType(ListView).last;
  await t.drag(form, const Offset(0, 900));
  await t.pumpAndSettle();
  for (var i = 0; i < 12 && find.text(what).evaluate().isEmpty; i++) {
    await t.drag(form, const Offset(0, -60));
    await t.pumpAndSettle();
  }
  await tap(t, what);
}

void main() {
  setUpAll(loadFonts);

  for (final (kind, size, text) in const [
    ('normal', Size(390, 844), 1.0),
    ('small', Size(340, 620), 1.3),
  ]) {
    testWidgets('$kind: starting', (t) async {
      final p = TestPhone(), cam = Camera(t, size);
      await p.family.load();
      await p.show(t, size: size, text: text);
      await cam.shoot();
      await tap(t, 'Continue with Google');
      await cam.shoot();
      await tap(t, 'Join my family');
      await cam.shoot();
      await tap(t, find.byType(BackButton));
      await tap(t, 'Start a new family');
      await cam.shoot();
      await cam.save('$kind-1-start');
      await p.close(t);
    });

    testWidgets('$kind: choosing between two books', (t) async {
      final google = FakeGoogle(), cam = Camera(t, size);
      final p = TestPhone(google: google), trial = TestPhone(google: google);
      await p.samples();
      await p.sync.startSheets('ravi@example.com');
      await trial.family.load();
      await trial.family.start('Ravi');
      await trial.sync.startSheets('ravi@example.com');
      await p.family.clear();
      await p.show(t, size: size, text: text);
      await tap(t, 'Continue with Google');
      await cam.shoot();
      await p.family.start('Ravi');
      await tap(t, find.byType(BackButton));
      await tap(t, 'Family');
      await tap(t, 'Connect Google');
      await cam.shoot();
      await cam.save('$kind-1b-choose');
      await p.close(t);
      await t.runAsync(trial.family.store.close);
    });

    testWidgets('$kind: categories', (t) async {
      final p = TestPhone(), cam = Camera(t, size);
      await p.samples();
      await p.show(t, size: size, text: text);
      await tap(t, 'Groceries');
      await cam.shoot();
      await tap(t, 'Show all 7 categories');
      await cam.shoot();
      await t.ensureVisible(find.text('Latest spending'));
      await tap(t, 'Latest spending');
      await cam.shoot();
      await tap(t, find.byIcon(Icons.add));
      await keys(t, '100');
      await tap(t, 'Category');
      await cam.shoot();
      await tap(t, 'Groceries');
      await cam.shoot();
      await cam.save('$kind-6-categories');
      cam.shots.clear();
      await tap(t, 'Add or change categories');
      await cam.shoot();
      await tap(t, 'Groceries');
      await cam.shoot();
      await tap(t, 'Vegetables');
      await cam.shoot();
      await cam.save('$kind-7-change-categories');
      await p.close(t);
    });

    testWidgets('$kind: cards and loans', (t) async {
      final p = TestPhone(), cam = Camera(t, size);
      await p.samples();
      final f = p.family;
      Account acc(String n) => f.accounts.firstWhere((a) => a.name == n);
      Future<void> facts(String n, Map<String, Object?> all) => f.changeAccount(
        acc(n),
        name: n,
        person: acc(n).person,
        balance: -f.balances()[acc(n).id]!,
        facts: all,
      );
      Future<void> look(String name) async {
        await tap(t, find.textContaining(RegExp('^$name')).first);
        await cam.shoot();
        await tap(t, 'Show');
        await cam.shoot();
        await t.drag(find.byType(ListView).last, const Offset(0, -900));
        await cam.shoot();
      }

      await facts('Credit card', {'limit': 100000, 'billDay': 15, 'payDay': 5});
      await p.show(t, size: size, text: text);
      await tap(t, 'Accounts and income');
      await cam.shoot();
      await look('Credit card');
      await reach(t, 'The bank\'s bill says another amount');
      await t.enterText(find.byType(TextField), '3350');
      await cam.shoot();
      await tap(t, 'Save');
      await cam.shoot();
      await cam.save('$kind-9-card');
      cam.shots.clear();
      await reach(t, 'Change this card');
      await cam.shoot();
      await t.drag(find.byType(SingleChildScrollView).last, const Offset(0, -900));
      await cam.shoot();
      await tap(t, 'Save');
      await tap(t, find.byType(BackButton));
      await t.drag(find.byType(ListView).last, const Offset(0, -900));
      await t.pumpAndSettle();
      await look('Home loan');
      await cam.save('$kind-10-change-card');
      cam.shots.clear();
      await facts('Home loan', {'monthly': 21500, 'payDay': 20, 'until': '2036-04'});
      await t.drag(find.byType(ListView).last, const Offset(0, 900));
      await cam.shoot();
      await t.drag(find.byType(ListView).last, const Offset(0, -900));
      await cam.shoot();
      await reach(t, 'Change this loan');
      await t.drag(find.byType(SingleChildScrollView).last, const Offset(0, -900));
      await cam.shoot();
      await tap(t, 'Save');
      p.now = DateTime(2026, 12, 21, 9);
      await t.drag(find.byType(ListView).last, const Offset(0, 900));
      await t.pumpAndSettle();
      await f.set('x', 'x');
      await cam.shoot();
      await reach(t, 'I paid for December');
      await cam.shoot();
      await tap(t, 'Save');
      await tap(t, 'Done');
      await cam.shoot();
      await cam.save('$kind-11-loan');
      await p.close(t);
    });

    testWidgets('$kind: planned payments', (t) async {
      final p = TestPhone(), cam = Camera(t, size);
      await p.samples();
      final f = p.family;
      Account acc(String n) => f.accounts.firstWhere((a) => a.name == n);
      Future<void> facts(String n, Map<String, Object?> all) => f.changeAccount(
        acc(n),
        name: n,
        person: acc(n).person,
        balance: -f.balances()[acc(n).id]!,
        facts: all,
      );
      Future<void> plan(String n, int amount, int day, String cat, {bool auto = false}) =>
          f.savePlan({
            'name': n,
            'amount': amount,
            'day': day,
            'from': acc('Ravi\'s bank').id,
            'category': cat,
            'person': f.me!.id, 'first': '2026-12', 'every': 1, 'auto': auto ? 'yes' : '', //
          });

      await p.show(t, size: size, text: text);
      await tap(t, 'Planned payments');
      await cam.shoot();
      await tap(t, 'Plan a payment');
      await cam.shoot();
      await tap(t, 'Money for parents or relatives who are not in this book');
      await cam.shoot();
      await tap(t, 'To whom');
      await cam.shoot();
      await tap(t, 'Suresh');
      await cam.shoot();
      await t.drag(find.byType(SingleChildScrollView).last, const Offset(0, -900));
      await cam.shoot();
      Navigator.of(t.element(find.byType(Scaffold).last)).pop();
      await t.pumpAndSettle();
      await cam.save('$kind-15-plan-for-outsider');
      cam.shots.clear();
      await tap(t, 'Plan a payment');
      await tap(t, 'Money for someone who is in this book');
      await cam.shoot();
      await t.drag(find.byType(SingleChildScrollView).last, const Offset(0, -900));
      await cam.shoot();
      await tap(t, 'Save');
      await cam.shoot();
      Navigator.of(t.element(find.byType(Scaffold).last)).pop();
      await t.pumpAndSettle();
      await cam.save('$kind-12-plan');
      cam.shots.clear();

      await facts('Credit card', {'limit': 100000, 'billDay': 1, 'payDay': 20});
      await facts('Home loan', {
        'monthly': 21500, 'payDay': 18, 'until': '2036-04', 'autoFrom': acc('Ravi\'s bank').id, //
      });
      await plan('House rent', 15000, 5, 'rent.rent');
      await plan('Netflix', 649, 25, 'fun', auto: true);
      await plan('School bus', 1800, 28, 'school');
      await plan('Broadband', 799, 10, 'bills');
      await duesIn(f, '2026-12').firstWhere((d) => d.name == 'Broadband').paying().save(f);
      await f.savePlan({
        'name': 'For Priya', 'amount': 10000, 'day': 30, 'from': acc('Ravi\'s bank').id,
        'to': acc('Priya\'s bank').id, 'person': f.me!.id, 'first': '2026-12', 'every': 1, //
      });
      await tap(t, find.byType(BackButton));
      await cam.shoot();
      await tap(t, 'Planned payments');
      await cam.shoot();
      await tap(t, 'Show');
      await cam.shoot();
      await t.drag(find.byType(ListView).last, const Offset(0, -900));
      await cam.shoot();
      await reach(t, 'House rent');
      await cam.shoot();
      await tap(t, 'I paid it');
      await cam.shoot();
      await cam.save('$kind-13-planned');
      cam.shots.clear();
      await t.pump(const Duration(seconds: 6));
      await reach(t, 'Home loan');
      await cam.shoot();
      await tap(t, find.byType(BackButton));
      await reach(t, 'For Priya');
      await cam.shoot();
      await tap(t, 'Another amount, account or date');
      await cam.shoot();
      await tap(t, find.byType(BackButton));
      await reach(t, 'January 2027');
      await cam.shoot();
      await reach(t, 'Netflix');
      await tap(t, 'Change this plan');
      await cam.shoot();
      await cam.save('$kind-14-planned-more');
      await p.close(t);
    });

    testWidgets('$kind: loans on the page with all accounts', (t) async {
      final p = TestPhone(), cam = Camera(t, size);
      await p.samples();
      final f = p.family, bank = f.accounts.firstWhere((a) => a.name == 'Ravi\'s bank').id;
      final home = f.accounts.firstWhere((a) => a.name == 'Home loan');
      await f.changeAccount(
        home,
        name: 'Home loan',
        person: home.person,
        balance: 1842500,
        facts: {'monthly': 21500, 'payDay': 20, 'until': '2036-04'},
      );
      await f.addAccount(
        'Car loan',
        AccountType.loan,
        home.person,
        300000,
        facts: {
          'monthly': 9000, 'payDay': 10, 'until': '2029-10', 'first': '2026-12',
          'autoFrom': bank, //
        },
      );
      await duesIn(f, '2026-12').firstWhere((d) => d.name == 'Car loan').paying().save(f);
      await p.show(t, size: size, text: text);
      await tap(t, 'Accounts and income');
      await cam.shoot();
      await tap(t, 'Show');
      await cam.shoot();
      for (var i = 0; i < 2; i++) {
        await t.drag(find.byType(ListView).last, const Offset(0, -420));
        await cam.shoot();
      }
      await cam.save('$kind-18-loans-in-accounts');
      await p.close(t);
    });

    testWidgets('$kind: someone outside the book', (t) async {
      final p = TestPhone(), cam = Camera(t, size);
      await p.samples();
      final f = p.family, mom = await f.addOutsider('Mom', f.me!.id);
      final bank = f.accounts.firstWhere((a) => a.name == 'Ravi\'s bank').id;
      await f.savePlan({
        'name': 'For Mom', 'amount': 5000, 'day': 20, 'from': bank, 'person': f.me!.id,
        'first': '2026-12', 'every': 1, 'for': mom, 'via': 'bank',
        'category': 'elders.monthly', //
      });
      await p.show(t, size: size, text: text);
      await tap(t, find.byIcon(Icons.add));
      await tap(t, 'Transfer');
      await tap(t, 'Give to someone, it does not come back');
      await keys(t, '1500');
      await reach(t, 'To whom');
      await tap(t, 'Mom');
      await cam.shoot();
      await reach(t, 'They get it');
      await cam.shoot();
      await tap(t, 'In cash');
      await tap(t, 'Save');
      await tap(t, 'Done');
      await reach(t, 'Planned payments');
      await reach(t, 'For Mom');
      await cam.shoot();
      await tap(t, 'See all for Mom');
      await cam.shoot();
      await cam.save('$kind-16-outsider');
      cam.shots.clear();
      await reach(t, 'Lend, it comes back');
      await keys(t, '2000');
      await tap(t, 'Save');
      await tap(t, 'Done');
      await t.drag(find.byType(ListView).last, const Offset(0, 900));
      await t.pumpAndSettle();
      await tap(t, 'Show');
      await cam.shoot();
      await t.drag(find.byType(ListView).last, const Offset(0, -900));
      await cam.shoot();
      await reach(t, 'Change this person');
      await cam.shoot();
      await cam.save('$kind-17-outsider-shown');
      await p.close(t);
    });

    testWidgets('$kind: transfers', (t) async {
      final p = TestPhone(), cam = Camera(t, size);
      await p.samples();
      await p.show(t, size: size, text: text);
      await tap(t, find.byIcon(Icons.add));
      await tap(t, 'Transfer');
      await cam.shoot();
      await tap(t, 'Withdraw cash');
      await keys(t, '3000');
      await cam.shoot();
      await reach(t, 'Kind');
      await tap(t, 'Lend to someone, it comes back');
      await reach(t, 'To whom');
      await cam.shoot();
      await tap(t, 'Suresh');
      await cam.shoot();
      await reach(t, 'Kind');
      await tap(t, 'Give to someone, it does not come back');
      await cam.shoot();
      await cam.save('$kind-8-transfers');
      cam.shots.clear();
      await reach(t, 'Income');
      await reach(t, 'Category');
      await cam.shoot();
      await tap(t, 'Add or change categories');
      await cam.shoot();
      await tap(t, find.byType(BackButton));
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();
      await tap(t, find.byType(BackButton));
      await tap(t, 'Accounts and income');
      await t.scrollUntilVisible(
        find.textContaining('Suresh'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tap(t, find.textContaining('Suresh'));
      await cam.shoot();
      await cam.save('$kind-9-income-and-lent');
      await p.close(t);
    });

    testWidgets('$kind: every day', (t) async {
      final p = TestPhone(), cam = Camera(t, size);
      await p.samples();
      await p.show(t, size: size, text: text);
      await cam.shoot();
      await tap(t, find.text('Priya'));
      await cam.shoot();
      await tap(t, 'Entries');
      await cam.shoot();
      await t.scrollUntilVisible(
        find.text('Supermarket bill'),
        200,
        scrollable: find
            .descendant(of: find.byType(RefreshIndicator), matching: find.byType(Scrollable))
            .first,
      );
      await tap(t, 'Supermarket bill');
      await cam.shoot();
      await cam.save('$kind-2-every-day');
      await p.close(t);
    });

    testWidgets('$kind: adding', (t) async {
      final p = TestPhone(), cam = Camera(t, size);
      await p.samples();
      await p.show(t, size: size, text: text);
      await tap(t, find.byIcon(Icons.add));
      await keys(t, '1200');
      await tap(t, 'Save');
      await cam.shoot();
      await reach(t, 'Category');
      await cam.shoot();
      await tap(t, 'Split this bill');
      await t.enterText(field('Amount').first, '700');
      await cam.shoot();
      await tap(t, 'Put ₹500 in Eating out');
      await tap(t, 'Use this split');
      await cam.shoot();
      await tap(t, 'Save');
      await cam.shoot();
      await cam.save('$kind-3-adding');
      await p.close(t);
    });

    testWidgets('$kind: hidden money, budget, family', (t) async {
      final p = TestPhone(), cam = Camera(t, size);
      await p.samples();
      await p.sync.startSheets('ravi@example.com');
      await p.show(t, size: size, text: text);
      await tap(t, 'Accounts and income');
      await cam.shoot();
      await tap(t, 'Show');
      await cam.shoot();
      await tap(t, find.text('Cash', findRichText: true));
      await cam.shoot();
      await t.tapAt(const Offset(20, 20));
      await t.pumpAndSettle();
      await tap(t, find.byType(BackButton));
      await tap(t, 'Budget');
      await cam.shoot();
      await tap(t, 'Family');
      await cam.shoot();
      await cam.save('$kind-4-money-family');
      await p.close(t);
    });

    testWidgets('$kind: entries from Gemini', (t) async {
      final p = TestPhone(), cam = Camera(t, size);
      await p.samples();
      await p.sync.startSheets('ravi@example.com');
      p.google.tasks['ravi@example.com'] = {
        'My Tasks': [
          for (final (id, line) in const [
            ('1', 'Expense | 120 | Fuel and travel: Auto and taxi | Cash | 2026-12-18 | Auto fare'),
            ('2', 'Expense | 640 | Groceries: Vegetables | Cash | 2026-12-18 | Vegetables'),
            ('3', 'Expense | 800 | Presents | bank | 2026-11-30 | Birthday present for Meena'),
          ])
            {'id': id, 'title': 'FB | $line', 'status': 'needsAction'},
        ],
      };
      await p.show(t, size: size, text: text);
      await tap(t, 'Family');
      await t.scrollUntilVisible(
        find.text('Entries from Gemini'),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await tap(t, 'Entries from Gemini');
      await cam.shoot();
      await tap(t, 'Go on');
      await cam.shoot();
      await tap(t, 'Save');
      await cam.shoot();
      await tap(t, find.byType(BackButton));
      await cam.shoot();
      await tap(t, 'Home');
      await cam.shoot();
      await cam.save('$kind-10-gemini');
      cam.shots.clear();
      await tap(t, '2 entries wait for your OK');
      await t.scrollUntilVisible(
        find.text('Complete it'),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await cam.shoot();
      await tap(t, 'Complete it');
      await cam.shoot();
      await tap(t, find.byType(BackButton));
      await tap(t, 'Don\'t add');
      await tap(t, 'Don\'t add');
      await cam.shoot();
      p.access.tasksAllowed = false;
      await p.sync.run();
      await cam.shoot();
      await tap(t, find.byType(BackButton));
      await cam.shoot();
      await cam.save('$kind-11-gemini-more');
      await p.close(t);
    });

    testWidgets('$kind: inviting, over budget, locked', (t) async {
      final p = TestPhone(google: FakeGoogle()), cam = Camera(t, size);
      await p.samples();
      await p.sync.startSheets('ravi@example.com');
      await p.show(t, size: size, text: text);
      await tap(t, 'Family');
      await tap(t, 'Add someone');
      await cam.shoot();
      await tap(t, find.byType(BackButton));
      await t.scrollUntilVisible(
        find.text('Family sheets'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tap(t, 'Family sheets');
      expect(find.textContaining('in the folder "Family book"'), findsOneWidget);
      await cam.shoot();
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();
      await tap(t, 'Home');
      await p.spend('Ravi', 18, 9000, 'fun', 'Trip', 'Credit card');
      await cam.shoot();
      p.owner.yes = false;
      await p.family.set('lock', 'on');
      p.lock.locked = true;
      p.lock.notifyListeners();
      await cam.shoot();
      await cam.save('$kind-5-invite-over-lock');
      await p.close(t);
    });
  }
}
