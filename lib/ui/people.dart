/// People who have no part in the book, such as parents who live elsewhere,
/// relatives and friends: what we give them for good, and what we lend them.
library;

import 'package:material_ui/material_ui.dart' hide Tab;

import '../money.dart';
import '../records.dart';
import 'accounts.dart';
import 'add_entry.dart';
import 'dues.dart';
import 'entries.dart';
import 'look.dart';
import 'planned.dart';
import 'scope.dart';

/// Chooses someone outside the book, or adds them. [whose] gives or lends.
Future<String?> pickOutsider(
  BuildContext context,
  String title, {
  String now = '',
  required String whose,
}) async {
  final f = context.family, list = f.outsiders;
  final got = await choose<String>(
    context,
    title,
    [for (final a in list) (a.id, a.name, picForAccount(a.type))],
    now: now,
    below: [
      if (list.isEmpty && !f.canSetBudget)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text('Nobody is here yet. Ask an adult to add this person.', style: mid),
        ),
      if (f.canSetBudget)
        Builder(
          builder: (c) => TextButton.icon(
            onPressed: () => Navigator.pop(c, '+new'),
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Add a person'),
          ),
        ),
    ],
  );
  if (got != '+new' || !context.mounted) return got == '+new' ? null : got;
  final name = await askWords(context, 'Their name', max: 30);
  return name == null || name.isEmpty ? null : f.addOutsider(name, whose);
}

Future<Via?> pickVia(BuildContext context, Via now) => choose<Via>(context, 'How do they get it?', [
  (Via.bank, Via.bank.title, Icons.account_balance_outlined),
  (Via.cash, Via.cash.title, Icons.payments_outlined),
  (Via.spent, Via.spent.title, Icons.receipt_long_outlined),
], now: now);

/// One person outside the book. The amounts are covered, unless they were
/// already shown on the page before.
class OutsiderPage extends StatefulWidget {
  const OutsiderPage(this.id, {super.key, this.show = false});
  final String id;
  final bool show;
  @override
  State<OutsiderPage> createState() => _OutsiderPageState();
}

class _OutsiderPageState extends State<OutsiderPage> {
  late bool show = widget.show;

  /// The older ones are on the page with all entries.
  static const _most = 40;

  @override
  Widget build(BuildContext context) {
    final f = context.family, r = f.find(Tab.accounts, widget.id);
    // Someone may remove them while this page is open.
    if (r == null || r.removed) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This person was removed.', style: mid)),
      );
    }
    final a = Account(r), now = f.now(), owes = f.balances()[a.id] ?? 0;
    final list = f.entriesWith(a.id), plans = f.plans.where((p) => f.outsiderOf(p) == a.id);
    String amt(int n) => show ? rupees(n) : covered;
    void add(Way way) => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => AddEntryPage(way: way, outsider: a.id),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(a.name)),
      body: Column(
        children: [
          CoveredTop(
            label: 'Given for good in the last 12 months',
            amount: amt(f.givenTo(a.id, DateTime(now.year - 1, now.month, now.day + 1))),
            shown: show,
            onTap: () => setState(() => show = !show),
            below: [
              const SizedBox(height: 6),
              TwoWords(
                'In ${monthName(monthKey(now), now)} '
                '${amt(f.givenTo(a.id, DateTime(now.year, now.month)))}',
                owes > 0 ? 'Owes us ${amt(owes)}' : 'Owes us nothing',
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              children: [
                FilledButton(onPressed: () => add(Way.give), child: const Text('Give money')),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => add(Way.lend),
                  child: const Text('Lend, it comes back', textAlign: TextAlign.center),
                ),
                if (owes > 0) ...[
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => add(Way.back),
                    child: const Text('They paid back'),
                  ),
                  TextButton(
                    onPressed: () => add(Way.lost),
                    child: const Text('They will not pay it back', textAlign: TextAlign.center),
                  ),
                ],
                if (plans.isNotEmpty || f.canPlan) const PartTitle('Planned', null),
                for (final p in plans)
                  InkWell(
                    onTap: f.canPlan ? () => editPlan(context, old: p) : null,
                    child: AmountLine(
                      p.name,
                      amt(p.amount),
                      note:
                          '${howOften(p.every)}, on day ${p.day}${p.to.isEmpty ? '' : '. It comes back'}',
                    ),
                  ),
                if (f.canPlan)
                  TextButton.icon(
                    onPressed: () => editPlan(context, kind: PlanKind.outsider, outsider: a.id),
                    icon: const Icon(Icons.add),
                    label: const Text('Plan money for them'),
                  ),
                const PartTitle('Entries', null),
                if (list.isEmpty)
                  const Text('Nothing yet.', style: TextStyle(fontSize: 16))
                else if (!show)
                  Text(
                    list.length == 1
                        ? '1 entry. Tap Show to see it.'
                        : '${list.length} entries. Tap Show to see them.',
                    style: const TextStyle(fontSize: 16),
                  )
                else ...[
                  for (final e in list.take(_most)) EntryRow(e, key: ValueKey(e.id)),
                  if (list.length > _most)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        'For the older ones, search "${a.name}" on the Entries page.',
                        style: small,
                      ),
                    ),
                ],
                const SizedBox(height: 22),
                if (f.canSetBudget)
                  OutlinedButton(
                    onPressed: () => editAccount(context, old: a),
                    child: const Text('Change this person'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
