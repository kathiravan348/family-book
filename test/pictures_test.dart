/// Opens every screen, on a normal phone and on a small one with large
/// letters. Anything that does not fit makes the test fail. With PICTURES
/// set to a folder, it also saves what each screen looks like.
library;

import 'dart:io';
import 'dart:ui' as ui;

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
      await tap(t, 'Give to someone for good');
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
