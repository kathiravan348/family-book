library;

import 'package:material_ui/material_ui.dart';

import '../family.dart';
import '../money.dart';
import 'entries.dart';
import 'look.dart';
import 'scope.dart';

/// Where a month's budget went: one bar for each category, the largest first.
/// A tap opens the sub-categories, drawn to the same scale.
class SpendingChart extends StatefulWidget {
  const SpendingChart({super.key, required this.month, this.who = '', this.first});
  final String month, who;

  /// How many to show before "Show all". Null shows every one.
  final int? first;
  @override
  State<SpendingChart> createState() => _SpendingChartState();
}

class _SpendingChartState extends State<SpendingChart> {
  final open = <String>{};
  bool all = false;

  @override
  Widget build(BuildContext context) {
    final f = context.family, spent = f.spentOn(widget.month, who: widget.who);
    if (spent.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(
          widget.who.isEmpty
              ? 'Nothing spent from this budget yet.'
              : 'Nothing from ${f.person(widget.who)} yet.',
          style: const TextStyle(fontSize: 16, color: C.sub),
        ),
      );
    }
    final total = spent.fold(0, (n, s) => n + s.amount), most = spent.first.amount;
    final first = widget.first ?? spent.length;
    // One more line takes no more room than the button would.
    final folds = spent.length > first + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final s in folds && !all ? spent.take(first) : spent) _category(f, s, total, most),
        if (folds)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => all = !all),
              child: Text(all ? 'Show fewer' : 'Show all ${spent.length} categories'),
            ),
          ),
      ],
    );
  }

  Widget _category(Family f, Spent s, int total, int most) {
    final on = open.contains(s.category);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: on,
          child: InkWell(
            onTap: () => setState(() => on ? open.remove(s.category) : open.add(s.category)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Pic(picFor(s.category)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Line(f.category(s.category), s.amount, total: total, most: most),
                  ),
                  const SizedBox(width: 4),
                  Icon(on ? Icons.expand_less : Icons.expand_more, color: C.sub, size: 22),
                ],
              ),
            ),
          ),
        ),
        if (on)
          Padding(
            // Under the bar above, so that the lengths can be compared.
            padding: const EdgeInsets.only(left: 54, right: 26, bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (id, n) in s.subs)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: _Line(
                      id.isEmpty ? 'No sub-category' : f.category(id),
                      n,
                      total: total,
                      most: most,
                      sub: true,
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CategoryEntriesPage(
                          month: widget.month,
                          category: s.category,
                          who: widget.who,
                        ),
                      ),
                    ),
                    child: Text(
                      'See the entries',
                      semanticsLabel: 'See the entries of ${f.category(s.category)}',
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A name and its amount, with a bar and the share of the whole below.
class _Line extends StatelessWidget {
  const _Line(this.name, this.amount, {required this.total, required this.most, this.sub = false});
  final String name;
  final int amount, total, most;
  final bool sub;

  @override
  Widget build(BuildContext context) {
    final share = amount * 100 / total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(name, style: sub ? const TextStyle(fontSize: 16) : mid)),
            const SizedBox(width: 8),
            Text(
              rupees(amount),
              style: sub
                  ? const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)
                  : money.copyWith(fontSize: 17),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Row(
          children: [
            Expanded(
              child: ExcludeSemantics(
                child: Container(
                  height: sub ? 7 : 11,
                  alignment: Alignment.centerLeft,
                  decoration: const BoxDecoration(color: C.rose, borderRadius: _end),
                  child: FractionallySizedBox(
                    widthFactor: (amount / most).clamp(.012, 1),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: sub ? C.maroon3 : C.maroon,
                        borderRadius: _end,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
            // The same width on every line, so every bar has the same scale.
            SizedBox(
              width: MediaQuery.textScalerOf(context).scale(40),
              child: Text(
                share < 1 ? '<1%' : '${share.round()}%',
                semanticsLabel: share < 1 ? 'less than 1 percent' : '${share.round()} percent',
                textAlign: TextAlign.right,
                style: small,
              ),
            ),
          ],
        ),
      ],
    );
  }

  static const _end = BorderRadius.horizontal(right: Radius.circular(4));
}
