library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Tab;

import '../dues.dart';
import '../money.dart';
import '../records.dart';
import 'dues.dart';
import 'look.dart';
import 'people.dart';
import 'planned.dart';
import 'scope.dart';

IconData picForAccount(AccountType t) => switch (t) {
  AccountType.bank => Icons.account_balance_outlined,
  AccountType.cash => Icons.payments_outlined,
  AccountType.card => Icons.credit_card,
  AccountType.savings => Icons.savings_outlined,
  AccountType.lent => Icons.handshake_outlined,
  AccountType.loan => Icons.request_quote_outlined,
};

/// Every account, with all amounts covered until someone taps Show. They are
/// covered again each time the page is opened.
class AccountsPage extends StatefulWidget {
  const AccountsPage({super.key, this.who = ''});

  /// One person, or empty for the whole family.
  final String who;
  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  bool show = false;

  @override
  Widget build(BuildContext context) {
    final f = context.family, now = f.now(), month = monthKey(now), all = widget.who.isEmpty;
    final balances = f.balances();
    final accounts = f.accounts.where((a) => all || a.person == widget.who).toList();
    final income = f.incomeFor(month).where((e) => all || e.person == widget.who).toList();
    String amt(int n) => show ? rupees(n) : covered;

    // A loan runs for years. Here it counts only with what is still to pay of
    // it this month; all that is left of it is on its own page.
    final payments = {
      for (final a in accounts)
        if (a.type == AccountType.loan) a.id: paymentsIn(f, a, month),
    };
    int worth(Account a) => switch (payments[a.id]) {
      final list? => -list.fold(0, (s, d) => s + d.left),
      null => balances[a.id]!,
    };
    int sum(Iterable<Account> list) => list.fold(0, (s, a) => s + worth(a));

    Widget line(String a, String b, int n, {Color? color, VoidCallback? onTap}) => InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: C.line)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: a, style: mid.copyWith(fontSize: 18)),
                    if (b.isNotEmpty) TextSpan(text: '  $b', style: small),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(amt(n), style: money.copyWith(color: color ?? (n < 0 ? C.red : C.ink))),
          ],
        ),
      ),
    );

    Widget title(String s, int n) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              s,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.maroon),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            amt(n),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.maroon),
          ),
        ],
      ),
    );

    Widget loan(Account a) {
      final list = payments[a.id]!, open = list.where((d) => d.stand.isOpen).toList();
      final due = open.firstOrNull ?? list.lastOrNull;
      final about = [
        if (open.length > 1)
          'Not paid for ${open.map((d) => monthName(d.month, now)).join(' and ')}'
        else if (due != null)
          whenDue(due, now),
        aboutLoan(LoanNow(f, a)),
      ].where((s) => s.isNotEmpty);
      return InkWell(
        onTap: () =>
            Navigator.push(context, MaterialPageRoute(builder: (_) => DuesPage(a.id, show: show))),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: C.line)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.name, style: mid.copyWith(fontSize: 18)),
                    Text(about.join('. '), style: small),
                    if (due != null) ...[const SizedBox(height: 4), StandSign(due.stand)],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (due != null)
                Text(
                  amt(open.isEmpty ? due.paid : worth(a)),
                  style: money.copyWith(color: open.isEmpty ? C.ink : C.red),
                ),
            ],
          ),
        ),
      );
    }

    final loans = accounts.where((a) => a.type == AccountType.loan).toList();
    List<Widget> group(String name, Set<AccountType> types) {
      final list = accounts.where((a) => types.contains(a.type)).toList();
      return [
        if (list.isNotEmpty) title(name, sum(list)),
        for (final a in list)
          line(
            a.name,
            switch (a.type) {
              AccountType.card => aboutCard(CardNow(f, a), now),
              AccountType.lent when balances[a.id]! > 0 => 'owes us',
              _ => '',
            },
            balances[a.id]!,
            onTap: a.type == AccountType.card
                ? () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => DuesPage(a.id, show: show)),
                  )
                : a.type == AccountType.lent
                ? () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => OutsiderPage(a.id, show: show)),
                  )
                : f.canSetBudget
                ? () => editAccount(context, old: a)
                : null,
          ),
      ];
    }

    return Scaffold(
      appBar: AppBar(title: Text(all ? 'All accounts' : '${f.person(widget.who)}\'s accounts')),
      body: Column(
        children: [
          CoveredTop(
            label: 'What we have, minus what is due now',
            amount: amt(sum(accounts)),
            shown: show,
            onTap: () => setState(() => show = !show),
            below: [
              if (loans.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Loans: only what is still to pay for ${monthName(month, now)}',
                  style: const TextStyle(fontSize: 15, color: C.onMaroon),
                ),
              ],
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              children: [
                ...group('Bank and cash', {AccountType.bank, AccountType.cash, AccountType.card}),
                if (income.isNotEmpty)
                  title(
                    'Income for ${monthName(month, now)}',
                    income.fold(0, (s, e) => s + e.amount),
                  ),
                for (final e in income)
                  line(f.person(e.person), f.titleOf(e).toLowerCase(), e.amount, color: C.blue),
                ...group('Savings and property', {AccountType.savings}),
                if (loans.isNotEmpty)
                  title('Loans, still to pay for ${monthName(month, now)}', sum(loans)),
                for (final a in loans) loan(a),
                ...group('People we give or lend to', {AccountType.lent}),
                if (accounts.isEmpty && income.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 28),
                    child: Text(
                      'No accounts yet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 17, color: C.sub),
                    ),
                  ),
                const SizedBox(height: 18),
                if (f.canSetBudget) ...[
                  OutlinedButton.icon(
                    onPressed: () => editAccount(context),
                    icon: const Icon(Icons.add),
                    label: const Text('Add an account'),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Tap an account to see more, or to correct its name or balance.',
                    textAlign: TextAlign.center,
                    style: small,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Adds an account, of this [type] if it is given, or corrects [old].
Future<void> editAccount(BuildContext context, {Account? old, AccountType? type}) =>
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AccountSheet(old: old, type: type),
    );

class _AccountSheet extends StatefulWidget {
  const _AccountSheet({this.old, this.type});
  final Account? old;
  final AccountType? type;
  @override
  State<_AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<_AccountSheet> {
  late final name = TextEditingController(text: widget.old?.name ?? '');
  final amount = TextEditingController();
  late AccountType type = widget.old?.type ?? widget.type ?? AccountType.bank;
  String? whose;
  String? wrong;

  // A card's limit or a loan's monthly payment, and what goes with them. All
  // of it may stay empty.
  final sum = TextEditingController(), billDay = TextEditingController();
  final payDay = TextEditingController(), months = TextEditingController();
  late String autoFrom = widget.old?.autoFrom ?? '';
  bool ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final old = widget.old;
    if (ready || old == null) return;
    ready = true;
    String days(int n) => n == 0 ? '' : '$n';
    final money = type == AccountType.card ? old.limit : old.monthly;
    sum.text = money == 0 ? '' : rupees(money).substring(1);
    billDay.text = days(old.billDay);
    payDay.text = days(old.payDay);
    if (old.until.isNotEmpty) months.text = '${LoanNow(context.family, old).months}';
  }

  @override
  void dispose() {
    for (final c in [name, amount, sum, billDay, payDay, months]) {
      c.dispose();
    }
    super.dispose();
  }

  int _number(TextEditingController c) => int.tryParse(c.text) ?? 0;

  /// The first month the app follows this loan: from when its payments were
  /// typed, as those before are paid or known to nobody.
  String get _first {
    final old = widget.old;
    if (readRupees(sum.text) == 0) return '';
    if (old != null && old.monthly > 0) return old.first;
    return LoanNow.firstFrom(context.family.now(), _number(payDay));
  }

  /// The month of a loan's last payment, from how many are left.
  String get _until {
    final f = context.family, n = _number(months), old = widget.old;
    if (n == 0) return '';
    // The loan as it will be, to know which payment comes next.
    final loan = Rec(
      Tab.accounts,
      old?.id ?? 'new',
      {
        'date': dayKey(f.now()), ...?old?.r.v, 'monthly': readRupees(sum.text), //
        'payDay': _number(payDay), 'first': _first, 'until': '',
      },
      at: 1,
      by: '',
    );
    return addMonths(LoanNow(f, Account(loan)).month, n - 1);
  }

  String? get _wrongFacts {
    final days = [if (type == AccountType.card) billDay, payDay];
    if (days.any((c) => c.text.isNotEmpty && (_number(c) < 1 || _number(c) > 31))) {
      return 'A day is a number from 1 to 31.';
    }
    if (type == AccountType.card && payDay.text.isNotEmpty && billDay.text.isEmpty) {
      return 'Type also the day the bill comes.';
    }
    if (autoFrom.isNotEmpty && payDay.text.isEmpty) return 'Type also the day of the auto debit.';
    if (type != AccountType.loan) return null;
    if (_number(months) > 600) return 'That is more than 50 years. Check the months left.';
    if (sum.text.isEmpty && (payDay.text.isNotEmpty || months.text.isNotEmpty)) {
      return 'Type also the monthly payment.';
    }
    return null;
  }

  Map<String, Object?> get _facts => switch (type) {
    AccountType.card => {
      'limit': readRupees(sum.text), 'billDay': _number(billDay), 'payDay': _number(payDay),
      'autoFrom': autoFrom, //
    },
    AccountType.loan => {
      'monthly': readRupees(sum.text), 'payDay': _number(payDay), 'first': _first,
      'until': _until, 'autoFrom': autoFrom, //
    },
    _ => const {},
  };

  Widget _small(TextEditingController c, String label, {String? help}) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: TextField(
      controller: c,
      onChanged: (_) => setState(() {}),
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(3), //
      ],
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
      decoration: InputDecoration(labelText: label, helperText: help, helperMaxLines: 3),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final f = context.family, old = widget.old, isPerson = type == AccountType.lent;
    whose ??= old?.person ?? f.me!.id;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                old == null
                    ? 'Add an account'
                    : isPerson
                    ? 'Change this person'
                    : 'Correct this account',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              if (old == null)
                FieldRow(
                  'Type',
                  type.title,
                  onTap: () async {
                    final got = await choose<AccountType>(context, 'What kind of account?', [
                      for (final t in AccountType.values) (t, t.title, picForAccount(t)),
                    ], now: type);
                    if (got != null) setState(() => type = got);
                  },
                ),
              FieldRow(
                'Whose',
                f.person(whose!),
                onTap: () async {
                  final got = await choose<String>(context, 'Whose is it?', [
                    (everyone, 'Everyone', Icons.people_outline),
                    for (final m in f.members) (m.id, m.name, null),
                  ], now: whose);
                  if (got != null) setState(() => whose = got);
                },
              ),
              const SizedBox(height: 6),
              TextField(
                controller: name,
                maxLength: 30,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(fontSize: 18),
                decoration: InputDecoration(
                  labelText: isPerson ? 'Their name' : 'Name, such as "Ravi\'s bank"',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              RupeeField(
                amount,
                type.ask,
                help: old == null ? null : 'Leave it empty to keep the balance as it is',
              ),
              if (type == AccountType.card) ...[
                const SizedBox(height: 16),
                RupeeField(sum, 'Limit of the card'),
                _small(
                  billDay,
                  'The bill comes on day',
                  help: 'Such as 15. It is on your last bill',
                ),
                _small(payDay, 'Pay the bill by day', help: 'Such as 5, for the 5th'),
              ],
              if (type == AccountType.loan) ...[
                const SizedBox(height: 16),
                RupeeField(sum, 'Monthly payment', onChanged: (_) => setState(() {})),
                _small(payDay, 'Paid on day', help: 'Such as 5, for the 5th of the month'),
                _small(
                  months,
                  'Months left to pay',
                  help: _until.isEmpty
                      ? 'With this month, if it is not paid yet'
                      : 'The last payment is in ${monthAndYear(_until)}',
                ),
              ],
              if (type == AccountType.card || type == AccountType.loan)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: FieldRow(
                    'How',
                    autoFrom.isEmpty
                        ? 'We pay it ourselves'
                        : 'Auto debit from ${f.account(autoFrom)}',
                    onTap: () async {
                      final got = await choose<String>(context, 'How is it paid?', [
                        ('', 'We pay it ourselves', Icons.touch_app_outlined),
                        for (final a in f.accounts)
                          if (a.type == AccountType.bank)
                            (a.id, 'Auto debit from ${a.name}', Icons.autorenew),
                      ], now: autoFrom);
                      if (got != null) setState(() => autoFrom = got);
                    },
                  ),
                ),
              const SizedBox(height: 8),
              const Text(
                'Never type a card number, PIN or password anywhere in this app.',
                style: small,
              ),
              if (wrong != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(wrong!, style: const TextStyle(fontSize: 16, color: C.red)),
                ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () async {
                  if (name.text.trim().isEmpty) {
                    return setState(() => wrong = 'Give the account a name.');
                  }
                  if (_wrongFacts case final no?) return setState(() => wrong = no);
                  final nav = Navigator.of(context);
                  if (old == null) {
                    await f.addAccount(
                      name.text,
                      type,
                      whose!,
                      readRupees(amount.text),
                      facts: _facts,
                    );
                  } else {
                    await f.changeAccount(
                      old,
                      name: name.text,
                      person: whose!,
                      balance: amount.text.isEmpty
                          ? (f.balances()[old.id] ?? 0) * type.sign
                          : readRupees(amount.text),
                      facts: _facts,
                    );
                  }
                  nav.pop();
                },
                child: const Text('Save'),
              ),
              if (old != null)
                TextButton(
                  onPressed: () async {
                    final nav = Navigator.of(context);
                    if (f.accountIsUsed(old.id)) {
                      return setState(
                        () => wrong = isPerson
                            ? 'Entries or planned payments still have this person, so they can\'t be removed.'
                            : 'Entries or planned payments still use this account, so it can\'t be removed.',
                      );
                    }
                    await f.removeAccount(old);
                    nav.pop();
                  },
                  child: Text(isPerson ? 'Remove this person' : 'Remove this account'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
