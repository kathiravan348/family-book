library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Tab;

import '../dues.dart';
import '../money.dart';
import '../records.dart';
import 'accounts.dart';
import 'add_entry.dart';
import 'categories.dart';
import 'dues.dart';
import 'entries.dart';
import 'look.dart';
import 'people.dart';
import 'scope.dart';

/// "Pay it by 5 January", "The bank took it?" and so on, without any amount.
String whenDue(Due d, DateTime now, {String from = ''}) {
  final day = d.day == null ? 'in ${monthName(d.month, now)}' : 'on ${shortDay(d.day!, now)}';
  final by = d.day == null ? 'in ${monthName(d.month, now)}' : 'by ${shortDay(d.day!, now)}';
  final with_ = from.isEmpty ? '' : ' from $from';
  return switch (d.stand) {
    Stand.paid when d.entry != null => 'Paid on ${shortDay(d.entry!.date, now)}',
    Stand.paid => 'Paid for ${monthName(d.month, now)}',
    Stand.late => 'It was to be paid $by',
    Stand.taking => 'Auto debit $day$with_. Did it go through?',
    _ when d.auto => 'Auto debit $day$with_',
    _ => 'Pay it $by',
  };
}

/// What a person can do about one payment. The app never pays anything: it
/// only writes down what they say.
class PayButtons extends StatelessWidget {
  const PayButtons(this.due, {super.key, this.paid = 'I paid it', this.onDone});
  final Due due;
  final String paid;

  /// Runs before anything is opened or written down, such as closing a sheet.
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    if (!due.stand.isOpen) return const SizedBox.shrink();
    final f = context.family, nav = Navigator.of(context);
    final say_ = ScaffoldMessenger.of(context);
    void write() {
      onDone?.call();
      nav.push(MaterialPageRoute<void>(builder: (_) => AddEntryPage(paying: due.paying())));
    }

    // Just as it was planned, with one tap.
    Future<void> asPlanned() async {
      onDone?.call();
      final e = await due.paying(taken: due.stand == Stand.taking).save(f);
      say_
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${due.name} is written down as paid.'),
            persist: false,
            action: SnackBarAction(label: 'Undo', onPressed: () => f.removeEntry(e)),
          ),
        );
    }

    final known = due.paying().from.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (due.auto && due.stand != Stand.taking)
          TextButton(onPressed: write, child: const Text('It is paid already'))
        else ...[
          FilledButton(
            onPressed: known ? asPlanned : write,
            child: Text(due.stand == Stand.taking ? 'Yes, it was debited' : paid),
          ),
          if (known)
            TextButton(
              onPressed: write,
              child: const Text('Another amount, account or date', textAlign: TextAlign.center),
            ),
        ],
      ],
    );
  }
}

/// On Home: how many payments wait, and never how much.
String aboutDues(List<Due> dues, String month) {
  final now = dues.where((d) => d.stand.needsUs).length;
  final open = dues.where((d) => d.stand.isOpen).length - now;
  if (now > 0) return '$now to pay or check now${open > 0 ? ', $open planned' : ''}';
  if (open > 0) return '$open planned for $month';
  return dues.isEmpty ? 'Rent, EMIs, subscriptions and bills' : 'All paid for $month';
}

/// Everything that is to pay this month and the next. None of it is part of
/// the budget. The amounts are covered until someone taps Show.
class PlannedPage extends StatefulWidget {
  const PlannedPage({super.key});
  @override
  State<PlannedPage> createState() => _PlannedPageState();
}

class _PlannedPageState extends State<PlannedPage> {
  bool show = false;
  int at = 0;

  String amt(int n) => show ? rupees(n) : covered;

  Future<void> _add() async {
    final others = context.family.members.length > 1;
    final got = await choose<PlanKind?>(context, 'What do you want to plan?', [
      (PlanKind.bill, 'Rent, a subscription or a bill', Icons.event_repeat),
      (
        PlanKind.outsider,
        'Money for parents or relatives who are not in this book',
        Icons.volunteer_activism_outlined,
      ),
      if (others) (PlanKind.member, 'Money for someone who is in this book', Icons.family_restroom),
      (PlanKind.loan, 'A loan or EMI', Icons.request_quote_outlined),
    ]);
    if (got == null || !mounted) return;
    await switch (got) {
      PlanKind.loan => editAccount(context, type: AccountType.loan),
      _ => editPlan(context, kind: got),
    };
  }

  void _open(Due d) {
    final a = d.account;
    if (a != null) {
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => DuesPage(a.id, show: show)));
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _DueSheet(d.plan!.id, d.month, show: show),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = context.family, now = f.now(), this_ = monthKey(now);
    final month = at == 0 ? this_ : nextMonth(this_), name = monthName(month, now);
    final dues = duesIn(f, month);
    final left = dues.fold(0, (n, d) => n + d.left), paid = dues.fold(0, (n, d) => n + d.paid);
    List<Widget> group(String title, Iterable<Due> list) => [
      if (list.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 2),
          child: Text(title, style: head.copyWith(color: C.maroon)),
        ),
      for (final d in list) _row(d, now, other: d.month != month),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Planned payments')),
      body: Column(
        children: [
          CoveredTop(
            label: 'Still to pay in $name',
            amount: amt(left),
            shown: show,
            onTap: () => setState(() => show = !show),
            below: [
              const SizedBox(height: 4),
              Text(
                'Paid ${amt(paid)}. None of this is in the budget.',
                style: const TextStyle(fontSize: 16, color: C.onMaroon),
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
              children: [
                Switcher(
                  names: [monthName(this_, now), monthName(nextMonth(this_), now)],
                  at: at,
                  onPick: (i) => setState(() => at = i),
                ),
                ...group('To pay or check now', dues.where((d) => d.stand.needsUs)),
                ...group('Planned', dues.where((d) => d.stand.isOpen && !d.stand.needsUs)),
                ...group('Done', dues.where((d) => !d.stand.isOpen)),
                if (dues.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'Nothing is planned for $name.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 17, color: C.sub),
                    ),
                  ),
                const SizedBox(height: 22),
                if (f.canPlan)
                  OutlinedButton.icon(
                    onPressed: _add,
                    icon: const Icon(Icons.add),
                    label: const Text('Plan a payment'),
                  ),
                const SizedBox(height: 12),
                const Text(
                  'Loans and credit card bills come here by themselves from "Accounts and income".',
                  textAlign: TextAlign.center,
                  style: small,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(Due d, DateTime now, {required bool other}) {
    final f = context.family, about = whenDue(d, now);
    return InkWell(
      onTap: () => _open(d),
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: C.line)),
        ),
        child: Row(
          children: [
            Pic(switch (d.plan) {
              null => picForAccount(d.account!.type),
              final p when f.outsiderOf(p).isNotEmpty => Icons.volunteer_activism_outlined,
              final p when p.to.isNotEmpty => Icons.family_restroom,
              final p => picFor(f.mainOf(p.category)),
            }),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    other ? '${d.name}, ${monthName(d.month, now)}' : d.name,
                    style: mid,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(about, style: small),
                  if (d.stand.isOpen && d.stand != Stand.planned) ...[
                    const SizedBox(height: 4),
                    StandSign(d.stand),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(amt(d.stand.isOpen ? d.left : d.paid), style: money),
          ],
        ),
      ),
    );
  }
}

/// One plan in one month, and what to do about it.
class _DueSheet extends StatefulWidget {
  const _DueSheet(this.plan, this.month, {required this.show});
  final String plan, month;
  final bool show;
  @override
  State<_DueSheet> createState() => _DueSheetState();
}

class _DueSheetState extends State<_DueSheet> {
  @override
  Widget build(BuildContext context) {
    final f = context.family, now = f.now(), nav = Navigator.of(context);
    final p = Planned(f.find(Tab.plans, widget.plan)!), d = dueOf(f, p, widget.month);
    final who = f.outsiderOf(p), often = howOften(p.every);
    String amt(int n) => widget.show ? rupees(n) : covered;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 4,
              children: [
                Text(
                  '${p.name}, ${monthName(widget.month, now)}',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                ),
                StandSign(d.stand),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              amt(d.stand.isOpen ? p.amount : d.paid),
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w600, color: C.maroon),
            ),
            Text(whenDue(d, now, from: f.account(p.from)), style: const TextStyle(fontSize: 17)),
            const SizedBox(height: 4),
            Text(
              p.forWhom.isNotEmpty
                  ? '$often, for ${f.person(who)}. ${p.via.title}. ${f.categoryInFull(p.category)}. Not in the budget.'
                  : who.isNotEmpty
                  ? '$often, lent to ${f.person(who)}. It comes back, so it is still our money.'
                  : p.to.isNotEmpty
                  ? '$often, to ${f.account(p.to)}. It uses the budget only when it is spent.'
                  : '$often, ${f.categoryInFull(p.category)}. Not in the budget.',
              style: small,
            ),
            const SizedBox(height: 16),
            PayButtons(d, onDone: nav.pop, paid: who.isEmpty ? 'I paid it' : 'I gave it'),
            if (d.entry case final e?)
              OutlinedButton(
                onPressed: () {
                  nav.pop();
                  nav.push(MaterialPageRoute<void>(builder: (_) => EntryPage(e.r.tab, e.id)));
                },
                child: const Text('Open the entry'),
              ),
            if (who.isNotEmpty)
              TextButton(
                onPressed: () {
                  nav.pop();
                  nav.push(
                    MaterialPageRoute<void>(builder: (_) => OutsiderPage(who, show: widget.show)),
                  );
                },
                child: Text('See all for ${f.person(who)}', textAlign: TextAlign.center),
              ),
            if (f.canPlan)
              TextButton(
                onPressed: () {
                  final below = nav.context;
                  nav.pop();
                  editPlan(below, old: p);
                },
                child: const Text('Change this plan'),
              ),
          ],
        ),
      ),
    );
  }
}

String howOften(int months) => repeats[months] ?? 'Every $months months';

enum PlanKind {
  bill,

  /// For someone outside the book, such as parents who live elsewhere.
  outsider,

  /// To the own account of someone in the book.
  member,

  /// A loan is not a plan of its own: it is an account with its payments.
  loan,
}

/// Adds a planned payment, or changes [old]. A new one is for [outsider] if
/// that is given.
Future<void> editPlan(
  BuildContext context, {
  Planned? old,
  PlanKind kind = PlanKind.bill,
  String outsider = '',
}) {
  if (old != null) {
    outsider = context.family.outsiderOf(old);
    kind = outsider.isNotEmpty
        ? PlanKind.outsider
        : old.to.isNotEmpty
        ? PlanKind.member
        : PlanKind.bill;
  }
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => _PlanSheet(old, kind, outsider),
  );
}

class _PlanSheet extends StatefulWidget {
  const _PlanSheet(this.old, this.kind, this.outsider);
  final Planned? old;
  final PlanKind kind;
  final String outsider;
  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends State<_PlanSheet> {
  late final old = widget.old;
  late final name = TextEditingController(text: old?.name ?? _nameFor(widget.outsider));
  late final isOutsider = widget.kind == PlanKind.outsider;
  late final isMember = widget.kind == PlanKind.member;
  late final amount = TextEditingController(
    text: old == null ? '' : rupees(old!.amount).substring(1),
  );
  late final day = TextEditingController(text: old == null ? '' : '${old!.day}');
  late String category = old?.category ?? _categoryFor(widget.outsider);
  late String from = old?.from ?? '', until = old?.until ?? '';

  /// Who outside the book gets it, how, and whether it is only lent.
  late String who = widget.outsider;
  late Via via = old?.via ?? Via.bank;
  late bool comesBack = isOutsider && (old?.to.isNotEmpty ?? false);

  /// The account of someone in the book that gets it.
  late String to = isMember ? old?.to ?? '' : '';
  late String person = old?.person ?? context.family.me!.id;
  late int every = old?.every ?? 1;
  late bool auto = old?.isAuto ?? false;

  /// Empty until the person chooses one: then it follows the day.
  late String first = old?.first ?? '';
  String? wrong;

  /// No longer than the box allows.
  String _nameFor(String who) =>
      who.isEmpty ? '' : 'For ${context.family.person(who)}'.characters.take(30).string;
  String _categoryFor(String who) =>
      who.isEmpty ? '' : context.family.giftCategory(who, planned: true);

  /// Puts in who gets it, and with it a name and a category, unless the person
  /// has chosen their own.
  void _giveTo(String id) {
    if (category.isEmpty || category == _categoryFor(who)) category = _categoryFor(id);
    if (name.text.trim().isEmpty || name.text == _nameFor(who)) name.text = _nameFor(id);
    who = id;
  }

  int get _day => int.tryParse(day.text) ?? 0;
  String get _first => first.isNotEmpty
      ? first
      : LoanNow.firstFrom(context.family.now(), _day >= 1 && _day <= 31 ? _day : 0);

  @override
  void dispose() {
    for (final c in [name, amount, day]) {
      c.dispose();
    }
    super.dispose();
  }

  String? get _missing {
    if (isOutsider && who.isEmpty) return 'Choose who gets the money.';
    if (name.text.trim().isEmpty) {
      return 'Give it a name, such as ${widget.kind == PlanKind.bill ? 'Rent' : '"For Priya"'}.';
    }
    if (readRupees(amount.text) == 0) return 'Type the amount.';
    if (_day < 1 || _day > 31) return 'A day is a number from 1 to 31.';
    if (from.isEmpty) return 'Choose the account it is paid from.';
    if (isMember && to.isEmpty) return 'Choose whose account gets the money.';
    if (isMember && to == from) return 'Both are the same account.';
    if (!isMember && !comesBack && category.isEmpty) return 'Choose a category.';
    final wrongEnd = until.isNotEmpty && until.compareTo(_first) < 0;
    if (wrongEnd) return 'The last time is before the first.';
    return null;
  }

  Future<void> _pick<T>(
    String title,
    List<(T, String, IconData?)> lines,
    T now,
    void Function(T) put, {
    List<Widget> below = const [],
  }) async {
    final got = await choose<T>(context, title, lines, now: now, below: below);
    if (got != null && mounted) {
      setState(() {
        put(got);
        wrong = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = context.family, this_ = monthKey(f.now());
    final accounts = f.accounts.where((a) => a.type.canPay).toList();
    // Money for someone else does not go to an account of whoever pays it.
    final payer = f.find(Tab.accounts, from)?.text('person');
    final holds = accounts.where(
      (a) => a.id == to || a.type != AccountType.card && a.person != person && a.person != payer,
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                old == null ? 'Plan a payment' : 'Change this plan',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              if (isOutsider) ...[
                FieldRow(
                  'To whom',
                  who.isEmpty ? 'Choose one' : f.person(who),
                  faded: who.isEmpty,
                  onTap: () async {
                    final got = await pickOutsider(
                      context,
                      'Who gets the money?',
                      now: who,
                      whose: person,
                    );
                    if (got != null && mounted) {
                      setState(() {
                        _giveTo(got);
                        wrong = null;
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: name,
                maxLength: 30,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(fontSize: 18),
                decoration: InputDecoration(
                  labelText: widget.kind == PlanKind.bill
                      ? 'Name, such as Rent or Netflix'
                      : 'Name, such as "For Priya"',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 16),
              RupeeField(
                amount,
                'Amount each time',
                help: 'If it changes, type what it usually is',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: day,
                onChanged: (_) => setState(() {}),
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(2), //
                ],
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                decoration: const InputDecoration(
                  labelText: 'On day',
                  helperText: 'Such as 5, for the 5th of the month',
                ),
              ),
              const SizedBox(height: 10),
              FieldRow(
                'How',
                auto ? 'Auto debit' : 'We pay it ourselves',
                onTap: () => _pick(
                  'How is it paid?',
                  const [
                    (false, 'We pay it ourselves', Icons.touch_app_outlined),
                    (true, 'Auto debit, from the bank or card', Icons.autorenew),
                  ],
                  auto,
                  (v) => auto = v,
                ),
              ),
              FieldRow(
                'Paid from',
                from.isEmpty ? 'Choose one' : f.account(from),
                faded: from.isEmpty,
                onTap: () => _pick(
                  'Paid from which account?',
                  [for (final a in accounts) (a.id, a.name, picForAccount(a.type))],
                  from,
                  (v) => from = v,
                ),
              ),
              if (isOutsider) ...[
                FieldRow(
                  'Comes back',
                  comesBack ? 'Yes, it is lent' : 'No, it is given for good',
                  onTap: () => _pick(
                    'Does the money come back?',
                    const [
                      (false, 'No, it is given for good', Icons.volunteer_activism_outlined),
                      (true, 'Yes, they pay it back', Icons.handshake_outlined),
                    ],
                    comesBack,
                    (v) {
                      comesBack = v;
                      // Lent money had none.
                      if (category.isEmpty) category = _categoryFor(who);
                    },
                  ),
                ),
                if (!comesBack)
                  FieldRow(
                    'They get it',
                    via.title,
                    onTap: () async {
                      final got = await pickVia(context, via);
                      if (got != null && mounted) setState(() => via = got);
                    },
                  ),
              ],
              if (isMember)
                FieldRow(
                  'To',
                  to.isEmpty ? 'Their account' : f.account(to),
                  faded: to.isEmpty,
                  onTap: () => _pick(
                    'Whose account gets it?',
                    [for (final a in holds) (a.id, a.name, picForAccount(a.type))],
                    to,
                    (v) => to = v,
                    below: [
                      if (holds.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            'Nobody else has an account in this book yet. Add it on the page "Accounts and income".',
                            style: mid,
                          ),
                        ),
                    ],
                  ),
                )
              else if (!comesBack)
                FieldRow(
                  'Category',
                  category.isEmpty ? 'Choose one' : f.categoryInFull(category),
                  faded: category.isEmpty,
                  onTap: () async {
                    final got = await pickCategory(context, 'What is it for?', now: category);
                    if (got != null && mounted) setState(() => category = got);
                  },
                ),
              FieldRow(
                'Repeats',
                howOften(every),
                onTap: () => _pick(
                  'How often?',
                  [for (final e in repeats.entries) (e.key, e.value, null)],
                  every,
                  (v) => every = v,
                ),
              ),
              FieldRow(
                'First time',
                monthAndYear(_first),
                onTap: () => _pick(
                  'When is it paid first?',
                  [
                    for (var i = 0; i < 12; i++)
                      (addMonths(this_, i), monthAndYear(addMonths(this_, i)), null),
                  ],
                  _first,
                  (v) => first = v,
                ),
              ),
              FieldRow(
                'Last time',
                until.isEmpty ? 'No end' : monthAndYear(until),
                onTap: () => _pick(
                  'When does it end?',
                  [
                    ('', 'No end', null),
                    for (var i = 0; i < 36; i++)
                      (addMonths(_first, i), monthAndYear(addMonths(_first, i)), null),
                  ],
                  until,
                  (v) => until = v,
                ),
              ),
              if (f.members.length > 1)
                FieldRow(
                  'Paid by',
                  f.person(person),
                  onTap: () => _pick(
                    'Who pays it?',
                    [for (final m in f.members) (m.id, m.name, null)],
                    person,
                    (v) => person = v,
                  ),
                ),
              if (wrong != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(wrong!, style: const TextStyle(fontSize: 16, color: C.red)),
                ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () async {
                  if (_missing case final no?) return setState(() => wrong = no);
                  final nav = Navigator.of(context);
                  await f.savePlan({
                    'name': name.text.trim(), 'amount': readRupees(amount.text), 'day': _day,
                    'auto': auto ? 'yes' : '', 'from': from, 'to': comesBack ? who : to,
                    'category': isMember || comesBack ? '' : category,
                    'for': comesBack ? '' : who, 'via': isOutsider && !comesBack ? via.name : '',
                    'every': every, 'first': _first, 'until': until, 'person': person, //
                  }, old: old);
                  nav.pop();
                },
                child: const Text('Save'),
              ),
              if (old != null)
                TextButton(
                  onPressed: () async {
                    final nav = Navigator.of(context);
                    final yes = await sure(
                      context,
                      'Remove ${old!.name}?',
                      'It is not planned any more. What was paid stays in the book.',
                      'Remove',
                    );
                    if (!yes) return;
                    await f.removePlan(old!);
                    nav.pop();
                  },
                  child: const Text('Remove this plan'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
