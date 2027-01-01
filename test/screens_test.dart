import 'package:family_book/money.dart';
import 'package:family_book/records.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Tab;

import 'fake_google.dart';
import 'home_family.dart';

Future<void> tap(WidgetTester t, Object what) async {
  final f = what is Finder ? what : find.text(what as String);
  await t.ensureVisible(f.first);
  await t.pumpAndSettle();
  await t.tap(f.first);
  await t.pumpAndSettle();
}

Future<void> keys(WidgetTester t, String digits) async {
  for (final d in digits.split('')) {
    await t.tap(find.widgetWithText(InkWell, d).last);
    await t.pump();
  }
}

Finder field(String label) => find.widgetWithText(TextField, label);

void main() {
  setUpAll(loadFonts);

  testWidgets('trying it on one phone, from the first screen to the first entry', (t) async {
    final p = TestPhone();
    await p.family.load();
    await p.show(t);
    await tap(t, 'Try it on this phone first');
    await tap(t, 'Start');
    expect(find.text('Type your name first.'), findsOneWidget);
    await t.enterText(field('Your name in the family'), 'Ravi');
    await t.enterText(field('What the family may spend'), '62000');
    await t.enterText(field('In your bank account'), '127050');
    expect(find.text('1,27,050'), findsOneWidget);
    await tap(t, 'Start');

    expect(find.text('₹62,000'), findsOneWidget);
    expect(find.text('About ₹4,428 a day until 31 December'), findsOneWidget);
    expect(shownText(t).contains('1,27,050'), false);

    await tap(t, find.byIcon(Icons.add));
    await tap(t, 'Save');
    expect(find.text('Type the amount first.'), findsOneWidget);
    await keys(t, '640');
    expect(find.text('₹61,360 left in the budget after this'), findsOneWidget);
    await tap(t, 'Category');
    await tap(t, 'Groceries');
    await tap(t, 'Vegetables');
    expect(find.text('Groceries: Vegetables'), findsOneWidget);
    await tap(t, 'Save');
    expect(find.text('Expense of ₹640 saved'), findsOneWidget);
    await tap(t, 'Done');
    expect(find.text('₹61,360'), findsOneWidget);
    expect(p.family.balances().values.first, 126410);
    await p.close(t);
  });

  testWidgets('Home shows the plan\'s numbers and nothing that is hidden', (t) async {
    final p = TestPhone();
    await p.samples();
    await p.show(t);
    expect(find.text('₹8,260'), findsOneWidget);
    expect(find.text('About ₹590 a day until 31 December'), findsOneWidget);
    final seen = shownText(t);
    for (final hidden in [
      '72,000',
      '48,000',
      '14,000',
      '45,00,000',
      ...p.family.balances().values.map((n) => rupees(n)),
    ]) {
      expect(seen.contains(hidden), false, reason: hidden);
    }
    await tap(t, find.text('Priya'));
    expect(find.text('₹31,450'), findsOneWidget);
    expect(find.text('The family has ₹8,260 left'), findsOneWidget);
    await p.close(t);
  });

  testWidgets('accounts open covered, show on a tap, and are covered next time', (t) async {
    final p = TestPhone();
    await p.samples();
    await p.show(t);
    await tap(t, 'Accounts and income');
    expect(shownText(t).contains(RegExp(r'₹\d')), false);
    await tap(t, 'Show');
    expect(shownText(t).contains('₹1,52,060'), true);
    await tap(t, find.byType(BackButton));
    await tap(t, 'Accounts and income');
    expect(shownText(t).contains(RegExp(r'₹\d')), false);
    await p.close(t);
  });

  testWidgets('income is covered in the list until it is tapped', (t) async {
    final p = TestPhone();
    await p.samples();
    await p.show(t, size: const Size(390, 2400));
    await tap(t, 'Entries');
    expect(shownText(t).contains('72,000'), false);
    await tap(t, find.text('Tap to see').last);
    expect(RegExp(r'\+₹\d').allMatches(shownText(t)).length, 1);
    await t.enterText(find.byType(TextField), 'petrol');
    await t.pumpAndSettle();
    expect([find.text('Petrol').evaluate().length, find.text('Snacks').evaluate().length], [1, 0]);
    // Searching an income amount must not give it away.
    await t.enterText(find.byType(TextField), '72000');
    await t.pumpAndSettle();
    expect(find.text('No entries match. Try another word or person.'), findsOneWidget);
    await p.close(t);
  });

  testWidgets('splitting a bill', (t) async {
    final p = TestPhone();
    await p.samples();
    await p.show(t);
    await tap(t, find.byIcon(Icons.add));
    await keys(t, '3500');
    await tap(t, 'Category');
    await tap(t, 'Split this bill');
    expect(t.widget<FilledButton>(find.byType(FilledButton)).onPressed, null);
    await t.enterText(field('Amount').first, '2300');
    await t.pumpAndSettle();
    await tap(t, 'Put ₹1,200 in Eating out');
    expect(find.text('It adds up to ₹3,500.'), findsOneWidget);
    await tap(t, 'Use this split');
    // Changing the amount afterwards must not save a split that is wrong.
    await keys(t, '0');
    await tap(t, 'Save');
    expect(find.textContaining('does not add up to ₹35,000'), findsOneWidget);
    await tap(t, find.byIcon(Icons.backspace_outlined));
    await tap(t, 'Save');
    expect(p.family.entries.where((e) => e.amount == 3500).first.parts, const [
      Part('groceries', 2300),
      Part('eating', 1200),
    ]);
    await p.close(t);
  });

  testWidgets('income and transfer from the same screen', (t) async {
    final p = TestPhone();
    await p.samples();
    await p.show(t);
    final before = p.family.balances();
    await tap(t, find.byIcon(Icons.add));
    await tap(t, 'Income');
    await keys(t, '900');
    await tap(t, 'Category');
    await tap(t, 'Interest');
    await tap(t, 'Save');
    await tap(t, 'Add another');
    await tap(t, 'Transfer');
    await tap(t, find.text('Between our own accounts').last);
    await keys(t, '2000');
    await tap(t, 'Save');
    expect(find.text('Choose where the money went.'), findsOneWidget);
    await tap(t, 'To');
    await tap(t, find.text('Credit card').last);
    await tap(t, 'Save');
    await tap(t, 'Done');
    expect(find.text('₹8,260'), findsOneWidget);
    String id(String n) => p.family.accounts.firstWhere((a) => a.name == n).id;
    expect(p.family.balances()[id('Ravi\'s bank')]! - before[id('Ravi\'s bank')]!, 900 - 2000);
    expect(p.family.balances()[id('Credit card')]! - before[id('Credit card')]!, 2000);
    await p.close(t);
  });

  testWidgets('change, delete and undo; another person\'s entry has no buttons', (t) async {
    final p = TestPhone();
    await p.samples();
    await p.show(t);
    await tap(t, 'Latest spending');
    await tap(t, 'Petrol');
    await tap(t, 'Change');
    await tap(t, find.byIcon(Icons.backspace_outlined));
    await tap(t, 'Save the change');
    expect(find.text('₹150'), findsOneWidget);
    expect(find.textContaining('₹1,500 to ₹150'), findsOneWidget);
    await tap(t, 'Delete');
    expect(find.text('Petrol'), findsNothing);
    await tap(t, 'Undo');
    expect(find.text('Petrol'), findsOneWidget);

    await p.family.set('me', p.family.members.firstWhere((m) => m.name == 'Anu').id);
    await t.pumpAndSettle();
    await tap(t, 'Petrol');
    expect([find.text('Change').evaluate().length, find.text('Delete').evaluate().length], [0, 0]);
    expect(find.text('Everyone can see this. Only Ravi can change or delete it.'), findsOneWidget);
    await p.close(t);
  });

  testWidgets('a child can\'t change the budget, accounts or members', (t) async {
    final p = TestPhone();
    await p.samples();
    await p.family.set('me', p.family.members.firstWhere((m) => m.name == 'Anu').id);
    await p.show(t);
    await tap(t, 'Budget');
    expect(find.text('Change this budget'), findsNothing);
    await tap(t, 'Family');
    expect(find.text('Add someone'), findsNothing);
    await tap(t, 'Home');
    await tap(t, 'Accounts and income');
    expect(find.text('Add an account'), findsNothing);
    await p.close(t);
  });

  testWidgets('setting a new budget from the Budget page', (t) async {
    final p = TestPhone();
    await p.samples();
    await p.show(t);
    await tap(t, 'Budget');
    await tap(t, 'Change this budget');
    await t.enterText(field('Budget for the month'), '65000');
    await tap(t, 'Save');
    expect(p.family.use('2026-12').left, 11260);
    await p.close(t);
  });

  testWidgets('the app lock hides everything until the owner opens it', (t) async {
    final p = TestPhone();
    await p.samples();
    await p.family.set('lock', 'on');
    p.owner.yes = false;
    await p.show(t);
    expect(
      [find.text('Family book is locked').evaluate().length, find.text('₹8,260').evaluate().length],
      [1, 0],
    );
    p.owner.yes = true;
    await tap(t, 'Open');
    expect(find.text('₹8,260'), findsOneWidget);

    void state(AppLifecycleState s) => t.binding.handleAppLifecycleStateChanged(s);
    Future<void> away(Duration d) async {
      state(AppLifecycleState.inactive);
      state(AppLifecycleState.hidden);
      state(AppLifecycleState.paused);
      p.now = p.now.add(d);
      state(AppLifecycleState.hidden);
      state(AppLifecycleState.inactive);
      state(AppLifecycleState.resumed);
      await t.pump();
    }

    final asked = p.owner.asked;
    await away(const Duration(seconds: 10));
    await t.pumpAndSettle();
    expect(p.owner.asked, asked);
    p.owner.yes = false;
    await away(const Duration(seconds: 31));
    await t.pumpAndSettle();
    expect([p.owner.asked, find.text('₹8,260').evaluate().length], [asked + 1, 0]);
    // The PIN was removed from the phone: do not shut the owner out.
    p.owner.has = false;
    await tap(t, 'Open');
    expect(find.text('₹8,260'), findsOneWidget);
    await p.close(t);
  });

  testWidgets('Ravi starts with Google and invites Priya, who joins on her phone', (t) async {
    final google = FakeGoogle();
    final ravi = TestPhone(google: google),
        priya = TestPhone(google: google, account: 'priya@example.com');
    await ravi.family.load();
    await ravi.show(t);
    await tap(t, 'Continue with Google');
    await tap(t, 'Start a new family');
    await t.enterText(field('Your name in the family'), 'Ravi');
    await t.enterText(field('What the family may spend'), '62000');
    await tap(t, 'Make our family book');
    expect(find.text('Up to date'), findsOneWidget);
    expect(google.files.length, 2);
    await tap(t, 'Family');
    await tap(t, 'Add someone');
    await t.enterText(field('Name'), 'Priya');
    await t.enterText(field('Their Google address'), 'Priya@Example.com ');
    await tap(t, 'Share the family sheets');
    await tap(t, 'OK');
    expect(find.text('Invited, not joined yet'), findsOneWidget);
    await t.pumpWidget(const SizedBox());

    await priya.family.load();
    await priya.show(t);
    await tap(t, 'Continue with Google');
    await tap(t, 'Join my family');
    await tap(t, 'Choose the two sheets');
    expect([find.text('₹62,000').evaluate().length, priya.family.me!.name], [1, 'Priya']);
    await tap(t, find.byIcon(Icons.add));
    await keys(t, '640');
    await tap(t, 'Category');
    await tap(t, 'Groceries');
    await tap(t, 'Vegetables');
    expect(find.text('Groceries: Vegetables'), findsOneWidget);
    await tap(t, 'Save');
    await tap(t, 'Done');
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    expect(find.text('Up to date'), findsOneWidget);
    await ravi.sync.run();
    expect(ravi.family.use('2026-12').left, 61360);
    await priya.close(t);
    await t.runAsync(ravi.family.store.close);
  });

  testWidgets('Google fails while starting: nothing typed is lost, and it can go on later', (
    t,
  ) async {
    final p = TestPhone();
    await p.family.load();
    await p.show(t);
    await tap(t, 'Continue with Google');
    await tap(t, 'Start a new family');
    await t.enterText(field('Your name in the family'), 'Ravi');
    p.google.online = false;
    await tap(t, 'Make our family book');
    expect(find.text('That did not work'), findsOneWidget);
    await tap(t, 'OK');
    expect(find.text('Only on this phone'), findsOneWidget);
    p.google.online = true;
    await tap(t, 'Family');
    await tap(t, 'Connect Google');
    await tap(t, 'Home');
    expect([find.text('Up to date').evaluate().length, p.google.files.length], [1, 2]);
    await p.close(t);
  });

  testWidgets('an entry typed with no internet is sent by itself when it is back', (t) async {
    final p = TestPhone();
    await p.samples();
    await p.sync.startSheets('ravi@example.com');
    await p.show(t);
    await tap(t, 'Latest spending');
    p.google.online = false;
    await p.spend('Ravi', 18, 50, 'other', 'Tea', 'Cash');
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    expect(find.text('Not sent yet'), findsOneWidget);
    expect(find.textContaining('Cash. Not sent yet'), findsOneWidget);
    p.google.online = true;
    await t.pump(const Duration(minutes: 1));
    await t.pumpAndSettle();
    expect([find.text('Up to date').evaluate().length, p.family.unsent], [1, 0]);
    await p.close(t);
  });

  testWidgets('Home: the chart opens to sub-categories, for all or one person', (t) async {
    final p = TestPhone();
    await p.samples();
    await p.show(t, size: const Size(390, 2400));
    // School 18,000, Bills 13,940, Groceries 9,310 + 2,300 + 640.
    expect([find.text('School').evaluate().length, find.text('₹12,250').evaluate().length], [1, 1]);
    expect(find.text('Vegetables'), findsNothing);
    await tap(t, 'Groceries');
    expect(find.text('₹640'), findsOneWidget);
    expect(
      [find.text('No sub-category').evaluate().length, find.text('₹11,610').evaluate().length],
      [1, 1],
    );
    await tap(t, 'See the entries');
    expect(find.textContaining('₹12,250 from the December budget'), findsOneWidget);
    for (final e in ['Monthly groceries', 'Supermarket bill', 'Vegetables and fruit']) {
      expect(find.text(e), findsOneWidget, reason: e);
    }
    expect(find.text('Petrol'), findsNothing);
    await tap(t, find.byType(BackButton));
    await tap(t, 'Groceries');
    expect(find.text('No sub-category'), findsNothing);
    await tap(t, 'Grandpa');
    expect([find.text('Health').evaluate().length, find.text('School').evaluate().length], [1, 0]);
    expect(find.text('100%'), findsOneWidget);
    await p.close(t);
  });

  testWidgets('Home: the choice of latest spending stays, and shows no income', (t) async {
    final p = TestPhone();
    await p.samples();
    await p.show(t, size: const Size(390, 2400));
    expect(find.text('Petrol'), findsNothing);
    await tap(t, 'Latest spending');
    expect(
      [find.text('Petrol').evaluate().length, find.text('Suresh paid back').evaluate().length],
      [1, 0],
    );
    expect(shownText(t).contains('72,000'), false);
    await tap(t, 'Budget');
    await tap(t, 'Home');
    expect(find.text('Petrol'), findsOneWidget);
    await tap(t, 'By category');
    expect(find.text('Petrol'), findsNothing);
    await p.close(t);
  });

  testWidgets('choosing: back from sub-categories, none at all, and used lately', (t) async {
    final p = TestPhone();
    await p.samples();
    await p.show(t, size: const Size(390, 1800));
    await tap(t, find.byIcon(Icons.add));
    await keys(t, '100');
    await tap(t, 'Category');
    await tap(t, 'Pets');
    expect(find.text('Animal doctor'), findsOneWidget);
    await tap(t, find.byIcon(Icons.arrow_back).last);
    expect(find.text('Animal doctor'), findsNothing);
    await tap(t, 'Pets');
    await tap(t, 'No sub-category');
    expect(find.text('Pets'), findsOneWidget);
    await tap(t, 'Category');
    // "Groceries" was used too, but it has sub-categories to choose from.
    expect(find.widgetWithText(ActionChip, 'Groceries'), findsNothing);
    await tap(t, find.widgetWithText(ActionChip, 'Petrol or diesel'));
    expect(find.text('Fuel and travel: Petrol or diesel'), findsOneWidget);
    await tap(t, 'Save');
    expect(p.family.entries.where((e) => e.amount == 100).single.parts, const [
      Part('travel.fuel', 100),
    ]);
    await p.close(t);
  });

  testWidgets('an adult adds, renames and removes; the entry keeps its name', (t) async {
    final p = TestPhone();
    await p.samples();
    await p.show(t, size: const Size(390, 2400));
    await tap(t, find.byIcon(Icons.add));
    await keys(t, '70');
    await tap(t, 'Category');
    await tap(t, 'Add or change categories');
    await tap(t, 'Add a category');
    await t.enterText(field('Name'), 'groceries');
    await tap(t, 'Save');
    expect(find.text('groceries is already there.'), findsOneWidget);
    await t.enterText(field('Name'), 'Farm');
    await tap(t, find.widgetWithText(FilledButton, 'Save').last);
    await tap(t, 'Farm');
    await tap(t, 'Add a sub-category');
    await t.enterText(field('Name'), 'Seeds');
    await tap(t, find.widgetWithText(FilledButton, 'Save').last);
    expect(find.text('1 sub-category'), findsOneWidget);
    await tap(t, find.byType(BackButton));
    // Back in the same question, with the new one in it.
    await tap(t, 'Farm');
    await tap(t, 'Seeds');
    await tap(t, 'Save');
    await tap(t, 'Done');
    await tap(t, 'Family');
    await tap(t, 'Categories');
    await tap(t, 'Farm');
    await tap(t, 'Change Farm');
    await t.enterText(field('Name'), 'Our farm');
    await tap(t, find.widgetWithText(FilledButton, 'Save').last);
    await tap(t, 'Change Our farm');
    await tap(t, 'Remove Our farm');
    await tap(t, 'Remove');
    expect(find.text('Our farm'), findsNothing);
    await tap(t, find.byType(BackButton));
    await tap(t, 'Home');
    // The smallest one is behind the button.
    await tap(t, 'Show all 8 categories');
    await tap(t, 'Our farm');
    expect(find.text('Seeds'), findsOneWidget);
    expect(p.family.use('2026-12').used, 53810);
    await p.close(t);
  });

  testWidgets('income categories: choose, add, rename and remove', (t) async {
    final p = TestPhone();
    await p.samples();
    p.later();
    await p.show(t, size: const Size(390, 2400));
    await tap(t, find.byIcon(Icons.add));
    await tap(t, 'Income');
    await keys(t, '900');
    await tap(t, 'Category');
    expect(
      [find.text('Business or shop').evaluate().length, find.text('Groceries').evaluate().length],
      [1, 0],
    );
    expect(find.text('Split this bill'), findsNothing);
    await tap(t, 'Add or change categories');
    await tap(t, 'Add a category');
    await t.enterText(field('Name'), 'Tuition classes');
    await tap(t, find.widgetWithText(FilledButton, 'Save').last);
    await tap(t, find.byType(BackButton));
    await tap(t, 'Tuition classes');
    await tap(t, 'Save');
    await tap(t, 'Done');
    final f = p.family;
    final own = f.categories(income: true).firstWhere((c) => c.name == 'Tuition classes');
    expect([own.isIncome, own.r.text('role')], [true, 'Income']);
    expect(f.categories(income: false).any((c) => c.id == own.id), false);
    expect(f.entries.first.parts.single.category, own.id);
    await tap(t, 'Family');
    await tap(t, 'Categories');
    await tap(t, 'Income');
    await tap(t, 'Pension');
    await t.enterText(field('Name'), 'Grandpa\'s pension');
    await tap(t, find.widgetWithText(FilledButton, 'Save').last);
    expect(f.category('pension'), 'Grandpa\'s pension');
    await tap(t, 'Bonus');
    await tap(t, 'Remove Bonus');
    await tap(t, 'Remove');
    expect(find.text('Bonus'), findsNothing);
    expect(f.use('2026-12').used, 53740);
    await p.close(t);
  });

  testWidgets('withdraw cash: from the bank to cash, and the budget stays', (t) async {
    final p = TestPhone();
    await p.samples();
    p.later();
    await p.show(t, size: const Size(390, 1800));
    final f = p.family, before = f.balances();
    String id(String n) => f.accounts.firstWhere((a) => a.name == n).id;
    await tap(t, find.byIcon(Icons.add));
    await tap(t, 'Transfer');
    await tap(t, 'Withdraw cash');
    await keys(t, '3000');
    // Both are filled in already.
    await tap(t, 'Save');
    await tap(t, 'Done');
    expect(f.titleOf(f.entries.first), 'Cash withdrawn');
    expect(f.balances()[id('Ravi\'s bank')]! - before[id('Ravi\'s bank')]!, -3000);
    expect(f.balances()[id('Cash')]! - before[id('Cash')]!, 3000);
    expect(find.text('₹8,260'), findsOneWidget);
    await p.close(t);
  });

  testWidgets('money lent comes back in part, and the rest is given up', (t) async {
    final p = TestPhone();
    await p.samples();
    p.later();
    await p.show(t, size: const Size(390, 2400));
    final f = p.family;
    int owes() => f.balances()[f.accounts.firstWhere((a) => a.name == 'Meena').id]!;
    int all() => f.balances().values.fold(0, (a, b) => a + b);
    final whole = all();
    await tap(t, find.byIcon(Icons.add));
    await tap(t, 'Transfer');
    await tap(t, 'Lend to someone, it comes back');
    await keys(t, '5000');
    await tap(t, 'Save');
    expect(find.text('Choose who gets the money.'), findsOneWidget);
    await tap(t, 'To whom');
    await tap(t, 'Add a person');
    await t.enterText(field('Their name'), 'Meena');
    await tap(t, find.widgetWithText(FilledButton, 'Done').last);
    await tap(t, 'Save');
    await tap(t, 'Done');
    expect(
      [f.titleOf(f.entries.first), owes(), all(), f.use('2026-12').left],
      ['Lent to Meena', 5000, whole, 8260],
    );

    p.later();
    await tap(t, find.byIcon(Icons.add));
    await tap(t, 'Transfer');
    await tap(t, 'Someone paid us back');
    await keys(t, '2000');
    await tap(t, 'Save');
    expect(find.text('Choose who paid back.'), findsOneWidget);
    await tap(t, 'Who');
    await tap(t, 'Meena');
    await tap(t, 'Save');
    await tap(t, 'Done');
    expect(
      [f.titleOf(f.entries.first), owes(), all(), f.use('2026-12').left],
      ['Meena paid back', 3000, whole, 8260],
    );
    expect(f.incomeFor('2026-12').length, 3);

    await tap(t, 'Accounts and income');
    await tap(t, find.textContaining('Meena'));
    await tap(t, 'They will not pay it back');
    expect(
      [find.text('₹3,000').evaluate().length, find.text('Not in the budget').evaluate().length],
      [1, 1],
    );
    expect(find.text('Money given: Lent, not paid back'), findsOneWidget);
    await tap(t, 'Save');
    await tap(t, 'Done');
    expect([owes(), all(), f.use('2026-12').left], [0, whole - 3000, 8260]);
    await p.close(t);
  });

  testWidgets('money given for good is spending and uses the budget', (t) async {
    final p = TestPhone();
    await p.samples();
    p.later();
    await p.show(t, size: const Size(390, 2400));
    final f = p.family;
    await tap(t, find.byIcon(Icons.add));
    await tap(t, 'Transfer');
    await tap(t, 'Give to someone, it does not come back');
    await keys(t, '1000');
    expect(
      find.text('Given for good counts as spending. ₹7,260 left in the budget after this'),
      findsOneWidget,
    );
    await tap(t, 'Save');
    expect(find.text('Choose who gets the money.'), findsOneWidget);
    await tap(t, 'To whom');
    await tap(t, 'Add a person');
    await t.enterText(field('Their name'), 'Meena');
    await tap(t, find.widgetWithText(FilledButton, 'Done').last);
    await tap(t, 'Save');
    await tap(t, 'Add another');
    // The next one is a plain expense again.
    expect(
      [find.text('Choose one').evaluate().length, find.text('To whom').evaluate().length],
      [1, 0],
    );
    await tap(t, find.byType(BackButton));
    final e = f.entries.first;
    expect(
      [e.isExpense, f.titleOf(e), e.parts.single.category],
      [true, 'Given to Meena', 'people'],
    );
    expect(find.text('₹7,260'), findsOneWidget);
    await p.close(t);
  });

  testWidgets('a child sees the categories but can\'t change them', (t) async {
    final p = TestPhone();
    await p.samples();
    await p.family.set('me', p.family.members.firstWhere((m) => m.role == 'Child').id);
    await p.show(t, size: const Size(390, 2400));
    await tap(t, 'Family');
    await tap(t, 'Categories');
    await tap(t, 'Groceries');
    expect(
      [find.text('Vegetables').evaluate().length, find.text('Add a category').evaluate().length],
      [1, 0],
    );
    expect(find.text('Add a sub-category'), findsNothing);
    await expectLater(p.family.addCategory('Sweets'), throwsStateError);
    await p.close(t);
  });

  testWidgets('logging in again goes straight back into the book, without questions', (t) async {
    final p = TestPhone();
    await p.samples();
    await p.sync.startSheets('ravi@example.com');
    await p.show(t);
    final left = p.family.use('2026-12').left;
    await tap(t, 'Family');
    await t.scrollUntilVisible(find.text('Log out'), 200, scrollable: find.byType(Scrollable).last);
    await tap(t, 'Log out');
    await tap(t, find.widgetWithText(TextButton, 'Log out'));
    expect([p.family.started, p.family.entries.length], [false, 0]);
    await tap(t, 'Continue with Google');
    expect(find.text('Start a new family'), findsNothing);
    expect(
      [find.text('Left to spend in December').evaluate().length, p.google.files.length],
      [1, 2],
    );
    expect([find.text('Up to date').evaluate().length, p.family.use('2026-12').left], [1, left]);
    expect([p.family.me!.name, p.family.me!.isAdmin], ['Ravi', true]);
    await p.close(t);
  });

  testWidgets('two family books in one account: the person chooses', (t) async {
    final google = FakeGoogle();
    final trial = TestPhone(google: google), p = TestPhone(google: google);
    await p.samples();
    await p.sync.startSheets('ravi@example.com');
    await trial.family.load();
    trial.now = DateTime(2026, 12, 20, 9);
    await trial.family.start('Trial');
    await trial.sync.startSheets('ravi@example.com');
    await p.family.clear();
    await p.show(t);
    await tap(t, 'Continue with Google');
    expect(find.textContaining('has 2 family books'), findsOneWidget);
    expect(find.text('Start a new family'), findsOneWidget);
    expect(find.textContaining('₹'), findsNothing);
    await tap(t, 'Ravi, Priya, Grandpa and Anu');
    expect([find.text('₹8,260').evaluate().length, google.files.length], [1, 4]);
    await p.close(t);
    await t.runAsync(trial.family.store.close);
  });

  testWidgets('connecting a phone-only book asks first if the account already has one', (t) async {
    final google = FakeGoogle();
    final first = TestPhone(google: google), p = TestPhone(google: google);
    await first.samples();
    await first.sync.startSheets('ravi@example.com');
    await p.family.load();
    await p.family.start('Ravi');
    await p.family.setBudget('2026-12', 500);
    await p.show(t);
    await tap(t, 'Family');
    await tap(t, 'Connect Google');
    expect(
      [find.textContaining('already has a family book').evaluate().length, google.files.length],
      [1, 2],
    );
    await tap(t, 'Open the book of Ravi, Priya, Grandpa and Anu');
    await tap(t, 'Open it');
    await tap(t, 'Home');
    expect([find.text('₹8,260').evaluate().length, google.files.length], [1, 2]);
    await p.close(t);
    await t.runAsync(first.family.store.close);
  });

  testWidgets('connecting can also keep the phone\'s own book and make new sheets', (t) async {
    final google = FakeGoogle();
    final first = TestPhone(google: google), p = TestPhone(google: google);
    await first.samples();
    await first.sync.startSheets('ravi@example.com');
    await p.family.load();
    await p.family.start('Ravi');
    await p.family.setBudget('2026-12', 500);
    await p.show(t);
    await tap(t, 'Family');
    await tap(t, 'Connect Google');
    await tap(t, 'Keep this phone\'s book and make new sheets');
    await tap(t, 'Home');
    expect([find.text('₹500').evaluate().length, google.files.length], [1, 4]);
    await p.close(t);
    await t.runAsync(first.family.store.close);
  });

  testWidgets('no internet while looking: it says so and stays on the first screen', (t) async {
    final p = TestPhone();
    await p.family.load();
    await p.show(t);
    p.google.online = false;
    await tap(t, 'Continue with Google');
    expect(find.textContaining('No internet'), findsOneWidget);
    await tap(t, 'OK');
    expect(find.text('Continue with Google'), findsOneWidget);
    await p.close(t);
  });

  testWidgets('logging out empties the phone and goes to the first screen', (t) async {
    final p = TestPhone();
    await p.samples();
    await p.show(t, size: const Size(390, 1400));
    await tap(t, 'Family');
    await tap(t, 'Empty this phone');
    await tap(t, 'Empty it');
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(p.family.entries, isEmpty);
    await p.close(t);
  });
}
