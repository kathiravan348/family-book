/// People outside the book, such as parents who live elsewhere: money planned
/// for them, given for good, or lent. And what a loan counts for this month.
library;

import 'package:family_book/dues.dart';
import 'package:family_book/family.dart';
import 'package:family_book/money.dart';
import 'package:family_book/records.dart';
import 'package:family_book/ui/people.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Tab;

import 'home_family.dart';
import 'screens_test.dart' show tap, field, keys;

void main() {
  setUpAll(loadFonts);

  late TestPhone p;
  late Family f;
  late String mom;
  Account acc(String name) => f.accounts.firstWhere((a) => a.name == name);
  int has(String name) => f.balances()[acc(name).id]!;
  void on(String s) => p.now = readDay(s)!.add(const Duration(hours: 9));

  /// What Ravi plans for Mom on the 5th of each month.
  Future<void> plan({String via = 'bank', bool comesBack = false}) => f.savePlan({
    'name': 'For Mom', 'amount': 5000, 'day': 5, 'from': acc('Bank').id, 'person': f.me!.id,
    'first': '2026-11', 'every': 1, 'to': comesBack ? mom : '', 'for': comesBack ? '' : mom,
    'via': via, 'category': comesBack ? '' : 'elders.monthly', //
  });
  Future<Entry> give(int n, {String cat = 'people', String? date, String month = ''}) => f.addEntry(
    kind: 'Expense',
    amount: n,
    date: date == null ? p.now : readDay(date)!,
    what: 'Given to Mom',
    from: acc('Bank').id,
    person: f.me!.id,
    forWhom: mom,
    month: month.isEmpty ? monthKey(p.now) : month,
    parts: [Part(cat, n)],
  );

  setUp(() async {
    p = TestPhone();
    f = p.family;
    on('2026-11-01');
    await f.load();
    await f.start('Ravi');
    await f.addAccount('Bank', AccountType.bank, f.me!.id, 100000);
    await f.addAccount('Cash', AccountType.cash, f.me!.id, 8000);
    await f.setBudget('2026-11', 30000);
    mom = await f.addOutsider('Mom', f.me!.id);
  });

  group('planned for someone outside the book', () {
    test('given for good: it leaves the bank, goes to no account and not in the budget', () async {
      await plan();
      final due = duesIn(f, '2026-11').single;
      expect([due.stand, due.left], [Stand.planned, 5000]);
      final e = await due.paying().save(f);
      expect([e.isExpense, f.titleOf(e), e.to, e.forWhom], [true, 'For Mom', '', mom]);
      expect([has('Bank'), has('Cash'), has('Mom')], [95000, 8000, 0]);
      expect([f.use('2026-11').used, e.month], [0, outsideBudget]);
      expect(duesIn(f, '2026-11').single.stand, Stand.paid);
      expect(f.givenTo(mom, DateTime(2026, 11)), 5000);
      // The next month waits again.
      expect(duesIn(f, '2026-12').single.stand, Stand.planned);
    });

    test('in cash: the entry says so', () async {
      await plan(via: 'cash');
      final e = await duesIn(f, '2026-11').single.paying().save(f);
      expect(f.titleOf(e), 'For Mom, in cash');
    });

    test('it comes back: it is lent, and still our money', () async {
      await plan(comesBack: true);
      final e = await duesIn(f, '2026-11').single.paying().save(f);
      expect([e.isTransfer, has('Bank'), has('Mom')], [true, 95000, 5000]);
      expect([f.givenTo(mom, DateTime(2026)), f.outsiderOf(f.plans.single)], [0, mom]);
    });

    test('a word typed over in the sheet means by bank', () {
      final p = Planned(Rec(Tab.plans, 'x', const {'for': 'm', 'via': 'pigeon'}, at: 1, by: 'x'));
      expect([p.via, p.isCash], [Via.bank, false]);
    });
  });

  test('extra money uses the budget, and only the last 12 months are added up', () async {
    await give(2000);
    await give(700, date: '2025-10-31', month: outsideBudget);
    await give(300, date: '2026-10-31', month: outsideBudget);
    // Spent for her in a shop, and something that is not for her.
    for (final who in [mom, everyone]) {
      await f.addEntry(
        kind: 'Expense',
        amount: 450,
        date: p.now,
        what: 'Medicine',
        from: acc('Cash').id,
        person: f.me!.id,
        forWhom: who,
        month: '2026-11',
        parts: const [Part('health.medicine', 450)],
      );
    }
    expect(f.use('2026-11').used, 2900);
    expect(f.givenTo(mom, DateTime(2026, 11)), 2450);
    expect(f.givenTo(mom, DateTime(2025, 11, 2)), 2750);
    expect(f.entriesWith(mom).length, 4);
  });

  test('a loan that she never pays back counts as given, once', () async {
    await f.addEntry(
      kind: 'Transfer',
      amount: 3000,
      date: p.now,
      from: acc('Bank').id,
      to: mom,
      person: f.me!.id,
      month: '2026-11',
    );
    expect([f.givenTo(mom, DateTime(2026)), has('Mom')], [0, 3000]);
    await f.addEntry(
      kind: 'Expense',
      amount: 3000,
      date: p.now,
      from: mom,
      person: f.me!.id,
      forWhom: mom,
      month: outsideBudget,
      parts: const [Part('people.notback', 3000)],
    );
    expect([f.givenTo(mom, DateTime(2026)), has('Mom')], [3000, 0]);
  });

  test('the category follows the person', () async {
    expect(f.giftCategory(everyone), 'people');
    expect(f.giftCategory(mom), 'people');
    expect(f.giftCategory(mom, planned: true), 'elders.monthly');
    await plan();
    expect(f.giftCategory(mom), 'elders.extra');
    await duesIn(f, '2026-11').single.paying().save(f);
    expect(f.giftCategory(mom), 'elders.extra');
    p.later();
    await give(100, cat: 'health.hospital');
    expect(f.giftCategory(mom), 'health.hospital');
    await f.removeCategory(Category(f.find(Tab.lists, 'health.hospital')!));
    expect(f.giftCategory(mom), 'elders.extra');
    // Another person is not touched by what Mom gets.
    expect(f.giftCategory(await f.addOutsider('Uncle', f.me!.id)), 'people');
  });

  test('someone with entries or plans can\'t be removed, and keeps their name after', () async {
    expect(f.accountIsUsed(mom), false);
    await plan();
    expect(f.accountIsUsed(mom), true);
    await f.removePlan(f.plans.single);
    expect(f.accountIsUsed(mom), false);
    await give(100);
    expect(f.accountIsUsed(mom), true);
    await f.removeAccount(acc('Mom'));
    expect([f.person(mom), f.outsiders.length, f.isOutsider(mom)], ['Mom', 0, true]);
  });

  group('the pages', () {
    testWidgets('planning for Dad: add him, no account of ours to choose, tick it off', (t) async {
      on('2026-11-02');
      await p.show(t, size: const Size(390, 1500));
      await tap(t, 'Planned payments');
      await tap(t, 'Plan a payment');
      // Ravi is alone in the book, so nobody in it can get money.
      expect(find.text('Money for someone who is in this book'), findsNothing);
      await tap(t, 'Money for parents or relatives who are not in this book');
      await tap(t, 'Save');
      expect(find.text('Choose who gets the money.'), findsOneWidget);
      await tap(t, 'To whom');
      expect([find.text('Mom').evaluate().length, find.text('Bank').evaluate().length], [1, 0]);
      await tap(t, 'Add a person');
      await t.enterText(field('Their name'), 'Dad');
      await tap(t, find.widgetWithText(FilledButton, 'Done').last);
      // The name and the category come by themselves.
      expect(find.text('For Dad'), findsOneWidget);
      expect(find.text('Parents and elders: Monthly support'), findsOneWidget);
      await t.enterText(field('Amount each time'), '4000');
      await t.enterText(field('On day'), '3');
      await t.pumpAndSettle();
      await tap(t, 'Paid from');
      await tap(t, find.text('Bank').last);
      await tap(t, 'They get it');
      await tap(t, 'In cash');
      await tap(t, 'Save');
      final plan = f.plans.single;
      expect(
        [f.person(plan.forWhom), plan.to, plan.via, plan.category, plan.name],
        ['Dad', '', Via.cash, 'elders.monthly', 'For Dad'],
      );
      await tap(t, 'For Dad');
      expect(
        find.text(
          'Every month, for Dad. In cash. Parents and elders: Monthly support. Not in the budget.',
        ),
        findsOneWidget,
      );
      await tap(t, 'I gave it');
      expect([has('Bank'), f.use('2026-11').used], [96000, 0]);
      await tap(t, 'For Dad');
      await tap(t, 'See all for Dad');
      expect(find.byType(OutsiderPage), findsOneWidget);
      expect(shownText(t).contains(RegExp(r'₹\d')), false);
      await tap(t, 'Show');
      expect(shownText(t), contains('In November ₹4,000'));
      expect(find.text('For Dad, in cash'), findsOneWidget);
      await p.close(t);
    });

    testWidgets('a plan begun on her own page has her name and a category', (t) async {
      await p.show(t, size: const Size(390, 1500));
      await tap(t, 'Accounts and income');
      await tap(t, find.textContaining('Mom'));
      await tap(t, 'Plan money for them');
      expect(find.text('For Mom'), findsOneWidget);
      expect(find.text('Parents and elders: Monthly support'), findsOneWidget);
      await tap(t, 'Comes back');
      await tap(t, 'Yes, they pay it back');
      expect(find.text('Parents and elders: Monthly support'), findsNothing);
      // How they get it is kept only for what is given for good.
      expect(find.text('They get it'), findsNothing);
      await p.close(t);
    });

    testWidgets('a plan for her can be changed to money that comes back, and again', (t) async {
      await plan();
      await p.show(t, size: const Size(390, 1500));
      await tap(t, 'Planned payments');
      Future<void> comesBack(String say) async {
        await tap(t, 'For Mom');
        await tap(t, 'Change this plan');
        await tap(t, 'Comes back');
        await tap(t, say);
        await tap(t, 'Save');
      }

      await comesBack('Yes, they pay it back');
      var now = f.plans.single;
      expect([now.to, now.forWhom, now.category], [mom, '', '']);
      await tap(t, 'For Mom');
      expect(
        find.text('Every month, lent to Mom. It comes back, so it is still our money.'),
        findsOneWidget,
      );
      // Typing it in by hand is also lending, not a move between our accounts.
      await tap(t, 'Another amount, account or date');
      expect(find.text('Lend to someone, it comes back'), findsOneWidget);
      await tap(t, find.byType(BackButton));
      await comesBack('No, it is given for good');
      expect(find.text('Choose a category.'), findsNothing);
      now = f.plans.single;
      expect([now.to, now.forWhom, now.category], ['', mom, 'elders.monthly']);
      await p.close(t);
    });

    testWidgets('her own page: give, lend, paid back and given up', (t) async {
      await plan();
      await p.show(t, size: const Size(390, 1800));
      await tap(t, 'Accounts and income');
      await tap(t, find.textContaining('Mom'));
      await tap(t, 'Give money');
      expect(find.text('Parents and elders: Extra money'), findsOneWidget);
      await keys(t, '1500');
      await tap(t, 'They get it');
      await tap(t, 'We pay a bill or shop for them');
      await tap(t, 'Note');
      await t.enterText(field('Shop or note'), 'hospital');
      await tap(t, find.widgetWithText(FilledButton, 'Done').last);
      await tap(t, 'Save');
      expect(find.text('₹28,500 is left in the November budget.'), findsOneWidget);
      await tap(t, 'Done');
      expect(f.titleOf(f.entries.first), 'Paid for Mom, hospital');
      expect(find.text('They paid back'), findsNothing);

      p.later();
      await tap(t, 'Lend, it comes back');
      await keys(t, '2000');
      await tap(t, 'Save');
      await tap(t, 'Done');
      expect([has('Mom'), f.use('2026-11').used], [2000, 1500]);

      p.later();
      await tap(t, 'They paid back');
      await keys(t, '500');
      await tap(t, 'Save');
      await tap(t, 'Done');
      expect(has('Mom'), 1500);

      p.later();
      await tap(t, 'They will not pay it back');
      expect(find.text('₹1,500'), findsOneWidget);
      await tap(t, 'Save');
      await tap(t, 'Done');
      expect([has('Mom'), f.givenTo(mom, DateTime(2026, 11))], [0, 3000]);
      await tap(t, 'Show');
      expect(shownText(t), contains('Owes us nothing'));
      expect(shownText(t), contains('In November ₹3,000'));
      await p.close(t);
    });

    testWidgets('from cash it is given in cash, and another person changes the words', (t) async {
      await f.addOutsider('Uncle', f.me!.id);
      await p.show(t, size: const Size(390, 1500));
      await tap(t, find.byIcon(Icons.add));
      await tap(t, 'Transfer');
      await tap(t, 'Give to someone, it does not come back');
      await keys(t, '200');
      await tap(t, 'To whom');
      await tap(t, 'Mom');
      await tap(t, 'Paid from');
      await tap(t, find.text('Cash').last);
      expect(find.text('In cash'), findsOneWidget);
      await tap(t, 'Save');
      await tap(t, 'Done');
      expect(f.titleOf(f.entries.single), 'Given to Mom in cash');

      await tap(t, 'Latest spending');
      await tap(t, 'Given to Mom in cash');
      await tap(t, 'Change');
      await tap(t, 'Paid for');
      await tap(t, 'Uncle');
      await tap(t, 'Save the change');
      final e = f.entries.single;
      expect([f.titleOf(e), f.person(e.forWhom)], ['Given to Uncle in cash', 'Uncle']);
      await p.close(t);
    });

    testWidgets('an everyday expense can be for her, and the list says so', (t) async {
      await p.show(t, size: const Size(390, 1500));
      await tap(t, find.byIcon(Icons.add));
      await keys(t, '450');
      await tap(t, 'Category');
      await tap(t, 'Groceries');
      await tap(t, 'Milk and curd');
      await tap(t, 'Paid for');
      await tap(t, 'Mom');
      await tap(t, 'Save');
      await tap(t, 'Done');
      await tap(t, 'Latest spending');
      expect(find.textContaining('For Mom'), findsOneWidget);
      expect(f.givenTo(mom, DateTime(2026, 11)), 450);
      await p.close(t);
    });
  });

  group('a loan on the page with all accounts', () {
    const top = 'What we have, minus what is due now';

    Future<void> loan({int monthly = 9000, String autoFrom = ''}) => f.addAccount(
      'Car loan',
      AccountType.loan,
      f.me!.id,
      300000,
      facts: {
        'monthly': monthly, 'payDay': monthly == 0 ? 0 : 5, 'until': monthly == 0 ? '' : '2029-10',
        'autoFrom': autoFrom, //
      },
    );
    Future<void> pay() async {
      await duesIn(f, monthKey(p.now)).firstWhere((d) => d.stand.isOpen).paying().save(f);
    }

    /// Opens the page and shows the amounts.
    Future<String> look(WidgetTester t) async {
      await p.show(t, size: const Size(390, 1500));
      await tap(t, 'Accounts and income');
      expect(find.text(top), findsOneWidget);
      expect(shownText(t).contains(RegExp(r'₹\d')), false);
      await tap(t, 'Show');
      return shownText(t);
    }

    testWidgets('not paid: only this month\'s payment is taken off', (t) async {
      await loan();
      final s = await look(t);
      expect(s, contains('${rupees(108000 - 9000)}\n'));
      expect(s, isNot(contains('3,00,000')));
      expect(s, contains('Pay it by 5 November. 36 months left'));
      expect(s, contains('Loans, still to pay for November'));
      expect(find.text('Planned'), findsOneWidget);

      // The whole balance is one tap away.
      await tap(t, 'Car loan');
      expect(shownText(t), contains('₹3,00,000'));
      await p.close(t);
    });

    testWidgets('paid: nothing is taken off any more, and it says paid', (t) async {
      await loan(autoFrom: acc('Bank').id);
      await pay();
      final s = await look(t);
      expect(has('Bank'), 91000);
      // The bank has less, and the same is not taken off a second time.
      expect(s, contains('₹99,000\n'));
      expect(s, contains('Paid for November'));
      expect(find.text('Paid'), findsOneWidget);
      // What was paid. Nothing is left of the loans, and Mom owes us nothing.
      expect([find.text('₹9,000').evaluate().length, find.text('₹0').evaluate().length], [1, 3]);
      await p.close(t);
    });

    testWidgets('not paid last month either: both months are taken off', (t) async {
      await loan();
      on('2026-12-02');
      final s = await look(t);
      expect(s, contains('₹90,000\n'));
      expect(s, contains('Not paid for November and December'));
      expect(find.text('Late'), findsOneWidget);
      await p.close(t);
    });

    testWidgets('without a monthly payment it takes nothing off, and says why', (t) async {
      await loan(monthly: 0);
      final s = await look(t);
      expect(s, contains('₹1,08,000\n'));
      expect(s, contains('The monthly payment is not typed yet'));
      await p.close(t);
    });

    testWidgets('without a loan the page does not speak of loans', (t) async {
      final s = await look(t);
      expect(s, contains('₹1,08,000\n'));
      expect(s.toLowerCase(), isNot(contains('loan')));
      await p.close(t);
    });
  });
}
