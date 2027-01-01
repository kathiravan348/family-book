/// What is to pay and by when: credit card bills, loans, and what is planned
/// for every month. Worked out from the entries and the few facts an adult
/// typed; nothing comes from a bank.
library;

import 'dart:math';

import 'family.dart';
import 'money.dart';
import 'records.dart';

/// How it stands with one payment.
enum Stand {
  /// The app can't say: a fact is missing.
  unknown(''),
  nothing('Nothing to pay'),

  /// Its day is not here yet.
  planned('Planned'),
  toPay('To pay'),
  partly('Partly paid'),

  /// The bank takes it by itself, and nobody checked yet that it did.
  taking('In progress'),
  late('Late'),
  paid('Paid');

  const Stand(this.title);
  final String title;
  bool get isOpen => this == planned || needsUs || this == partly;

  /// Someone should do or check something now.
  bool get needsUs => this == toPay || this == taking || this == late;
}

/// Day 31 is the last day in a shorter month.
DateTime dayIn(String month, int day) {
  final d = readDay('$month-01')!;
  return DateTime(d.year, d.month, min(day, daysIn(month)));
}

/// The first such day after [d].
DateTime dayAfter(DateTime d, int day) {
  final here = dayIn(monthKey(d), day);
  return here.isAfter(d) ? here : dayIn(nextMonth(monthKey(d)), day);
}

/// The last such day up to and with [d].
DateTime dayUpTo(DateTime d, int day) {
  final here = dayIn(monthKey(d), day);
  return here.isAfter(d) ? dayIn(monthBefore(monthKey(d)), day) : here;
}

DateTime _today(Family f) => readDay(dayKey(f.now()))!;

/// A payment of [month] that is not made yet, or only in part.
Stand _open(DateTime today, String month, DateTime? day, {required bool auto, int paid = 0}) {
  final after = day == null ? monthKey(today).compareTo(month) > 0 : today.isAfter(day);
  if (auto && day != null && !today.isBefore(day)) return Stand.taking;
  if (after) return Stand.late;
  if (paid > 0) return Stand.partly;
  final before = day == null ? monthKey(today).compareTo(month) < 0 : today.isBefore(day);
  return before ? Stand.planned : Stand.toPay;
}

/// A credit card today. What is used is always [left] and [fresh] together.
class CardNow {
  CardNow(Family f, this.card) {
    final owed = -(f.balances()[card.id] ?? 0);
    if (card.billDay == 0) {
      used = max(0, owed);
      return;
    }
    final today = _today(f), on = made = dayUpTo(today, card.billDay), key = dayKey(on);
    next = dayAfter(on, card.billDay);
    if (card.payDay > 0) due = dayAfter(on, card.payDay);

    // Money that came in on the day of the bill pays the bill.
    var swiped = -card.opening, back = 0;
    for (final e in f.entriesOf(card.id)) {
      final day = dayKey(e.date);
      if (e.from == card.id && day.compareTo(card.since) >= 0 && day.compareTo(key) <= 0) {
        swiped += e.amount;
      }
      if (e.to != card.id) continue;
      if (day.compareTo(key) >= 0) {
        paid += e.amount;
      } else if (day.compareTo(card.since) >= 0) {
        back += e.amount;
      }
    }
    // The app can add up a bill only if it knew the card that day.
    final ours = key.compareTo(card.since) >= 0 ? max(0, swiped - back) : null;
    typed = card.billedOn == key;
    billed = typed ? card.billed : ours;
    left = max(0, (billed ?? 0) - paid);
    fresh = max(0, owed - left);
    used = left + fresh;
    if (typed) missing = ours == null ? max(0, left - max(0, owed)) : max(0, card.billed - ours);
    stand = switch (billed) {
      null => Stand.unknown,
      0 => Stand.nothing,
      _ when left == 0 => Stand.paid,
      _ => switch (_open(today, monthKey(today), due, auto: card.autoFrom.isNotEmpty, paid: paid)) {
        // The bill is there, so it can be paid any day.
        Stand.planned => Stand.toPay,
        final other => other,
      },
    };
  }

  final Account card;

  /// All that is not paid yet, on a bill or not.
  late final int used;
  int get free => card.limit - used;

  /// The day of the last bill, of the one after it, and the last day to pay.
  DateTime? made, next, due;

  /// What the last bill came to. Null when the app can't know it.
  int? billed;

  /// Whether a person typed it from the bank's bill.
  bool typed = false;
  int paid = 0, left = 0;

  /// In progress: not on a bill yet.
  int fresh = 0;

  /// How much more the bank's bill says than the entries.
  int missing = 0;
  Stand stand = Stand.unknown;
}

/// A loan today.
class LoanNow {
  LoanNow(Family f, this.loan) {
    left = max(0, -(f.balances()[loan.id] ?? 0));
    final today = _today(f), now = monthKey(today), before = monthBefore(now);
    final first = firstOf(loan);
    paidNow = paidIn(f, loan, now);
    done = loan.monthly > 0 && paidNow >= loan.monthly;
    bool asks(String m) =>
        first.compareTo(m) <= 0 && (loan.until.isEmpty || m.compareTo(loan.until) <= 0);
    // A payment of the month before that nobody wrote down comes first.
    var next = asks(before) && paidIn(f, loan, before) < loan.monthly
        ? before
        : first.compareTo(now) > 0
        ? first
        : now;
    while (loan.monthly > 0 && paidIn(f, loan, next) >= loan.monthly) {
      next = nextMonth(next);
    }
    month = next;
    paid = paidIn(f, loan, month);
    if (loan.payDay > 0) due = dayIn(month, loan.payDay);
    if (exact) {
      months = max(0, monthsBetween(month, loan.until) + 1);
    } else if (loan.monthly > 0) {
      months = (left / loan.monthly).ceil();
    }
    toPay = months == 0 ? 0 : min(loan.monthly - paid, exact ? loan.monthly : left);
    stand = loan.monthly == 0
        ? Stand.unknown
        : months == 0
        ? Stand.nothing
        : _open(today, month, due, auto: loan.autoFrom.isNotEmpty, paid: paid);
  }

  final Account loan;

  /// The whole loan.
  late final int left;

  /// What was paid for this month, and whether that is all of it.
  late final int paidNow;
  late final bool done;

  /// The month of the payment that is next to make, and what was already paid
  /// of it.
  late final String month;
  late final int paid, toPay;
  DateTime? due;
  late final Stand stand;

  /// Payments still to make, with the next one. Null when it is not known.
  int? months;

  /// The last month was typed. Otherwise [months] is only the balance shared
  /// out, without the interest that the bank still adds.
  bool get exact => loan.until.isNotEmpty;
  String get last => exact ? loan.until : addMonths(month, max(0, (months ?? 1) - 1));

  /// All payments that are still to come, interest and all.
  int get whole => (months ?? 0) == 0 ? 0 : loan.monthly * months! - paid;

  /// A payment made with the loan's own button knows its month. Any other
  /// counts in the month of its date.
  static int paidIn(Family f, Account loan, String month) => f
      .entriesOf(loan.id)
      .where((e) => e.to == loan.id)
      .where(
        (e) => e.id.startsWith(dueId(loan.id, ''))
            ? e.id.startsWith(dueId(loan.id, month))
            : monthKey(e.date) == month,
      )
      .fold(0, (n, e) => n + e.amount);

  /// The first month the app follows: typed with the loan, or the one in which
  /// the family wrote it down.
  static String firstOf(Account loan) =>
      loan.first.isNotEmpty ? loan.first : firstFrom(readDay(loan.since)!, loan.payDay);

  /// The month of the next payment for someone who has made all of them up to
  /// [d]. On the day itself it is still to pay.
  static String firstFrom(DateTime d, int payDay) {
    final month = monthKey(d);
    return payDay > 0 && dayKey(dayIn(month, payDay)).compareTo(dayKey(d)) < 0
        ? nextMonth(month)
        : month;
  }
}

/// A payment that the app can already fill in: for something planned, a loan
/// or a card.
class Paying {
  const Paying({
    this.of = '',
    this.month = '',
    required this.amount,
    this.from = '',
    this.to = '',
    this.category = '',
    this.what = '',
    this.person = '',
    this.forWhom = everyone,
    this.day,
  });

  /// For the loan or plan with this id, and its month. Empty when the date
  /// alone tells what it pays, such as a card bill.
  final String of, month;
  final int amount;
  final String from, to, category, what, person, forWhom;

  /// The day the bank took it.
  final DateTime? day;

  bool get isTransfer => to.isNotEmpty;
  String? id(Family f) => of.isEmpty ? null : f.nextDueId(of, month);

  /// Writes it down just as it is.
  Future<Entry> save(Family f) {
    final date = day ?? _today(f), who = f.find(Tab.lists, person);
    return f.addEntry(
      id: id(f),
      kind: isTransfer ? 'Transfer' : 'Expense',
      amount: amount,
      date: date,
      what: what,
      from: from,
      to: to,
      person: who == null || who.removed ? f.me!.id : person,
      forWhom: forWhom,
      month: isTransfer ? monthKey(date) : outsideBudget,
      parts: isTransfer ? const [] : [Part(category, amount)],
    );
  }
}

/// One line in the list of what is to pay in a month.
class Due {
  const Due({
    required this.name,
    required this.month,
    required this.day,
    required this.amount,
    required this.paid,
    required this.stand,
    this.auto = false,
    this.plan,
    this.account,
    this.entry,
  });

  final String name;

  /// The month it is for. It can be the one before, if that is still open.
  final String month;
  final DateTime? day;
  final int amount, paid;
  final Stand stand;
  final bool auto;

  /// Where it comes from: a plan, or else a card or loan.
  final Planned? plan;
  final Account? account;

  /// What was written down when it was paid.
  final Entry? entry;
  int get left => stand.isOpen ? max(0, amount - paid) : 0;

  /// With [taken], what the bank did by itself on its day.
  Paying paying({bool taken = false}) {
    final p = plan, a = account, isCard = a?.type == AccountType.card;
    return Paying(
      of: isCard && !taken ? '' : p?.id ?? a!.id,
      month: month,
      amount: left,
      from: p?.from ?? a!.autoFrom,
      to: a?.id ?? p!.to,
      category: p?.category ?? '',
      what: p == null ? '' : '${p.name}${p.isCash ? ', in cash' : ''}',
      person: p?.person ?? a!.person,
      forWhom: p == null || p.forWhom.isEmpty ? everyone : p.forWhom,
      day: taken ? day : null,
    );
  }
}

/// The last bill of a card. Null when there is none to pay or it is not known.
Due? billOf(CardNow c) {
  if ((c.billed ?? 0) == 0) return null;
  // Without a last day to pay, it is to pay as soon as it is made.
  return Due(
    name: c.card.name,
    month: monthKey(c.due ?? c.made!),
    day: c.due,
    amount: c.billed!,
    paid: min(c.paid, c.billed!),
    stand: c.stand,
    auto: c.card.autoFrom.isNotEmpty,
    account: c.card,
  );
}

/// One payment of a loan. [l] is the loan today.
Due? paymentOf(Family f, LoanNow l, String month) {
  final a = l.loan, paid = LoanNow.paidIn(f, a, month), n = monthsBetween(l.month, month);
  final full = a.monthly > 0 && paid >= a.monthly;
  if (!full && (n < 0 || n >= (l.months ?? 0))) return null;
  final day = a.payDay == 0 ? null : dayIn(month, a.payDay), auto = a.autoFrom.isNotEmpty;
  return Due(
    name: a.name,
    month: month,
    day: day,
    amount: full ? paid : paid + (n == 0 ? l.toPay : a.monthly - paid),
    paid: paid,
    stand: full ? Stand.paid : _open(_today(f), month, day, auto: auto, paid: paid),
    auto: auto,
    account: a,
  );
}

/// What a loan asks for in [month]: its payment, and in this month also the one
/// of the month before if that is still open.
List<Due> paymentsIn(Family f, Account loan, String month) {
  final now = monthKey(f.now()), before = monthBefore(now), l = LoanNow(f, loan);
  return [if (month == now && l.month == before) ?paymentOf(f, l, before), ?paymentOf(f, l, month)];
}

/// One plan in one month.
Due dueOf(Family f, Planned p, String month) {
  final day = dayIn(month, p.day), made = f.paidFor(p.id, month);
  return Due(
    name: p.name,
    month: month,
    day: day,
    amount: p.amount,
    paid: made.fold(0, (n, e) => n + e.amount),
    // A bill is not the same every month: whatever was paid, it is paid.
    stand: made.isEmpty ? _open(_today(f), month, day, auto: p.isAuto) : Stand.paid,
    auto: p.isAuto,
    plan: p,
    entry: made.lastOrNull,
  );
}

/// Everything to pay in [month], this one or the next: plans, loans and card
/// bills. In this month also what is still open from the one before.
List<Due> duesIn(Family f, String month) {
  final now = monthKey(f.now()), isNow = month == now, before = monthBefore(now);
  final all = <Due>[
    for (final p in f.plans) ...[
      if (isNow && p.isIn(before))
        if (dueOf(f, p, before) case final d when d.stand.isOpen) d,
      if (p.isIn(month)) dueOf(f, p, month),
    ],
  ];
  for (final a in f.accounts) {
    if (a.type == AccountType.card && a.billDay > 0) {
      final d = billOf(CardNow(f, a));
      if (d == null) continue;
      if (d.month == month || isNow && d.month.compareTo(now) < 0 && d.stand.isOpen) all.add(d);
    }
    if (a.type == AccountType.loan) all.addAll(paymentsIn(f, a, month));
  }
  int rank(Due d) => d.stand.needsUs ? 0 : (d.stand.isOpen ? 1 : 2);
  String when(Due d) => d.day == null ? '${d.month}-32' : dayKey(d.day!);
  return all..sort((a, b) {
    final r = rank(a).compareTo(rank(b));
    if (r != 0) return r;
    final w = when(a).compareTo(when(b));
    return w != 0 ? w : a.name.compareTo(b.name);
  });
}
