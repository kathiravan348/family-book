import 'package:drift/native.dart';
import 'package:family_book/family.dart';
import 'package:family_book/money.dart';
import 'package:family_book/records.dart';
import 'package:family_book/store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  var today = DateTime(2026, 12, 18, 9);
  late Family f;
  late Account bank, cash, card;

  setUp(() async {
    today = DateTime(2026, 12, 18, 9);
    f = Family(Store(NativeDatabase.memory()), now: () => today);
    await f.load();
    await f.start('Ravi');
    await f.addAccount('Ravi\'s bank', AccountType.bank, f.me!.id, 100000);
    await f.addAccount('Cash', AccountType.cash, everyone, 5000);
    await f.addAccount('Credit card', AccountType.card, f.me!.id, 2000);
    [bank, cash, card] = f.accounts;
    await f.setBudget('2026-12', 62000);
  });
  tearDown(() => f.store.close());

  Future<Entry> spend(
    int n, {
    String cat = 'groceries',
    Account? from,
    DateTime? on,
    String? month,
    String? who,
    List<Part>? parts,
  }) {
    final d = on ?? today;
    return f.addEntry(
      kind: 'Expense',
      amount: n,
      date: d,
      from: (from ?? bank).id,
      person: who ?? f.me!.id,
      month: month ?? monthKey(d),
      parts: parts ?? [Part(cat, n)],
    );
  }

  test('rupees are grouped the Indian way', () {
    expect([0, 999, 1200, 62000, 127050, 4935000, 12345678].map(rupees), [
      '₹0',
      '₹999',
      '₹1,200',
      '₹62,000',
      '₹1,27,050',
      '₹49,35,000',
      '₹1,23,45,678',
    ]);
    expect(rupees(-7850), '−₹7,850');
  });

  test('dates that do not exist are refused', () {
    expect(readDay('2026-02-29'), null);
    expect(readDay('2028-02-29'), DateTime(2028, 2, 29));
    expect(readDay('31/12/2026'), null);
    expect([nextMonth('2026-12'), monthBefore('2026-01')], ['2027-01', '2025-12']);
  });

  test('the plan\'s own example: 8,260 left is 590 a day for 14 days', () async {
    await spend(53740);
    final u = f.use('2026-12');
    expect([u.left, f.perDay(u)], [8260, 590]);
  });

  test('sub-categories add up to their category, and to what was used', () async {
    await spend(300, cat: 'groceries.vegetables');
    await spend(200, cat: 'groceries.milk');
    await spend(50);
    await spend(900, parts: const [Part('groceries.vegetables', 400), Part('pets.vet', 500)]);
    await spend(70, cat: 'eating', month: outsideBudget);
    final spent = f.spentOn('2026-12');
    expect([for (final s in spent) (s.category, s.amount)], [('groceries', 950), ('pets', 500)]);
    expect(spent.first.subs, [('groceries.vegetables', 700), ('groceries.milk', 200), ('', 50)]);
    expect(spent.fold(0, (n, s) => n + s.amount), f.use('2026-12').used);
    expect(f.categoryInFull('groceries.milk'), 'Groceries: Milk and curd');
    expect(f.categoryInFull('groceries'), 'Groceries');
  });

  test('every built-in id is there once, and "Something else" is last', () {
    final mains = f.categories(income: false);
    expect([mains.length, mains.last.name], [21, 'Something else']);
    final names = <String>{};
    for (final c in mains) {
      final subs = f.subCategories(c.id);
      expect(subs.map((s) => s.name).toSet().length, subs.length, reason: c.name);
      names.addAll([c.name, for (final s in subs) '${c.name}: ${s.name}']);
      expect(subs.every((s) => f.mainOf(s.id) == c.id && !s.isIncome), true);
    }
    expect(names.every((n) => !n.contains('|') && n.length < 60), true);
    final incomes = f.categories(income: true);
    expect([incomes.length, incomes.last.name], [14, 'Other income']);
    final ids = [...mains, ...incomes].map((c) => c.id);
    expect(ids.toSet().length, ids.length);
  });

  test('a new borrower also counts a loan dated before today, and is there once', () async {
    final id = await f.addBorrower(' Meena ', f.me!.id);
    expect(await f.addBorrower('meena', f.me!.id), id);
    await f.addEntry(
      kind: 'Transfer',
      amount: 700,
      date: DateTime(2026, 11, 2),
      from: bank.id,
      to: id, //
      person: f.me!.id,
      month: '2026-11',
    );
    expect(f.balances()[id], 700);
    expect([f.titleOf(f.entries.single), f.use('2026-11').used], ['Lent to Meena', 0]);
  });

  test('own categories: add, no doubles, rename, remove, and bring back', () async {
    expect(await f.addCategory('  Farm | seeds: '), null);
    final farm = f.categories(income: false).firstWhere((c) => c.name == 'Farm seeds');
    expect(await f.addCategory('farm SEEDS'), 'farm SEEDS is already there.');
    expect(await f.addCategory('   '), 'Type a name first.');
    expect(await f.addCategory('Water', under: farm.id), null);
    final water = f.subCategories(farm.id).single;
    await spend(80, cat: water.id);
    expect(await f.renameCategory(farm, 'Farm'), null);
    expect(
      [f.categoryInFull(water.id), f.subCategories(farm.id).single.r.text('role')],
      ['Farm: Water', 'Under Farm'],
    );
    expect(await f.renameCategory(farm, 'Bills'), 'Bills is already there.');
    await f.removeCategory(Category(f.find(Tab.lists, farm.id)!));
    expect(f.categories(income: false).any((c) => c.id == farm.id), false);
    expect([f.spentOn('2026-12').single.amount, f.categoryInFull(water.id)], [80, 'Farm: Water']);
    expect(await f.addCategory('Farm'), null);
    expect(f.categories(income: false).where((c) => c.name == 'Farm').single.id, farm.id);
    await f.load();
    expect(f.subCategories(farm.id).single.name, 'Water');
  });

  test('income never makes the budget bigger', () async {
    await f.addEntry(
      kind: 'Income',
      amount: 72000,
      date: today,
      to: bank.id,
      person: f.me!.id,
      month: '2026-12',
      parts: [const Part('salary', 72000)],
    );
    expect(f.use('2026-12').left, 62000);
    expect(f.balances()[bank.id], 172000);
    expect(f.incomeFor('2026-12').single.amount, 72000);
  });

  test('moving money uses no budget', () async {
    await f.addEntry(
      kind: 'Transfer',
      amount: 5000,
      date: today,
      from: bank.id,
      to: cash.id,
      person: f.me!.id,
      month: '2026-12',
    );
    expect(f.use('2026-12').used, 0);
    expect([f.balances()[bank.id], f.balances()[cash.id]], [95000, 10000]);
  });

  test('a card counts when it is swiped, and paying its bill does not count again', () async {
    await spend(1200, from: card, cat: 'eating');
    expect(
      [f.use('2026-12').used, f.balances()[card.id], f.balances()[bank.id]],
      [1200, -3200, 100000],
    );
    await f.addEntry(
      kind: 'Transfer',
      amount: 3200,
      date: today,
      from: bank.id,
      to: card.id,
      person: f.me!.id,
      month: '2026-12',
    );
    expect([f.use('2026-12').used, f.balances()[card.id], f.balances()[bank.id]], [1200, 0, 96800]);
  });

  test('a split bill lands in both categories and once in the total', () async {
    await spend(3500, parts: const [Part('groceries', 2300), Part('clothes', 1200)]);
    final u = f.use('2026-12');
    final spent = {for (final s in f.spentOn('2026-12')) s.category: s.amount};
    expect([u.used, spent['groceries'], spent['clothes']], [3500, 2300, 1200]);
  });

  test('a planned big spend can stay outside the budget', () async {
    await spend(40000, month: outsideBudget);
    expect(f.use('2026-12').used, 0);
    expect(f.balances()[bank.id], 60000);
  });

  test('a budget stays until someone changes it', () async {
    expect([f.budgetFor('2027-01'), f.budgetFor('2026-11')], [62000, null]);
    await f.setBudget('2027-01', 65000);
    expect(
      [f.budgetFor('2026-12'), f.budgetFor('2027-01'), f.budgetFor('2027-06')],
      [62000, 65000, 65000],
    );
  });

  test('entries older than the opening balance are already inside it', () async {
    await spend(900, on: DateTime(2026, 12, 10));
    expect([f.use('2026-12').used, f.balances()[bank.id]], [900, 100000]);
  });

  test('correcting a balance gives exactly what was typed, also for a card', () async {
    await spend(700, from: card);
    await f.changeAccount(card, name: 'Credit card', person: f.me!.id, balance: 2500);
    expect(f.balances()[card.id], -2500);
    await f.changeAccount(f.accounts.first, name: 'Bank', person: f.me!.id, balance: 99000);
    expect(f.balances()[bank.id], 99000);
  });

  test('a correction is written down, with old and new', () async {
    final e = await spend(3050);
    await f.changeEntry(e, {
      'amount': 3500,
      'split': writeParts(const [Part('groceries', 3500)]),
    });
    expect(f.use('2026-12').used, 3500);
    expect(f.historyOf(e.id).single.text('what'), '₹3,050 to ₹3,500');
    await f.changeEntry(Entry(f.find(Tab.spending, e.id)!), {
      'date': '2027-01-02',
      'month': '2027-01',
    });
    expect(f.historyOf(e.id).last.text('what'), 'Friday 18 December to Saturday 2 January 2027');
    await f.changeEntry(Entry(f.find(Tab.spending, e.id)!), {'month': outsideBudget});
    expect(f.historyOf(e.id).last.text('what'), 'January 2027 budget to Not in the budget');
  });

  test('delete and put back', () async {
    final e = await spend(500);
    await f.removeEntry(e);
    expect([f.use('2026-12').used, f.entries.length], [0, 0]);
    await f.restoreEntry(e);
    expect(f.use('2026-12').used, 500);
  });

  test('people change only their own entries; adults help someone without a phone', () async {
    final ravi = f.me!.id;
    final priya = await f.addMember('Priya', 'Adult', email: 'p@x.com');
    final anu = await f.addMember('Anu', 'Child', email: 'a@x.com');
    final grandpa = await f.addMember('Grandpa', 'Profile');
    final his = await spend(100), grandpas = await spend(1250, who: grandpa.id);
    await f.set('me', priya.id);
    expect(
      [f.canChange(his), f.canChange(grandpas), f.canSetBudget, f.canInvite],
      [false, true, true, false],
    );
    expect(() => f.changeEntry(his, {'amount': 1}), throwsStateError);
    expect(() => f.removeEntry(his), throwsStateError);
    await f.set('me', anu.id);
    expect(
      [f.canChange(his), f.canChange(grandpas), f.canSetBudget, f.canInvite],
      [false, false, false, false],
    );
    expect(f.canAddFor.map((m) => m.name), ['Anu']);
    await f.set('me', ravi);
    expect(f.canAddFor.length, 4);
  });

  test('everything is still there after the app restarts', () async {
    await spend(640);
    final again = Family(f.store, now: () => today);
    await again.load();
    expect(
      [again.use('2026-12').used, again.me!.name, again.accounts.length, again.unsent > 0],
      [640, 'Ravi', 3, true],
    );
  });

  test('a changed record is always newer, even if this phone\'s clock is slow', () async {
    final e = await spend(10);
    today = DateTime(2026, 12, 1);
    await f.changeEntry(e, {
      'amount': 20,
      'split': writeParts(const [Part('groceries', 20)]),
    });
    expect(f.find(Tab.spending, e.id)!.at, greaterThan(e.r.at));
  });
}
