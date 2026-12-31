library;

import 'package:material_ui/material_ui.dart';

import '../money.dart';
import 'look.dart';
import 'scope.dart';

/// The month's budget, and where it went.
class BudgetPage extends StatefulWidget {
  const BudgetPage({super.key, this.back = false});
  final bool back;
  @override
  State<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<BudgetPage> {
  String? month;

  @override
  Widget build(BuildContext context) {
    final f = context.family, now = f.now(), m = month ?? monthKey(now), u = f.use(m);
    final name = monthName(m, now), set = u.budget != null;
    final cats = u.byCategory.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final most = cats.isEmpty ? 1 : cats.first.value;
    return Scaffold(
      appBar: AppBar(title: const Text('Budget'), automaticallyImplyLeading: widget.back),
      body: Column(
        children: [
          Container(
            color: C.maroon,
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Month before',
                  color: C.white,
                  onPressed: () => setState(() => month = monthBefore(m)),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(name, style: const TextStyle(fontSize: 16, color: C.onMaroon)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          set ? rupees(u.left.abs()) : 'No budget yet',
                          style: const TextStyle(
                            fontSize: 38,
                            height: 1.15,
                            fontWeight: FontWeight.w600,
                            color: C.white,
                          ),
                        ),
                      ),
                      Text(
                        !set
                            ? 'Used ${rupees(u.used)}'
                            : '${u.left < 0 ? 'over' : 'left of'} ${u.left < 0 ? 'the ' : ''}${rupees(u.budget!)}${u.left < 0 ? ' budget' : ''}. Used ${rupees(u.used)}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 15, color: C.onMaroon),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Next month',
                  color: C.white,
                  onPressed: m.compareTo(nextMonth(monthKey(now))) >= 0
                      ? null
                      : () => setState(() => month = nextMonth(m)),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              children: [
                if (f.canSetBudget)
                  FilledButton(
                    onPressed: () => _set(context, m, name, u.budget),
                    child: Text(set ? 'Change this budget' : 'Set a budget'),
                  )
                else
                  const Note(
                    'Only an adult in the family can set the budget.',
                    icon: Icons.lock_outline,
                  ),
                const SizedBox(height: 22),
                Text(
                  cats.isEmpty ? 'Nothing spent from this budget yet' : 'Where it went',
                  style: head,
                ),
                const SizedBox(height: 6),
                for (final c in cats)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(f.category(c.key), style: mid)),
                            Text(rupees(c.value), style: money.copyWith(fontSize: 17)),
                          ],
                        ),
                        const SizedBox(height: 5),
                        ExcludeSemantics(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: c.value / most,
                              minHeight: 8,
                              color: C.maroon,
                              backgroundColor: C.onMaroon,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _set(BuildContext context, String m, String name, int? now) async {
    final f = context.family;
    final box = TextEditingController(text: now == null ? '' : rupees(now).substring(1));
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(c).bottom + 20),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '$name budget',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              const Text(
                'What the family may spend. Keep money for backup and commitments out of it.',
                style: TextStyle(fontSize: 16, color: C.sub),
              ),
              const SizedBox(height: 14),
              RupeeField(box, 'Budget for the month', autofocus: true),
              const SizedBox(height: 8),
              const Text('It stays the same every month until someone changes it.', style: small),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () async {
                  final n = readRupees(box.text);
                  if (n == 0) return;
                  final nav = Navigator.of(c);
                  await f.setBudget(m, n);
                  nav.pop();
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
