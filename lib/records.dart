/// Everything the family saves is a [Rec]. Each [Tab] is one kind of record,
/// and also one tab of a Google Sheet.
library;

import 'dart:convert';
import 'dart:math';

import 'money.dart';

final _random = Random.secure();
String newId() =>
    List.generate(20, (_) => 'abcdefghijklmnopqrstuvwxyz0123456789'[_random.nextInt(36)]).join();

enum Book { budget, kept }

/// One column. [shown] columns hold names for people to read. They are written
/// by the app and never read back: the id columns are what the app trusts.
class Col {
  const Col(
    this.title,
    this.key, {
    this.number = false,
    this.shown = false,
    this.hidden = false,
    this.ifAny = false,
  });
  final String title, key;
  final bool number, shown, hidden;

  /// A number most rows do not have. The cell stays empty then, and a word a
  /// person typed there does not make the row unreadable.
  final bool ifAny;
}

const _tail = [
  Col('Status', 'status'),
  Col('Id', 'id', hidden: true),
  Col('Changed at', 'at', hidden: true),
  Col('Changed by', 'by', hidden: true),
];

enum Tab {
  spending(Book.budget, 'Spending', [
    Col('Date', 'date'),
    Col('Amount', 'amount', number: true),
    Col('What', 'what'),
    Col('Category', 'categoryName', shown: true),
    Col('Counts in', 'monthName', shown: true),
    Col('Paid from', 'fromName', shown: true),
    Col('Paid by', 'personName', shown: true),
    Col('Paid for', 'forName', shown: true),
    Col('Typed by', 'typedName', shown: true),
    ..._tail,
    Col('Budget month', 'month', hidden: true),
    Col('From id', 'from', hidden: true),
    Col('Person id', 'person', hidden: true),
    Col('For id', 'for', hidden: true),
    Col('Split', 'split', hidden: true),
    Col('Typed by id', 'typed', hidden: true),
  ]),
  budgets(Book.budget, 'Budgets', [
    Col('Month', 'monthName', shown: true),
    Col('Budget for', 'forName', shown: true),
    Col('Amount', 'amount', number: true),
    ..._tail,
    Col('Month key', 'month', hidden: true),
  ]),
  lists(Book.budget, 'Lists', [
    Col('Type', 'type'),
    Col('Name', 'name'),
    Col('Role or use', 'role'),
    Col('Google address', 'email'),
    ..._tail,
    Col('Order', 'order', number: true, hidden: true),
    Col('Joined', 'joined', hidden: true),
  ]),
  history(Book.budget, 'History', [
    Col('When', 'when'),
    Col('Who', 'personName', shown: true),
    Col('Entry', 'about'),
    Col('What changed', 'what'),
    ..._tail,
    Col('Entry id', 'entry', hidden: true),
    Col('Who id', 'person', hidden: true),
  ]),
  accounts(Book.kept, 'Accounts', [
    Col('Name', 'name'),
    Col('Type', 'typeName', shown: true),
    Col('Whose', 'personName', shown: true),
    Col('Opening balance', 'opening', number: true),
    Col('From date', 'date'),
    ..._tail,
    Col('Type id', 'type', hidden: true),
    Col('Whose id', 'person', hidden: true),
    Col('Order', 'order', number: true, hidden: true),
    // Since 1.0.6. New columns only ever come last: an earlier version on
    // another phone does not see them, and leaves them as they are.
    Col('Card limit', 'limit', number: true, ifAny: true),
    Col('Bill comes on day', 'billDay', number: true, ifAny: true),
    Col('Pay by day', 'payDay', number: true, ifAny: true),
    Col('Last bill', 'billed', number: true, ifAny: true),
    Col('Last bill of', 'billedOn'),
    Col('Monthly payment', 'monthly', number: true, ifAny: true),
    Col('First month', 'first'),
    Col('Last month', 'until'),
    Col('Auto debit from', 'autoName', shown: true),
    Col('Auto debit id', 'autoFrom', hidden: true),
  ]),
  moves(Book.kept, 'Income and moves', [
    Col('Date', 'date'),
    Col('Amount', 'amount', number: true),
    Col('Type', 'kind'),
    Col('What', 'what'),
    Col('Category', 'categoryName', shown: true),
    Col('From', 'fromName', shown: true),
    Col('To', 'toName', shown: true),
    Col('Person', 'personName', shown: true),
    Col('For month', 'monthName', shown: true),
    ..._tail,
    Col('Month', 'month', hidden: true),
    Col('From id', 'from', hidden: true),
    Col('To id', 'to', hidden: true),
    Col('Person id', 'person', hidden: true),
    Col('Split', 'split', hidden: true),
    Col('Typed by id', 'typed', hidden: true),
  ]),

  /// Rent, subscriptions and bills that come again and again. Since 1.0.6.
  plans(Book.kept, 'Planned payments', [
    Col('Name', 'name'),
    Col('Amount', 'amount', number: true),
    Col('On day', 'day', number: true),
    Col('Repeats', 'repeats', shown: true),
    Col('How', 'how', shown: true),
    Col('Paid from', 'fromName', shown: true),
    Col('To', 'toName', shown: true),
    Col('Category', 'planCategory', shown: true),
    Col('Paid by', 'personName', shown: true),
    Col('First month', 'first'),
    Col('Last month', 'until'),
    ..._tail,
    Col('Months between', 'every', number: true, hidden: true),
    Col('Auto debit', 'auto', hidden: true),
    Col('From id', 'from', hidden: true),
    Col('To id', 'to', hidden: true),
    Col('Category id', 'category', hidden: true),
    Col('Person id', 'person', hidden: true),
    Col('Order', 'order', number: true, hidden: true),
    // Since 1.0.7.
    Col('For', 'forName', shown: true),
    Col('They get it', 'viaName', shown: true),
    Col('For id', 'for', hidden: true),
    Col('They get it by', 'via', hidden: true),
  ]);

  const Tab(this.book, this.title, this.cols);
  final Book book;
  final String title;
  final List<Col> cols;

  /// The last column's letter, for ranges such as Spending!A2:S. After Z come
  /// AA, AB and so on.
  String get lastLetter {
    final n = cols.length, last = String.fromCharCode(65 + (n - 1) % 26);
    return n > 26 ? 'A$last' : last;
  }
}

/// One saved thing. Never changed in place: [change] makes the next version.
class Rec {
  Rec(
    this.tab,
    this.id,
    Map<String, Object?> v, {
    required this.at,
    required this.by,
    this.removed = false,
    this.sent = false,
  }) : v = Map.unmodifiable(v);

  final Tab tab;
  final String id;
  final Map<String, Object?> v;

  /// When it was last changed (UTC milliseconds) and by which member.
  final int at;
  final String by;
  final bool removed;

  /// True once the family's sheet holds this exact version.
  final bool sent;

  String text(String k) => (v[k] ?? '').toString();
  int number(String k) => (v[k] as int?) ?? 0;

  /// The new time is always later than the old one, even if this phone's
  /// clock is behind the phone that wrote the last version.
  Rec change(Map<String, Object?> with_, {required int now, required String by, bool? removed}) =>
      Rec(
        tab,
        id,
        {...v, ...with_},
        at: max(now, at + 1),
        by: by,
        removed: removed ?? this.removed,
      );

  Rec marked({required bool sent}) => Rec(tab, id, v, at: at, by: by, removed: removed, sent: sent);

  bool sameAs(Rec o) =>
      id == o.id &&
      at == o.at &&
      by == o.by &&
      removed == o.removed &&
      tab.cols
          .where((c) => !c.shown)
          .every((c) => c.number ? number(c.key) == o.number(c.key) : text(c.key) == o.text(c.key));
}

const everyone = 'all';
const outsideBudget = 'outside';

/// One category's share of an entry.
class Part {
  const Part(this.category, this.amount);
  final String category;
  final int amount;
  @override
  bool operator ==(Object other) =>
      other is Part && other.category == category && other.amount == amount;
  @override
  int get hashCode => Object.hash(category, amount);
}

String writeParts(List<Part> parts) => jsonEncode([
  for (final p in parts) [p.category, p.amount],
]);

List<Part>? readParts(String s) {
  try {
    final parts = [
      for (final p in jsonDecode(s) as List) Part((p as List)[0] as String, (p[1] as num).toInt()),
    ];
    return parts.isEmpty || parts.any((p) => p.amount < 0) ? null : parts;
  } catch (_) {
    return null;
  }
}

/// An expense, income or transfer.
extension type Entry(Rec r) {
  String get id => r.id;
  String get kind => r.tab == Tab.spending ? 'Expense' : r.text('kind');
  bool get isExpense => r.tab == Tab.spending;
  bool get isIncome => kind == 'Income';
  bool get isTransfer => kind == 'Transfer';
  int get amount => r.number('amount');
  DateTime get date => readDay(r.text('date'))!;
  String get what => r.text('what');
  String get from => r.text('from');
  String get to => r.text('to');
  String get person => r.text('person');
  String get forWhom => r.text('for');
  String get typed => r.text('typed');

  /// The month it counts in, or [outsideBudget].
  String get month => r.text('month');

  /// Money given for good to someone outside the book.
  bool get isGift => isExpense && what.startsWith(Via.bank.about(''));

  /// Made for something planned, a loan or a card with its own button.
  bool get isPlanned => id.startsWith('due-');
  List<Part> get parts => readParts(r.text('split')) ?? [Part('', amount)];
}

extension type Member(Rec r) {
  String get id => r.id;
  String get name => r.text('name');
  String get role => r.text('role');
  String get email => r.text('email');
  bool get isAdmin => role == 'Admin';
  bool get isAdult => role == 'Adult' || isAdmin;

  /// Someone without a phone, such as Grandpa. Others add for them.
  bool get isProfile => role == 'Profile';
  bool get joined => r.text('joined') == 'yes';
}

extension type Category(Rec r) {
  String get id => r.id;
  String get name => r.text('name');
  bool get isIncome => r.text('role') == 'Income';

  /// For a sub-category, the id of the category it belongs to. It is kept in
  /// the "Joined" column, which only people use otherwise: sheets made by
  /// earlier versions have no column to spare.
  String get under => r.text('joined');
}

enum AccountType {
  bank('Bank account', 'Balance now', 1),
  cash('Cash', 'Cash in hand now', 1),
  card('Credit card', 'Used so far and not paid yet', -1),
  savings('Savings or property', 'Worth now', 1),
  lent('Money lent to someone', 'They owe us now', 1),
  loan('Loan we owe', 'Left to pay now', -1);

  const AccountType(this.title, this.ask, this.sign);
  final String title, ask;

  /// −1 when the typed amount is money we owe.
  final int sign;
  bool get canPay => this == bank || this == cash || this == card;
}

/// How someone outside the book gets what we give them for good.
enum Via {
  bank('In their bank or by UPI'),
  cash('In cash'),
  spent('We pay a bill or shop for them');

  const Via(this.title);
  final String title;

  /// "Given to Meena in cash"
  String about(String name) => switch (this) {
    bank => 'Given to $name',
    cash => 'Given to $name in cash',
    spent => 'Paid for $name',
  };
}

extension type Account(Rec r) {
  String get id => r.id;
  String get name => r.text('name');
  AccountType get type => AccountType.values.asNameMap()[r.text('type')] ?? AccountType.bank;
  String get person => r.text('person');
  int get opening => r.number('opening');
  String get since => r.text('date');

  // Zero or empty when nobody typed it. A person may also have typed
  // something impossible in the sheet.
  int _day(String key) => switch (r.number(key)) {
    final n when n >= 1 && n <= 31 => n,
    _ => 0,
  };

  int get limit => max(0, r.number('limit'));
  int get billDay => _day('billDay');

  /// For a card the last day to pay its bill, for a loan the day it is paid.
  int get payDay => _day('payDay');

  /// What the bank's bill of the day [billedOn] says.
  int get billed => max(0, r.number('billed'));
  String get billedOn => r.text('billedOn');

  /// What a loan takes every month, the first month that the app follows, and
  /// the month of the last payment.
  int get monthly => max(0, r.number('monthly'));
  String get first => isMonth(r.text('first')) ? r.text('first') : '';
  String get until => isMonth(r.text('until')) ? r.text('until') : '';

  /// The account from which the bank takes the payment by itself.
  String get autoFrom => r.text('autoFrom');
}

/// A payment that comes again, such as rent or a subscription. It is kept out
/// of the budget.
extension type Planned(Rec r) {
  String get id => r.id;
  String get name => r.text('name');
  int get amount => r.number('amount');
  int get day => r.number('day');

  /// The bank or the card pays it by itself on its day.
  bool get isAuto => r.text('auto') == 'yes';
  String get from => r.text('from');

  /// For money that is not spent yet, so it has no [category]: the account of
  /// someone in the book, or of someone outside it who pays it back.
  String get to => r.text('to');
  String get category => r.text('category');

  /// For money that someone outside the book gets for good: who, and how. It
  /// is spent, so it has a [category] and goes [to] no account of ours.
  String get forWhom => r.text('for');
  Via get via => Via.values.asNameMap()[r.text('via')] ?? Via.bank;
  bool get isCash => forWhom.isNotEmpty && via == Via.cash;
  String get person => r.text('person');
  String get first => r.text('first');
  String get until => isMonth(r.text('until')) ? r.text('until') : '';
  int get every => max(1, r.number('every'));

  bool isIn(String month) {
    final n = monthsBetween(first, month);
    return n >= 0 && n % every == 0 && (until.isEmpty || monthsBetween(month, until) >= 0);
  }
}

/// How often something [Planned] can come.
const repeats = {
  1: 'Every month',
  2: 'Every 2 months',
  3: 'Every 3 months',
  6: 'Every 6 months',
  12: 'Every year', //
};

/// The start of the id of every payment made for [of], a plan or a loan, in
/// [month]. Two phones that write down the same one make one entry of it.
String dueId(String of, String month) => 'due-$of-$month';

/// Checks a record that came from a sheet, where a person may have typed over
/// it. Returns null when the app cannot trust it.
Rec? checked(Rec r) {
  if (r.id.isEmpty || r.at <= 0) return null;
  switch (r.tab) {
    case Tab.spending || Tab.moves:
      final amount = r.number('amount');
      final kind = r.tab == Tab.spending ? 'Expense' : r.text('kind');
      if (amount <= 0 || readDay(r.text('date')) == null) return null;
      if (!const ['Expense', 'Income', 'Transfer'].contains(kind)) return null;
      if (kind == 'Expense' && r.tab != Tab.spending) return null;
      final month = r.text('month');
      if (month != outsideBudget && !isMonth(month)) return null;
      if (kind == 'Transfer') return r;
      // If someone typed a new amount in the sheet, let the first part take
      // the difference, so the parts always add up to the amount.
      final parts = readParts(r.text('split'));
      if (parts == null) return null;
      final gap = amount - parts.fold<int>(0, (s, p) => s + p.amount);
      if (gap == 0) return r;
      final first = Part(parts.first.category, parts.first.amount + gap);
      if (first.amount < 0) return null;
      return Rec(
        r.tab,
        r.id,
        {
          ...r.v,
          'split': writeParts([first, ...parts.skip(1)]),
        },
        at: r.at,
        by: r.by,
        removed: r.removed,
        sent: r.sent,
      );
    case Tab.budgets:
      return isMonth(r.text('month')) && r.number('amount') >= 0 ? r : null;
    case Tab.lists:
      return r.text('name').isNotEmpty && const ['Member', 'Category'].contains(r.text('type'))
          ? r
          : null;
    case Tab.accounts:
      return r.text('name').isNotEmpty && readDay(r.text('date')) != null ? r : null;
    case Tab.plans:
      final day = r.number('day'), good = day >= 1 && day <= 31 && r.number('amount') >= 0;
      return good && r.text('name').isNotEmpty && isMonth(r.text('first')) ? r : null;
    case Tab.history:
      return r;
  }
}
