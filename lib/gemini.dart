/// Expenses told to Gemini. It writes each one as a line in Google Tasks. Here
/// the line is read and matched with this family's own names. Nothing here
/// saves anything: the person says yes first.
library;

import 'family.dart';
import 'money.dart';
import 'records.dart';

/// One line that begins with "FB |", from a task that is not ticked off.
class Spoken {
  const Spoken(this.id, this.line);

  /// The id its entry gets. The same task always gives the same id, so it is
  /// never added twice: not after a new login, and not from two phones.
  final String id;
  final String line;

  static final _begins = RegExp(r'^\W*FB\s*\|', caseSensitive: false);

  /// Nearly always one line. Any other task gives none.
  static List<Spoken> inTask(Map<String, Object?> task) {
    final id = '${task['id'] ?? ''}';
    if (id.isEmpty) return const [];
    final lines = {
      for (final l in '${task['title'] ?? ''}\n${task['notes'] ?? ''}'.split('\n'))
        if (l.replaceAll(r'\|', '|').replaceAll('｜', '|') case final s when _begins.hasMatch(s))
          s.replaceFirst(_begins, '').trim(),
    };
    return [
      for (final (i, l) in lines.indexed) Spoken(i == 0 ? 'task-$id' : 'task-$id-${i + 1}', l),
    ];
  }
}

/// What the app understood from one line.
class Draft {
  Draft(this.id);
  final String id;
  String kind = 'Expense', category = '', from = '', what = '', forWhom = everyone;
  int amount = 0;
  DateTime? date;

  /// What the person has to put right before it can be saved.
  final missing = <String>[];

  /// Worth knowing, but it can be saved.
  String remark = '';
}

final _amount = RegExp(r'^\d{1,12}(\.\d{1,2})?$');

String _plain(String s) =>
    s.toLowerCase().replaceAll('’', '\'').replaceAll(RegExp(r'\s+'), ' ').trim();

/// Expense | 640 | Groceries: Vegetables | Cash | 2026-12-31 | from the market
///
/// Only exact names count. What does not match is left open, never guessed.
Draft understand(Family f, Spoken s) {
  final d = Draft(s.id), w = [for (final x in s.line.split('|')) x.trim()];
  final kind = const {
    'expense': 'Expense', 'income': 'Income', 'transfer': 'Transfer', //
  }[_plain(w.first)];
  if (kind == null || w.length < 4) return d..missing.add('The app can\'t read this: “${s.line}”');
  String at(int i) => i < w.length ? w[i] : '';

  d.kind = kind;
  final digits = at(1).replaceAll(RegExp(r'₹|rs\.?|inr|/-|,|\s', caseSensitive: false), '');
  final n = _amount.hasMatch(digits) ? num.parse(digits).round() : 0;
  if (n > 0 && n <= 999999999) {
    d.amount = n;
  } else {
    d.missing.add(at(1).isEmpty ? 'The amount is missing.' : '“${at(1)}” is not an amount.');
  }
  final today = f.now(), day = readDay(at(4));
  // The same days that the calendar in the app offers.
  if (day != null &&
      !day.isBefore(DateTime(today.year - 5)) &&
      !day.isAfter(DateTime(today.year, today.month + 2, 0))) {
    d.date = day;
  } else {
    d.missing.add(at(4).isEmpty ? 'The date is missing.' : '“${at(4)}” is not a date.');
  }
  final note = w.skip(5).join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  d.what = note.length > 60 ? note.substring(0, 60).trim() : note;

  if (kind == 'Transfer') return d..missing.add('Gemini can add only expenses.');
  _category(f, d, at(2));
  if (kind == 'Income') return d..missing.add('Gemini can add only expenses.');
  _account(f, d, at(3));
  _forWhom(f, d);
  return d;
}

/// "for Meena" or "given to Meena" in the note, if she is someone outside the
/// book. Her name alone may mean something else, such as her shop.
void _forWhom(Family f, Draft d) {
  final note = ' ${_plain(d.what).replaceAll(RegExp(r'[,.;]'), ' ')} ';
  final named = [
    for (final a in f.outsiders)
      if (['for', 'to'].any((w) => note.contains(' $w ${_plain(a.name)} '))) a.id,
  ];
  if (named.length == 1) d.forWhom = named.single;
}

void _category(Family f, Draft d, String said) {
  final names = [
    for (final x in said.split(RegExp('[:>]')))
      if (_plain(x).isNotEmpty) _plain(x),
  ];
  if (names.isEmpty) return d.missing.add('The category is missing.');
  final mains = f.categories(income: d.kind == 'Income');
  Category? named(Iterable<Category> all, String name) {
    final fit = all.where((c) => _plain(c.name) == name).toList();
    return fit.length == 1 ? fit.single : null;
  }

  final main = named(mains, names.first);
  if (main == null) {
    // Perhaps only the sub-category was written.
    final sub = names.length > 1
        ? null
        : named(mains.expand((c) => f.subCategories(c.id)), names.single);
    if (sub != null) {
      d.category = sub.id;
    } else {
      d.missing.add('“$said” is not in your list of categories.');
    }
    return;
  }
  d.category = main.id;
  if (names.length == 1) return;
  final sub = named(f.subCategories(main.id), names[1]);
  if (sub != null) {
    d.category = sub.id;
  } else {
    d.remark = '“$said” is not in your list, so it goes in ${main.name}.';
  }
}

final _ways = [
  (RegExp(r'\bcredit\b'), AccountType.card),
  (RegExp(r'\bcash\b'), AccountType.cash),
  (
    RegExp(r'\b(debit|bank|upi|g ?pay|google pay|phone ?pe|paytm|bhim|net ?banking)\b'),
    AccountType.bank,
  ),
  (RegExp(r'\bcard\b'), AccountType.card),
];

/// Gemini does not know the family's accounts, so "cash" or "bank" is also
/// right, as long as only one account can be meant.
void _account(Family f, Draft d, String said) {
  final name = _plain(said), me = f.me?.id;
  if (name.isEmpty) return d.missing.add('It does not say how it was paid.');
  final can = f.accounts.where((a) => a.type.canPay).toList();
  var fit = can.where((a) => _plain(a.name) == name).toList();
  if (fit.isEmpty) {
    final type = _ways.where((w) => w.$1.hasMatch(name)).firstOrNull?.$2;
    fit = can.where((a) => a.type == type).toList();
  }
  // The person's own account goes before one of the whole family.
  for (final whose in [me, everyone]) {
    final own = fit.where((a) => a.person == whose).toList();
    if (own.isNotEmpty) {
      fit = own;
      break;
    }
  }
  if (fit.length == 1) {
    d.from = fit.single.id;
  } else {
    d.missing.add(
      fit.isEmpty
          ? '“$said” is not one of your accounts.'
          : 'More than one account can be “$said”.',
    );
  }
}

/// An expense already in the book with the same amount on the same day.
Entry? twinOf(Family f, Draft d) => d.kind != 'Expense' || d.date == null
    ? null
    : f.entries.where((e) => e.isExpense && e.amount == d.amount && e.date == d.date).firstOrNull;
