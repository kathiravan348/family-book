library;

import 'package:material_ui/material_ui.dart';

import '../money.dart';
import 'accounts.dart';
import 'budget.dart';
import 'chart.dart';
import 'entries.dart';
import 'look.dart';
import 'scope.dart';
import 'waiting.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.onSeeAll, required this.onFamily});
  final VoidCallback onSeeAll, onFamily;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String who = '';

  @override
  Widget build(BuildContext context) {
    final f = context.family, now = f.now(), month = monthKey(now), u = f.use(month);
    final people = f.members;
    if (who.isNotEmpty && !people.any((m) => m.id == who)) who = '';
    final all = who.isEmpty, theirs = u.byPerson[who] ?? 0, name = f.person(who);
    final set = u.budget != null, over = set && u.left < 0;
    final latest = f.entries.where((e) => e.isExpense && (all || e.person == who)).take(8).toList();
    final byCategory = f.setting('homeShows') != 'latest';
    final monthly = monthName(month, now);

    final String label, amount, below;
    if (!all) {
      label = '$name spent from the budget';
      amount = rupees(theirs);
      below = !set
          ? 'No budget is set for $monthly'
          : over
          ? 'The family is ${rupees(u.left.abs())} over'
          : 'The family has ${rupees(u.left)} left';
    } else if (!set) {
      label = 'Spent in $monthly';
      amount = rupees(u.used);
      below = f.canSetBudget ? 'Tap to set a budget for $monthly' : 'No budget is set for $monthly';
    } else if (over) {
      label = 'Over the $monthly budget by';
      amount = rupees(u.left.abs());
      below = 'Try to spend only on what can\'t wait';
    } else {
      label = 'Left to spend in $monthly';
      amount = rupees(u.left);
      below = now.day == daysIn(month)
          ? 'Today is the last day of $monthly'
          : 'About ${rupees(f.perDay(u))} a day until ${daysIn(month)} $monthly';
    }

    return Scaffold(
      body: RefreshIndicator(
        color: C.maroon,
        onRefresh: () => context.sync.run(),
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              color: C.maroon,
              child: SafeArea(
                bottom: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Family book',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w600,
                                color: C.white,
                              ),
                            ),
                          ),
                          SyncButton(onFamily: widget.onFamily),
                        ],
                      ),
                    ),
                    if (people.length > 1)
                      People(
                        names: [('', 'All'), for (final m in people) (m.id, m.name)],
                        chosen: who,
                        onPick: (id) => setState(() => who = id),
                      ),
                    InkWell(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const BudgetPage(back: true)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label, style: const TextStyle(fontSize: 16, color: C.onMaroon)),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(amount, style: big.copyWith(color: C.white)),
                            ),
                            if (set) ...[
                              const SizedBox(height: 6),
                              _Bar(used: u.used, theirs: all ? u.used : theirs, budget: u.budget!),
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  spacing: 18,
                                  children: [
                                    Text(
                                      'Family used ${rupees(u.used)}',
                                      style: const TextStyle(fontSize: 15, color: C.onMaroon),
                                    ),
                                    Text(
                                      'Budget ${rupees(u.budget!)}',
                                      style: const TextStyle(fontSize: 15, color: C.onMaroon),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Text(
                              below,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                                color: C.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const WaitingCard(),
                  _Hidden(
                    title: all ? 'Accounts and income' : '$name\'s accounts and income',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => AccountsPage(who: who)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Switcher(
                    names: const ['By category', 'Latest spending'],
                    at: byCategory ? 0 : 1,
                    onPick: (i) => f.set('homeShows', i == 0 ? '' : 'latest'),
                  ),
                  const SizedBox(height: 6),
                  if (byCategory)
                    SpendingChart(key: ValueKey(who), month: month, who: who, first: 5),
                  if (!byCategory && latest.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        all
                            ? 'Nothing yet. Tap + to add what you spent today.'
                            : 'Nothing from $name yet.',
                        style: const TextStyle(fontSize: 16, color: C.sub),
                      ),
                    ),
                  if (!byCategory) ...[
                    for (final e in latest) EntryRow(e),
                    if (latest.isNotEmpty)
                      TextButton(
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        onPressed: widget.onSeeAll,
                        child: const Text('See all entries'),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.used, required this.theirs, required this.budget});
  final int used, theirs, budget;
  @override
  Widget build(BuildContext context) {
    final whole = used > budget ? used : budget;
    int flex(int n) => whole == 0 ? 0 : (n * 1000 / whole).round();
    final parts = [
      (flex(theirs), C.pink),
      (flex(used - theirs), C.maroon2),
      (flex(whole - used), C.gold),
    ].where((p) => p.$1 > 0).toList();
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 16,
          child: Row(
            children: [
              for (final (i, p) in parts.indexed) ...[
                if (i > 0) const SizedBox(width: 3),
                Expanded(
                  flex: p.$1,
                  child: ColoredBox(color: p.$2, child: const SizedBox.expand()),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Hidden extends StatelessWidget {
  const _Hidden({required this.title, required this.onTap});
  final String title;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: C.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: C.edge, width: 1.5),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            const Icon(Icons.lock_outline, color: C.maroon, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: mid),
                  const Text('Hidden. Tap only when you need it', style: small),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: C.sub),
          ],
        ),
      ),
    ),
  );
}

/// Shows whether everything typed here has reached the family.
class SyncButton extends StatelessWidget {
  const SyncButton({super.key, required this.onFamily});
  final VoidCallback onFamily;

  @override
  Widget build(BuildContext context) {
    final f = context.family, s = context.sync;
    final waiting = f.unsent;
    final (icon, text) = !f.connected
        ? (Icons.phone_android, 'Only on this phone')
        : s.running
        ? (Icons.sync, 'Updating')
        : waiting > 0
        ? (Icons.cloud_upload_outlined, 'Not sent yet')
        : s.trouble != null
        ? (Icons.cloud_off_outlined, 'Not updated')
        : (Icons.cloud_done_outlined, 'Up to date');
    return TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: C.onMaroon,
        textStyle: const TextStyle(fontFamily: 'Anek', fontSize: 15, fontWeight: FontWeight.w500),
      ),
      onPressed: () async {
        if (!f.connected) return onFamily();
        await s.run(mayAsk: true);
        if (!context.mounted) return;
        say(context, s.trouble?.say ?? 'Everything is up to date.');
      },
      icon: Icon(icon, size: 20),
      label: Text(text),
    );
  }
}
