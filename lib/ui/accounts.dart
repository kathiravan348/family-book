library;

import 'package:material_ui/material_ui.dart';

import '../money.dart';
import '../records.dart';
import 'add_entry.dart';
import 'look.dart';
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
    int sum(Iterable<Account> list) => list.fold(0, (s, a) => s + balances[a.id]!);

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
          Text(
            amt(n),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.maroon),
          ),
        ],
      ),
    );

    List<Widget> group(String name, Set<AccountType> types) {
      final list = accounts.where((a) => types.contains(a.type)).toList();
      return [
        if (list.isNotEmpty) title(name, sum(list)),
        for (final a in list)
          line(
            a.name,
            switch (a.type) {
              AccountType.card => 'to pay',
              AccountType.loan => 'left to pay',
              AccountType.lent => 'owes us',
              _ => '',
            },
            balances[a.id]!,
            onTap: f.canSetBudget ? () => editAccount(context, old: a) : null,
          ),
      ];
    }

    return Scaffold(
      appBar: AppBar(title: Text(all ? 'All accounts' : '${f.person(widget.who)}\'s accounts')),
      body: Column(
        children: [
          Container(
            color: C.maroon,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'What we own, minus what we owe',
                        style: TextStyle(fontSize: 15, color: C.onMaroon),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          amt(sum(accounts)),
                          style: const TextStyle(
                            fontSize: 34,
                            height: 1.2,
                            fontWeight: FontWeight.w600,
                            color: C.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(78, 48),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontFamily: 'Anek',
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: () => setState(() => show = !show),
                  child: Text(show ? 'Hide' : 'Show'),
                ),
              ],
            ),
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
                ...group('Lent and owed', {AccountType.lent, AccountType.loan}),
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
                    'Tap an account to correct its name or balance.',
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

/// Adds an account, or corrects [old].
Future<void> editAccount(BuildContext context, {Account? old}) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  builder: (_) => _AccountSheet(old: old),
);

class _AccountSheet extends StatefulWidget {
  const _AccountSheet({this.old});
  final Account? old;
  @override
  State<_AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<_AccountSheet> {
  late final name = TextEditingController(text: widget.old?.name ?? '');
  final amount = TextEditingController();
  late AccountType type = widget.old?.type ?? AccountType.bank;
  String? whose;
  String? wrong;

  @override
  void dispose() {
    name.dispose();
    amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = context.family, old = widget.old;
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
                old == null ? 'Add an account' : 'Correct this account',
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
                decoration: const InputDecoration(
                  labelText: 'Name, such as "Ravi\'s bank"',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              RupeeField(
                amount,
                type.ask,
                help: old == null ? null : 'Leave it empty to keep the balance as it is',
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
                  final nav = Navigator.of(context);
                  if (old == null) {
                    await f.addAccount(name.text, type, whose!, readRupees(amount.text));
                  } else {
                    await f.changeAccount(
                      old,
                      name: name.text,
                      person: whose!,
                      balance: amount.text.isEmpty
                          ? (f.balances()[old.id] ?? 0) * type.sign
                          : readRupees(amount.text),
                    );
                  }
                  nav.pop();
                },
                child: const Text('Save'),
              ),
              if (old != null && old.type == AccountType.lent) ...[
                const SizedBox(height: 8),
                for (final (text, way) in const [
                  ('They paid back', Way.back),
                  ('They will not pay it back', Way.lost),
                ])
                  TextButton(
                    onPressed: () {
                      final nav = Navigator.of(context)..pop();
                      nav.push(
                        MaterialPageRoute<void>(
                          builder: (_) => AddEntryPage(way: way, borrower: old.id),
                        ),
                      );
                    },
                    child: Text(text),
                  ),
              ],
              if (old != null)
                TextButton(
                  onPressed: () async {
                    final nav = Navigator.of(context);
                    if (f.accountIsUsed(old.id)) {
                      return setState(
                        () => wrong = 'Entries still use this account, so it can\'t be removed.',
                      );
                    }
                    await f.removeAccount(old);
                    nav.pop();
                  },
                  child: const Text('Remove this account'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
