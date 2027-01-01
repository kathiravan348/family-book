/// Credit card bills and loans: the numbers, the family's sheets, the pages.
library;

import 'package:family_book/dues.dart';
import 'package:family_book/family.dart';
import 'package:family_book/money.dart';
import 'package:family_book/records.dart';
import 'package:family_book/ui/dues.dart';
import 'package:family_book/ui/planned.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Tab;

import 'fake_google.dart';
import 'home_family.dart';
import 'screens_test.dart' show tap, field, keys;

void main() {
  setUpAll(loadFonts);

  late TestPhone p;
  late Family f;
  Account acc(String name) => f.accounts.firstWhere((a) => a.name == name);
  CardNow card() => CardNow(f, acc('Card'));
  LoanNow loan() => LoanNow(f, acc('Loan'));
  DateTime day(String s) => readDay(s)!;
  void on(String s) => p.now = day(s).add(const Duration(hours: 9));

  Future<Entry> swipe(String date, int n) => f.addEntry(
    kind: 'Expense',
    amount: n,
    date: day(date),
    from: acc('Card').id,
    person: f.me!.id,
    month: date.substring(0, 7),
    parts: [Part('groceries', n)],
  );
  Future<Entry> pay(String to, String date, int n) => f.addEntry(
    kind: 'Transfer',
    amount: n,
    date: day(date),
    from: acc('Bank').id,
    to: acc(to).id,
    person: f.me!.id,
    month: date.substring(0, 7),
  );
  Future<void> change(String name, Map<String, Object?> facts) => f.changeAccount(
    acc(name),
    name: name,
    person: f.me!.id,
    balance: -f.balances()[acc(name).id]!,
    facts: facts,
  );

  /// A card with nothing used on 1 November, billed on the 15th, paid by the 5th.
  setUp(() async {
    p = TestPhone();
    f = p.family;
    on('2026-11-01');
    await f.load();
    await f.start('Ravi');
    await f.addAccount('Bank', AccountType.bank, f.me!.id, 200000);
    await f.addAccount(
      'Card',
      AccountType.card,
      f.me!.id,
      0,
      facts: {'limit': 50000, 'billDay': 15, 'payDay': 5},
    );
    await f.addAccount(
      'Loan',
      AccountType.loan,
      f.me!.id,
      240000,
      facts: {'monthly': 10000, 'payDay': 5, 'until': '2028-12'},
    );
  });

  group('days', () {
    test('a day that a month does not have is its last day', () {
      expect(dayIn('2027-02', 31), DateTime(2027, 2, 28));
      expect(dayIn('2028-02', 30), DateTime(2028, 2, 29));
      expect(dayAfter(DateTime(2027, 2, 28), 31), DateTime(2027, 3, 31));
      expect(dayUpTo(DateTime(2027, 3, 30), 31), DateTime(2027, 2, 28));
      expect(dayUpTo(DateTime(2027, 1, 14), 15), DateTime(2026, 12, 15));
      expect(dayUpTo(DateTime(2027, 1, 15), 15), DateTime(2027, 1, 15));
      expect(dayAfter(DateTime(2026, 12, 15), 5), DateTime(2027, 1, 5));
      expect(dayAfter(DateTime(2026, 12, 1), 20), DateTime(2026, 12, 20));
      expect(dayAfter(DateTime(2026, 12, 15), 15), DateTime(2027, 1, 15));
    });

    test('months between two months', () {
      expect(monthsBetween('2026-12', '2027-01'), 1);
      expect(monthsBetween('2027-01', '2026-12'), -1);
      expect(addMonths('2026-12', 23), '2028-11');
      expect(shortDay(DateTime(2027, 1, 5), DateTime(2026, 12, 18)), '5 January 2027');
    });
  });

  group('a card', () {
    test('from swipe to bill to paid', () async {
      on('2026-11-10');
      await swipe('2026-11-10', 3000);
      on('2026-11-14');
      expect([card().made, card().next], [day('2026-10-15'), day('2026-11-15')]);

      // The bill is made. What comes after it is in progress.
      on('2026-11-20');
      await swipe('2026-11-15', 1000);
      await swipe('2026-11-16', 700);
      var c = card();
      expect([c.made, c.due, c.next], [day('2026-11-15'), day('2026-12-05'), day('2026-12-15')]);
      expect(
        [c.billed, c.paid, c.left, c.fresh, c.used, c.free],
        [4000, 0, 4000, 700, 4700, 45300],
      );
      expect(c.stand, Stand.toPay);

      await pay('Card', '2026-11-25', 1500);
      c = card();
      expect([c.billed, c.paid, c.left, c.fresh, c.used], [4000, 1500, 2500, 700, 3200]);
      expect(c.stand, Stand.partly);

      on('2026-12-05');
      expect(card().stand, Stand.partly, reason: 'the last day to pay is not late yet');
      on('2026-12-06');
      expect(card().stand, Stand.late);

      await pay('Card', '2026-12-06', 2500);
      c = card();
      expect([c.billed, c.paid, c.left, c.fresh, c.used], [4000, 4000, 0, 700, 700]);
      expect(c.stand, Stand.paid);

      // The next bill has only what is new.
      on('2026-12-15');
      c = card();
      expect([c.made, c.billed, c.left, c.fresh], [day('2026-12-15'), 700, 700, 0]);
    });

    test('what was not paid comes again on the next bill', () async {
      await swipe('2026-11-10', 3000);
      await pay('Card', '2026-11-20', 1000);
      await swipe('2026-11-30', 500);
      on('2026-12-20');
      final c = card();
      expect([c.billed, c.paid, c.left, c.stand], [2500, 0, 2500, Stand.toPay]);
    });

    test('paid on the day of the bill: it is paid, not gone', () async {
      await swipe('2026-11-10', 3000);
      await pay('Card', '2026-11-15', 3000);
      on('2026-11-15');
      final c = card();
      expect([c.billed, c.paid, c.left, c.fresh, c.stand], [3000, 3000, 0, 0, Stand.paid]);
    });

    test('paid more than the bill: the rest is taken off what is in progress', () async {
      await swipe('2026-11-10', 3000);
      await swipe('2026-11-20', 900);
      await pay('Card', '2026-11-21', 3500);
      on('2026-11-22');
      final c = card();
      expect([c.left, c.fresh, c.used, c.stand], [0, 400, 400, Stand.paid]);
      await pay('Card', '2026-11-22', 1000);
      expect([card().left, card().fresh, card().used], [0, 0, 0]);
      expect(card().free, 50000);
    });

    test('nothing on the bill, and over the limit', () async {
      on('2026-11-20');
      expect([card().billed, card().stand], [0, Stand.nothing]);
      await swipe('2026-11-20', 51000);
      expect([card().used, card().free], [51000, -1000]);
    });

    test('cash taken from the card, and a deleted entry', () async {
      await f.addAccount('Cash', AccountType.cash, f.me!.id, 0);
      await f.addEntry(
        kind: 'Transfer',
        amount: 2000,
        date: day('2026-11-12'),
        from: acc('Card').id,
        to: acc('Cash').id,
        person: f.me!.id,
        month: '2026-11',
      );
      final e = await swipe('2026-11-13', 500);
      on('2026-11-20');
      expect(card().billed, 2500);
      await f.removeEntry(e);
      expect([card().billed, card().used], [2000, 2000]);
    });

    test('a card the app got to know after its last bill', () async {
      on('2026-11-20');
      await f.addAccount(
        'New',
        AccountType.card,
        f.me!.id,
        8000,
        facts: {'limit': 50000, 'billDay': 15, 'payDay': 5},
      );
      CardNow now() => CardNow(f, acc('New'));
      expect([now().stand, now().billed, now().used], [Stand.unknown, null, 8000]);

      await f.setBill(acc('New'), day('2026-11-15'), 6000);
      expect([now().stand, now().left, now().fresh, now().used], [Stand.toPay, 6000, 2000, 8000]);
      expect(now().missing, 0);

      await pay('New', '2026-11-28', 6000);
      expect([now().stand, now().left, now().fresh, now().used], [Stand.paid, 0, 2000, 2000]);

      // The next bill the app adds up by itself.
      on('2026-12-16');
      expect([now().billed, now().typed, now().stand], [2000, false, Stand.toPay]);
    });

    test('the bank\'s bill says less: the rest is in progress', () async {
      await swipe('2026-11-10', 3000);
      await swipe('2026-11-15', 1000);
      on('2026-11-20');
      await f.setBill(acc('Card'), day('2026-11-15'), 3000);
      final c = card();
      expect(
        [c.typed, c.billed, c.left, c.fresh, c.used, c.missing],
        [true, 3000, 3000, 1000, 4000, 0],
      );
      await f.setBill(acc('Card'), day('2026-11-15'), null);
      expect([card().typed, card().billed], [false, 4000]);
    });

    test('the bank\'s bill says more: the app says how much is missing', () async {
      await swipe('2026-11-10', 3000);
      on('2026-11-20');
      await f.setBill(acc('Card'), day('2026-11-15'), 3120);
      expect([card().missing, card().left, card().used], [120, 3120, 3120]);
      await pay('Card', '2026-11-21', 3120);
      expect([card().stand, card().left, card().missing], [Stand.paid, 0, 120]);
      await swipe('2026-11-15', 120);
      expect([card().missing, card().used, card().fresh], [0, 0, 0]);
    });

    test('auto debit: in progress from the last day to pay', () async {
      await change('Card', {'autoFrom': acc('Bank').id});
      await swipe('2026-11-10', 3000);
      on('2026-12-04');
      expect(card().stand, Stand.toPay);
      expect(aboutCard(card(), p.now), 'auto debit on 5 December');
      on('2026-12-05');
      expect(card().stand, Stand.taking);
      await billOf(card())!.paying(taken: true).save(f);
      expect([card().stand, card().used, card().paid], [Stand.paid, 0, 3000]);
    });

    test('without a bill day: only what is used', () async {
      await change('Card', {'limit': 0, 'billDay': 0, 'payDay': 0});
      await swipe('2026-11-10', 3000);
      expect([card().used, card().made, card().stand], [3000, null, Stand.unknown]);
    });

    test('without a last day to pay it is never late', () async {
      await change('Card', {'payDay': 0});
      await swipe('2026-11-10', 3000);
      on('2026-12-14');
      expect([card().due, card().stand], [null, Stand.toPay]);
      expect(aboutCard(card(), p.now), 'bill to pay');
    });
  });

  group('a loan', () {
    test('this month, paid in two parts, and then the next month', () async {
      on('2026-11-03');
      var l = loan();
      expect(
        [l.month, l.months, l.last, l.toPay, l.stand],
        ['2026-11', 26, '2028-12', 10000, Stand.planned],
      );
      expect([l.due, l.whole, l.left], [day('2026-11-05'), 260000, 240000]);

      await pay('Loan', '2026-11-03', 4000);
      l = loan();
      expect(
        [l.toPay, l.stand, l.months, l.whole, l.left],
        [6000, Stand.partly, 26, 256000, 236000],
      );
      on('2026-11-06');
      expect(loan().stand, Stand.late);

      await pay('Loan', '2026-11-06', 6000);
      l = loan();
      expect([l.done, l.month, l.months, l.toPay, l.paid], [true, '2026-12', 25, 10000, 0]);
      expect([l.due, l.stand], [day('2026-12-05'), Stand.planned]);
      on('2026-12-05');
      expect(loan().stand, Stand.toPay, reason: 'on the day itself');
    });

    test('a loan written down after this month\'s day starts with the next month', () async {
      on('2026-11-20');
      await f.addAccount(
        'New',
        AccountType.loan,
        f.me!.id,
        50000,
        facts: {'monthly': 5000, 'payDay': 5},
      );
      final l = LoanNow(f, acc('New'));
      expect(
        [l.month, l.stand, l.months, l.exact, l.last],
        ['2026-12', Stand.planned, 10, false, '2027-09'],
      );
    });

    test('without the months left, the balance is shared out', () async {
      await change('Loan', {'until': ''});
      expect([loan().months, loan().exact], [24, false]);
      await pay('Loan', '2026-11-01', 4000);
      expect(loan().months, 24);
      await pay('Loan', '2026-11-01', 6000);
      expect(loan().months, 23);
    });

    test('the last payment, and after it', () async {
      on('2028-12-02');
      await pay('Loan', '2028-11-05', 10000);
      expect([loan().months, loan().stand], [1, Stand.planned]);
      await pay('Loan', '2028-12-02', 10000);
      expect([loan().months, loan().toPay, loan().stand, loan().whole], [0, 0, Stand.nothing, 0]);
      on('2029-01-09');
      expect([loan().months, loan().stand], [0, Stand.nothing]);
    });

    test('the last payment without interest is not more than what is left', () async {
      await change('Loan', {'until': ''});
      await pay('Loan', '2026-10-31', 1); // before the app knew it
      on('2026-12-01');
      await pay('Loan', '2026-11-05', 233000);
      expect([loan().left, loan().months, loan().toPay], [7000, 1, 7000]);
    });

    test('last month\'s payment that nobody wrote down stays open', () async {
      on('2026-12-02');
      var l = loan();
      expect([l.month, l.stand, l.months], ['2026-11', Stand.late, 26]);
      // Its own button knows the month, also when it is paid later.
      final e = await paymentOf(f, l, '2026-11')!.paying().save(f);
      expect([monthKey(e.date), e.id], ['2026-12', 'due-${acc('Loan').id}-2026-11']);
      l = loan();
      expect([l.month, l.stand, l.paid, l.done], ['2026-12', Stand.planned, 0, false]);
    });

    test('auto debit: planned, in progress on its day, then paid', () async {
      await change('Loan', {'autoFrom': acc('Bank').id});
      on('2026-11-04');
      expect(loan().stand, Stand.planned);
      on('2026-11-05');
      expect(loan().stand, Stand.taking);
      on('2026-11-09');
      expect(loan().stand, Stand.taking, reason: 'the app can\'t know, so it is never called late');
      final before = f.balances()[acc('Bank').id]!;
      final e = await paymentOf(f, loan(), '2026-11')!.paying(taken: true).save(f);
      expect([e.kind, e.amount, e.date], ['Transfer', 10000, day('2026-11-05')]);
      expect(f.balances()[acc('Bank').id], before - 10000);
      expect([loan().month, loan().left, loan().done], ['2026-12', 230000, true]);
      await f.removeEntry(e);
      expect([loan().month, loan().stand], ['2026-11', Stand.taking]);
      final again = await paymentOf(f, loan(), '2026-11')!.paying(taken: true).save(f);
      expect(again.id, endsWith('2026-11-2'));
      expect(loan().month, '2026-12');
    });

    test('without a monthly payment: only the balance', () async {
      await change('Loan', {'monthly': 0, 'payDay': 0, 'until': ''});
      expect([loan().left, loan().months, loan().stand], [240000, null, Stand.unknown]);
    });
  });

  group('planned payments', () {
    Future<void> plan(String name, int amount, int on, [Map<String, Object?> more = const {}]) =>
        f.savePlan({
          'name': name, 'amount': amount, 'day': on, 'from': acc('Bank').id, 'category': 'rent',
          'person': f.me!.id, 'first': '2026-11', 'every': 1, 'auto': '', 'until': '', ...more, //
        });
    Due one(String name, [String month = '2026-11']) =>
        duesIn(f, month).firstWhere((d) => d.name == name);

    test('rent: planned, to pay, late, paid, and never in the budget', () async {
      await f.setBudget('2026-11', 30000);
      await plan('Rent', 15000, 5);
      on('2026-11-03');
      expect([one('Rent').stand, one('Rent').left], [Stand.planned, 15000]);
      expect(whenDue(one('Rent'), p.now), 'Pay it by 5 November');
      on('2026-11-05');
      expect(one('Rent').stand, Stand.toPay);
      on('2026-11-06');
      expect(one('Rent').stand, Stand.late);
      final e = await one('Rent').paying().save(f);
      expect(
        [e.kind, e.month, e.what, e.date],
        ['Expense', outsideBudget, 'Rent', day('2026-11-06')],
      );
      expect([one('Rent').stand, one('Rent').left, one('Rent').paid], [Stand.paid, 0, 15000]);
      expect([f.use('2026-11').used, f.use('2026-11').left], [0, 30000]);
      expect(f.spentOn('2026-11'), isEmpty);
      expect(f.balances()[acc('Bank').id], 185000);
      expect(one('Rent', '2026-12').stand, Stand.planned);
    });

    test('auto debit from the bank: never late, dated on its day', () async {
      await plan('Netflix', 649, 10, {'auto': 'yes'});
      on('2026-11-09');
      expect(one('Netflix').stand, Stand.planned);
      on('2026-11-13');
      expect(one('Netflix').stand, Stand.taking);
      final e = await one('Netflix').paying(taken: true).save(f);
      expect([e.date, one('Netflix').stand], [day('2026-11-10'), Stand.paid]);
    });

    test('a bill that comes to another amount is paid all the same', () async {
      await plan('Power', 1500, 20);
      on('2026-11-20');
      final d = one('Power');
      await f.addEntry(
        id: d.paying().id(f),
        kind: 'Expense',
        amount: 1320,
        date: p.now,
        from: acc('Bank').id,
        person: f.me!.id,
        month: outsideBudget,
        parts: const [Part('bills', 1320)],
      );
      expect([one('Power').stand, one('Power').paid, one('Power').left], [Stand.paid, 1320, 0]);
    });

    test('money for someone in the family moves to their account and is not spent', () async {
      await f.addAccount('Priya\'s bank', AccountType.bank, f.me!.id, 0);
      await plan('For Priya', 10000, 1, {'to': acc('Priya\'s bank').id, 'category': ''});
      final e = await one('For Priya').paying().save(f);
      expect([e.kind, f.titleOf(e)], ['Transfer', 'For Priya']);
      expect(f.balances()[acc('Priya\'s bank').id], 10000);
      expect([one('For Priya').stand, f.use('2026-11').used], [Stand.paid, 0]);
    });

    test('how often, from when and until when', () async {
      await plan('Insurance', 9000, 15, {'every': 12});
      await plan('School', 4000, 15, {'every': 3, 'until': '2027-05'});
      Iterable<String> months(String name) => [
        for (var i = -1; i < 14; i++)
          if (f.plans.firstWhere((x) => x.name == name).isIn(addMonths('2026-11', i)))
            addMonths('2026-11', i),
      ];
      expect(months('Insurance'), ['2026-11', '2027-11']);
      expect(months('School'), ['2026-11', '2027-02', '2027-05']);
    });

    test('what is open from last month comes first; what was paid is gone', () async {
      await plan('Rent', 15000, 28);
      await plan('Phone', 500, 27);
      on('2026-11-27');
      await one('Phone').paying().save(f);
      await pay('Loan', '2026-11-05', 10000);
      on('2026-12-02');
      final all = duesIn(f, '2026-12');
      expect(
        [for (final d in all) (d.name, d.month, d.stand)],
        [
          ('Rent', '2026-11', Stand.late),
          ('Loan', '2026-12', Stand.planned),
          ('Phone', '2026-12', Stand.planned),
          ('Rent', '2026-12', Stand.planned),
        ],
      );
      // Paid now, it still belongs to November, and December stays planned.
      await all.first.paying().save(f);
      expect(one('Rent', '2026-12').stand, Stand.planned);
      expect(duesIn(f, '2026-12').where((d) => d.month == '2026-11'), isEmpty);
    });

    test('loans and card bills are in the list of their month', () async {
      await swipe('2026-11-10', 3000);
      on('2026-11-20');
      expect([for (final d in duesIn(f, '2026-11')) (d.name, d.stand)], [('Loan', Stand.late)]);
      expect(
        [for (final d in duesIn(f, '2026-12')) (d.name, d.left, d.stand)],
        [('Card', 3000, Stand.toPay), ('Loan', 10000, Stand.planned)],
      );
      await pay('Loan', '2026-11-20', 10000);
      await pay('Card', '2026-11-20', 3000);
      expect([for (final d in duesIn(f, '2026-11')) (d.name, d.paid)], [('Loan', 10000)]);
      expect(
        [for (final d in duesIn(f, '2026-12')) (d.name, d.stand)],
        [('Loan', Stand.planned), ('Card', Stand.paid)],
      );
    });

    test('both this and last month\'s loan payment open: two lines', () async {
      on('2026-12-06');
      expect(
        [for (final d in duesIn(f, '2026-12')) (d.month, d.left, d.stand)],
        [('2026-11', 10000, Stand.late), ('2026-12', 10000, Stand.late)],
      );
    });

    test('Home counts them, without any amount', () async {
      expect(aboutDues(const [], 'November'), 'Rent, EMIs, subscriptions and bills');
      await plan('Rent', 15000, 5);
      expect(aboutDues(duesIn(f, '2026-11'), 'November'), '2 planned for November');
      on('2026-11-05');
      expect(aboutDues(duesIn(f, '2026-11'), 'November'), '2 to pay or check now');
      await one('Rent').paying().save(f);
      expect(aboutDues(duesIn(f, '2026-11'), 'November'), '1 to pay or check now');
      await pay('Loan', '2026-11-05', 10000);
      expect(aboutDues(duesIn(f, '2026-11'), 'November'), 'All paid for November');
    });

    test('an account that a plan or an auto debit needs can\'t be removed', () async {
      await f.addAccount('A', AccountType.bank, f.me!.id, 0);
      await f.addAccount('B', AccountType.bank, f.me!.id, 0);
      expect([f.accountIsUsed(acc('A').id), f.accountIsUsed(acc('B').id)], [false, false]);
      await plan('Rent', 1, 5, {'from': acc('A').id});
      await change('Card', {'autoFrom': acc('B').id});
      expect([f.accountIsUsed(acc('A').id), f.accountIsUsed(acc('B').id)], [true, true]);
      await f.removePlan(f.plans.single);
      expect(f.accountIsUsed(acc('A').id), false);
      await plan('For Priya', 1, 5, {'to': acc('A').id, 'category': ''});
      expect(f.accountIsUsed(acc('A').id), true, reason: 'it gets the money');
    });

    test('only adults plan', () async {
      final anu = await f.addMember('Anu', 'Child');
      await f.set('me', anu.id);
      expect(f.canPlan, false);
      await expectLater(plan('Rent', 1, 5), throwsStateError);
    });
  });

  test('impossible facts typed in the sheet count as empty', () {
    final a = Account(
      Rec(
        Tab.accounts,
        'x',
        {
          'name': 'X',
          'type': 'card',
          'date': '2026-11-01',
          'limit': -5,
          'billDay': 45,
          'payDay': 0,
          'until': 'soon', 'billedOn': 'x', 'monthly': -1, //
        },
        at: 1,
        by: '',
      ),
    );
    expect([a.limit, a.billDay, a.payDay, a.until, a.monthly], [0, 0, 0, '', 0]);
  });

  group('the family\'s sheets', () {
    late FakeGoogle google;
    late TestPhone ravi, priya;
    String kept() => ravi.family.setting('keptSheet');
    List<List<Object?>> rows() => google.files[kept()]!['Accounts']!;

    /// As the version 1.0.5 made it: 12 columns, and an older mark.
    void asBefore() {
      final file = google.files[kept()]!;
      for (final r in file['Accounts']!) {
        if (r.length > 12) r.removeRange(12, r.length);
      }
      google.columns[kept()]!['Accounts'] = 12 + google.spare;
      file.remove('Planned payments');
      google.columns[kept()]!.remove('Planned payments');
      file['About']!.first[3] = '1';
    }

    setUp(() async {
      google = p.google;
      ravi = p;
      priya = TestPhone(google: google, account: 'priya@example.com');
      priya.now = p.now;
      await priya.family.load();
      await ravi.sync.startSheets('ravi@example.com');
      await ravi.sync.invite('Priya', 'Adult', 'priya@example.com');
      await priya.sync.join('priya@example.com');
      await ravi.sync.run();
    });
    tearDown(() => priya.family.store.close());

    test('the limit, the days and the bank\'s bill reach the other phone', () async {
      p.later();
      await f.setBill(acc('Card'), day('2026-10-15'), 1234);
      await ravi.sync.run();
      await priya.sync.run();
      final a = priya.family.accounts.firstWhere((a) => a.name == 'Card');
      expect(
        [a.limit, a.billDay, a.payDay, a.billed, a.billedOn],
        [50000, 15, 5, 1234, '2026-10-15'],
      );
      final l = priya.family.accounts.firstWhere((a) => a.name == 'Loan');
      expect([l.monthly, l.until, l.payDay], [10000, '2028-12', 5]);
      expect([ravi.sync.trouble, priya.sync.trouble], [null, null]);
      // A bank account has nothing in those columns.
      final bank = rows().firstWhere((r) => r.first == 'Bank');
      expect(bank.skip(12), everyElement(''));
      expect(rows().first.skip(12), [
        'Card limit', 'Bill comes on day', 'Pay by day', 'Last bill', 'Last bill of', //
        'Monthly payment', 'First month', 'Last month', 'Auto debit from', 'Auto debit id',
      ]);
    });

    for (final spare in [0, 14]) {
      test('a sheet from before gets the new columns once, with $spare to spare', () async {
        google.spare = spare;
        asBefore();
        // A new start of the app after the update.
        final again = TestPhone(google: google);
        again.now = p.now;
        await again.family.load();
        await again.sync.open(
          'ravi@example.com',
          (await again.sync.find('ravi@example.com')).single,
        );
        expect([again.sync.trouble, again.family.accounts.length], [null, 3]);
        expect(rows().first.length, Tab.accounts.cols.length);
        expect(rows().first[12], 'Card limit');
        expect(google.files[kept()]!['About']!.first[3], '3');
        expect(google.columns[kept()]!['Accounts'], spare == 0 ? 22 : 12 + spare);

        // The new tab is there, with its technical columns out of sight.
        final cols = Tab.plans.cols;
        expect(google.files[kept()]!['Planned payments']!.first, [for (final c in cols) c.title]);
        expect(google.hidden['${kept()} Planned payments'], {
          for (final (i, c) in cols.indexed)
            if (c.hidden) i,
        });
        google.calls.clear();
        await again.sync.run();
        expect(
          google.calls.where((c) => c.endsWith(':batchUpdate') && !c.contains('values')),
          isEmpty,
        );
        expect(google.calls.where((c) => c.contains('About')), isEmpty);
        await again.family.store.close();
      });
    }

    test('a sheet of version 1.0.6 gets the columns for people outside the book', () async {
      p.later();
      await f.savePlan({
        'name': 'Rent', 'amount': 15000, 'day': 1, 'from': acc('Bank').id, 'category': 'rent',
        'person': f.me!.id, 'first': '2026-11', 'every': 1, //
      });
      await ravi.sync.run();
      final file = google.files[kept()]!, plans = file['Planned payments']!;
      for (final r in plans) {
        if (r.length > 22) r.removeRange(22, r.length);
      }
      google.columns[kept()]!['Planned payments'] = 22;
      file['About']!.first[3] = '2';

      final again = TestPhone(google: google)..now = p.now;
      await again.family.load();
      await again.sync.open('ravi@example.com', (await again.sync.find('ravi@example.com')).single);
      expect([again.sync.trouble, again.family.plans.single.name], [null, 'Rent']);
      expect(google.columns[kept()]!['Planned payments'], Tab.plans.cols.length);
      expect(file['About']!.first[3], '3');

      again.later();
      final mom = await again.family.addOutsider('Mom', again.family.me!.id);
      await again.family.savePlan({
        'name': 'For Mom', 'amount': 5000, 'day': 2, 'from': acc('Bank').id,
        'category': 'elders.monthly', 'person': f.me!.id, 'first': '2026-11', 'every': 1,
        'for': mom, 'via': 'cash', //
      });
      await again.sync.run();
      await priya.sync.run();
      expect(
        [for (final c in plans.first.skip(22)) c],
        ['For', 'They get it', 'For id', 'They get it by'],
      );
      expect(plans.last.skip(22), ['Mom', 'In cash', mom, 'cash']);
      final got = priya.family.plans.last;
      expect([priya.family.person(got.forWhom), got.via, got.to], ['Mom', Via.cash, '']);
      await again.family.store.close();
    });

    test('two phones give an older sheet its new columns at the same moment', () async {
      asBefore();
      Future<TestPhone> updated(TestPhone old, String account) async {
        final x = TestPhone(google: google, account: account)..now = old.now;
        await x.family.load();
        for (final k in ['budgetSheet', 'keptSheet', 'familyId', 'email', 'me']) {
          await x.family.set(k, old.family.setting(k));
        }
        return x;
      }

      final a = await updated(ravi, 'ravi@example.com');
      final b = await updated(priya, 'priya@example.com');
      google.duringWidening = () async {
        google.duringWidening = null;
        await b.sync.run();
      };
      await a.sync.run();
      expect([a.sync.trouble, b.sync.trouble], [null, null]);
      expect([a.family.accounts.length, b.family.accounts.length], [3, 3]);
      await a.family.store.close();
      await b.family.store.close();
    });

    test('a plan reaches the other phone; both tick it off and it is paid once', () async {
      p.later();
      await f.savePlan({
        'name': 'Rent', 'amount': 15000, 'day': 1, 'from': acc('Bank').id, 'category': 'rent',
        'person': f.me!.id, 'first': '2026-11', 'every': 1, 'auto': 'yes', //
      });
      await ravi.sync.run();
      await priya.sync.run();
      final row = google.files[kept()]!['Planned payments']![1];
      expect(row.take(9), [
        'Rent',
        15000,
        1,
        'Every month',
        'Auto debit',
        'Bank',
        '',
        'Rent and loan interest',
        'Ravi', //
      ]);
      for (final x in [ravi, priya]) {
        x.later();
        await duesIn(x.family, '2026-11').first.paying(taken: true).save(x.family);
      }
      await ravi.sync.run();
      await priya.sync.run();
      await ravi.sync.run();
      for (final x in [ravi, priya]) {
        expect(x.family.entries.where((e) => e.isPlanned).length, 1);
        expect(x.family.balances()[acc('Bank').id], 185000);
        expect(duesIn(x.family, '2026-11').last.stand, Stand.paid);
      }
    });

    test('a phone with the earlier version changes the balance: the limit stays', () async {
      final i = rows().indexWhere((r) => r.first == 'Card');
      final at = DateTime(2026, 12, 1).toUtc().toIso8601String();
      // It writes only the 12 columns it knows.
      rows()[i][3] = -900;
      rows()[i][rows().first.indexOf('Changed at')] = at;
      await ravi.sync.run();
      expect([acc('Card').opening, acc('Card').limit, acc('Card').billDay], [-900, 50000, 15]);
    });

    test('a word in the limit does not hide the card, and no About tab is no trouble', () async {
      final i = rows().indexWhere((r) => r.first == 'Card');
      rows()[i][12] = 'one lakh';
      rows()[i][rows().first.indexOf('Changed at')] = DateTime(
        2026,
        12,
        1,
      ).toUtc().toIso8601String();
      google.files[kept()]!.remove('About');
      final again = TestPhone(google: google, account: 'priya@example.com')..now = p.now;
      await again.family.load();
      for (final k in ['budgetSheet', 'keptSheet', 'familyId', 'email', 'me']) {
        await again.family.set(k, priya.family.setting(k));
      }
      await again.sync.run();
      expect([again.sync.trouble, again.sync.unreadable], [null, 0]);
      expect(again.family.accounts.firstWhere((a) => a.name == 'Card').limit, 0);
      await again.family.store.close();
    });
  });

  group('the pages', () {
    Future<void> open(WidgetTester t, String name) async {
      await p.show(t, size: const Size(390, 1400));
      await tap(t, 'Accounts and income');
      await tap(t, find.textContaining(RegExp('^$name(\\s|\$)')).first);
    }

    testWidgets('a card: amounts covered, then shown, then paid', (t) async {
      await swipe('2026-11-10', 4000);
      await swipe('2026-11-18', 700);
      await pay('Loan', '2026-11-05', 10000);
      on('2026-11-20');
      await p.show(t, size: const Size(390, 1400));
      for (final s in ['Card', 'bill', '50,000', 'months']) {
        expect(find.textContaining(s), findsNothing, reason: 'Home says nothing about the card');
      }
      await tap(t, 'Accounts and income');
      expect(find.textContaining('pay the bill by 5 December'), findsOneWidget);
      expect(find.textContaining('25 months left'), findsOneWidget);
      await tap(t, find.textContaining(RegExp('^Card')).first);
      expect(find.text('Bill of 15 November'), findsOneWidget);
      expect(find.text('To pay'), findsOneWidget);
      expect(find.textContaining(RegExp(r'₹\d')), findsNothing);
      await tap(t, 'Show');
      for (final s in ['₹4,700', 'Limit ₹50,000', 'Free ₹45,300', 'Pay it by 5 December', '₹700']) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      await tap(t, 'I paid this bill');
      expect(find.text('Card'), findsOneWidget);
      expect(find.text('Bank'), findsOneWidget);
      await tap(t, 'Save');
      await tap(t, 'Done');
      expect(find.text('Paid'), findsNWidgets(2), reason: 'the sign and the line');
      expect(find.text('I paid this bill'), findsNothing);
      expect(f.balances()[acc('Card').id], -700);
      expect(f.use('2026-11').used, 4700, reason: 'paying a bill is not spending again');
      await p.close(t);
    });

    testWidgets('typing the bank\'s bill', (t) async {
      await swipe('2026-11-10', 4000);
      on('2026-11-20');
      await open(t, 'Card');
      await tap(t, 'Show');
      await tap(t, 'The bank\'s bill says another amount');
      await t.enterText(field('Total on the bank\'s bill'), '4250');
      await t.pumpAndSettle();
      await tap(t, 'Save');
      expect(find.text('Bill, as the bank says'), findsOneWidget);
      expect(find.textContaining('₹250 more than your entries'), findsOneWidget);
      await tap(t, 'The bank\'s bill says another amount');
      await tap(t, 'Add it up from the entries again');
      expect(find.text('Bill generated'), findsOneWidget);
      await p.close(t);
    });

    testWidgets('a loan: the month, and what is left', (t) async {
      on('2026-11-03');
      await open(t, 'Loan');
      await tap(t, 'Show');
      for (final s in [
        'November payment',
        '₹2,40,000',
        '26 months left',
        'Until December 2028',
        '₹2,60,000',
      ]) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      await tap(t, 'I paid for November');
      await tap(t, 'Save');
      await tap(t, 'Done');
      expect(find.text('25 months left'), findsOneWidget);
      expect(find.text('December payment'), findsOneWidget);
      expect(find.text('₹2,30,000'), findsOneWidget);
      await p.close(t);
    });

    testWidgets('an adult adds a card and a loan with all their facts', (t) async {
      on('2026-11-20');
      await p.show(t, size: const Size(390, 1400));
      await tap(t, 'Accounts and income');
      await tap(t, 'Add an account');
      await tap(t, 'Type');
      await tap(t, find.text('Loan we owe').last);
      await t.enterText(find.byType(TextField).first, 'Car');
      await t.enterText(field('Left to pay now'), '300000');
      await t.enterText(field('Months left to pay'), '36');
      await t.pumpAndSettle();
      await tap(t, 'Save');
      expect(find.text('Type also the monthly payment.'), findsOneWidget);
      await t.enterText(field('Monthly payment'), '9500');
      await t.enterText(field('Paid on day'), '40');
      await t.pumpAndSettle();
      await tap(t, 'Save');
      expect(find.text('A day is a number from 1 to 31.'), findsOneWidget);
      await t.enterText(field('Paid on day'), '5');
      await t.pumpAndSettle();
      expect(find.text('The last payment is in November 2029'), findsOneWidget);
      await tap(t, 'Save');
      final l = LoanNow(f, acc('Car'));
      expect([l.months, l.toPay, l.month, l.left], [36, 9500, '2026-12', 300000]);

      // Opening and saving it again changes nothing.
      final before = acc('Car').r.v;
      await tap(t, find.text('Car').first);
      await tap(t, 'Change this loan');
      await tap(t, 'Save');
      expect(acc('Car').r.v, before);
      await p.close(t);
    });

    testWidgets('rent: plan it, tick it off, take it back', (t) async {
      on('2026-11-06');
      await p.show(t, size: const Size(390, 1400));
      expect(find.text('1 to pay or check now'), findsOneWidget, reason: 'the loan');
      await tap(t, 'Planned payments');
      expect(find.textContaining(RegExp(r'₹\d')), findsNothing);
      await tap(t, 'Plan a payment');
      await tap(t, 'Rent, a subscription or a bill');
      await tap(t, 'Save');
      expect(find.text('Give it a name, such as Rent.'), findsOneWidget);
      await t.enterText(field('Name, such as Rent or Netflix'), 'Rent');
      await t.enterText(field('Amount each time'), '15000');
      await t.enterText(field('On day'), '5');
      await t.pumpAndSettle();
      expect(find.text('December 2026'), findsOneWidget, reason: 'the 5th is over');
      expect(t.testTextInput.isVisible, true);
      await tap(t, 'First time');
      await tap(t, find.text('November 2026').last);
      expect(t.testTextInput.isVisible, false, reason: 'the keyboard would cover Save');
      await t.tap(field('On day'));
      await t.pumpAndSettle();
      await tap(t, 'Paid from');
      await tap(t, find.text('Bank').last);
      await tap(t, 'Category');
      await tap(t, find.text('Rent and loan interest').last);
      await tap(t, 'House rent');
      expect(t.testTextInput.isVisible, false);
      await tap(t, 'Save');
      expect(find.text('Rent'), findsOneWidget);
      expect(find.text('Late'), findsNWidgets(2));
      await tap(t, 'Show');
      expect(find.text('₹25,000'), findsOneWidget, reason: 'rent and loan together');

      await tap(t, 'Rent');
      expect(find.text('It was to be paid by 5 November'), findsWidgets);
      await tap(t, 'I paid it');
      expect(find.text('Rent is written down as paid.'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Paid on 6 November'), findsOneWidget);
      expect([f.balances()[acc('Bank').id], f.use('2026-11').used], [185000, 0]);
      await tap(t, 'Undo');
      expect(find.text('Paid on 6 November'), findsNothing);
      expect(f.balances()[acc('Bank').id], 200000);
      await p.close(t);
    });

    testWidgets('money for the family, by auto debit, with another amount', (t) async {
      final priya = await f.addMember('Priya', 'Adult', email: 'priya@example.com');
      await f.addAccount('Priya\'s bank', AccountType.bank, priya.id, 0);
      on('2026-11-01');
      await p.show(t, size: const Size(390, 1400));
      await tap(t, 'Planned payments');
      await tap(t, 'Plan a payment');
      await tap(t, 'Money for someone who is in this book');
      await t.enterText(field('Name, such as "For Priya"'), 'For Priya');
      await t.enterText(field('Amount each time'), '10000');
      await t.enterText(field('On day'), '1');
      await t.pumpAndSettle();
      await tap(t, 'How');
      await tap(t, 'Auto debit, from the bank or card');
      await tap(t, 'Paid from');
      await tap(t, find.text('Bank').last);
      await tap(t, 'Save');
      expect(find.text('Choose whose account gets the money.'), findsOneWidget);
      await tap(t, 'To');
      // Ravi pays it from his bank, so his own accounts are not in the list.
      expect(find.text('Bank').evaluate().length, 1);
      await tap(t, find.text('Priya\'s bank').last);
      await tap(t, 'Save');
      expect(find.text('In progress'), findsOneWidget);
      await tap(t, 'For Priya');
      await tap(t, 'Another amount, account or date');
      expect(find.text('₹10,000'), findsOneWidget);
      await keys(t, '0');
      await tap(t, 'Save');
      await tap(t, 'Done');
      expect(find.text('Paid on 1 November'), findsOneWidget);
      expect(f.balances()[acc('Priya\'s bank').id], 100000);
      await p.close(t);
    });

    testWidgets('a loan with auto debit: the app asks if it was debited', (t) async {
      on('2026-11-06');
      await open(t, 'Loan');
      await tap(t, 'Change this loan');
      await tap(t, 'How');
      await tap(t, 'Auto debit from Bank');
      await tap(t, 'Save');
      expect(find.text('Auto debit on 5 November from Bank. Did it go through?'), findsOneWidget);
      await tap(t, 'Yes, it was debited');
      expect(find.text('Loan is written down as paid.'), findsOneWidget);
      expect(find.text('December payment'), findsOneWidget);
      expect(find.text('Auto debit on 5 December from Bank'), findsOneWidget);
      expect(f.balances()[acc('Loan').id], -230000);
      await p.close(t);
    });

    testWidgets('Home keeps planned payments out of the latest spending', (t) async {
      await f.savePlan({
        'name': 'Rent', 'amount': 15000, 'day': 1, 'from': acc('Bank').id, 'category': 'rent',
        'person': f.me!.id, 'first': '2026-11', 'every': 1, //
      });
      await duesIn(f, '2026-11').first.paying().save(f);
      await swipe('2026-11-01', 640);
      await f.set('homeShows', 'latest');
      await p.show(t, size: const Size(390, 1400));
      expect(find.text('Groceries'), findsOneWidget);
      expect(find.textContaining('15,000'), findsNothing);
      await p.close(t);
    });

    testWidgets('a child sees a card, but can\'t change it', (t) async {
      final anu = await f.addMember('Anu', 'Child');
      await f.set('me', anu.id);
      on('2026-11-20');
      await open(t, 'Card');
      expect(find.text('Bill of 15 November'), findsOneWidget);
      expect(find.text('Change this card'), findsNothing);
      expect(find.text('The bank\'s bill says another amount'), findsNothing);
      await p.close(t);
    });
  });
}
