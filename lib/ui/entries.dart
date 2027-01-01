library;

import 'package:material_ui/material_ui.dart' hide Tab;

import '../family.dart';
import '../money.dart';
import '../place.dart';
import '../records.dart';
import 'add_entry.dart';
import 'look.dart';
import 'scope.dart';

/// "Priya's bank" already says who, so the name is not written twice.
String _whoAndWhere(Family f, String person, String account, String between) {
  final name = f.person(person);
  return account.startsWith(name) ? account : '$name$between$account';
}

/// "Priya, Cash. Split in 2. Added by Ravi"
String aboutEntry(Family f, Entry e) => [
  if (e.isExpense) _whoAndWhere(f, e.person, f.account(e.from), ', '),
  if (e.isIncome) _whoAndWhere(f, e.person, f.account(e.to), ', into '),
  if (e.isTransfer) '${f.account(e.from)} to ${f.account(e.to)}',
  if (!e.isTransfer && e.parts.length > 1) 'Split in ${e.parts.length}',
  if (e.isExpense && f.isOutsider(e.forWhom) && !f.titleOf(e).contains(f.person(e.forWhom)))
    'For ${f.person(e.forWhom)}',
  if (e.isExpense && e.month == outsideBudget) 'Not in the budget',
  if (e.typed != e.person) 'Added by ${f.person(e.typed)}',
  if (f.connected && !e.r.sent) 'Not sent yet',
].join('. ');

class EntryRow extends StatefulWidget {
  const EntryRow(this.e, {super.key});
  final Entry e;
  @override
  State<EntryRow> createState() => _EntryRowState();
}

class _EntryRowState extends State<EntryRow> {
  bool open = false;

  @override
  Widget build(BuildContext context) {
    final f = context.family, e = widget.e;
    final hide = e.isIncome && !open;
    return InkWell(
      onTap: hide
          ? () => setState(() => open = true)
          : () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => EntryPage(e.r.tab, e.id)),
            ),
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: C.line)),
        ),
        child: Row(
          children: [
            Pic(
              e.isTransfer ? Icons.swap_horiz : picFor(f.mainOf(e.parts.first.category)),
              blue: !e.isExpense,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(f.titleOf(e), style: mid, maxLines: 2, overflow: TextOverflow.ellipsis),
                  Text(aboutEntry(f, e), style: small),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  hide ? covered : '${e.isIncome ? '+' : ''}${rupees(e.amount)}',
                  style: money.copyWith(color: e.isExpense ? C.ink : C.blue),
                ),
                if (!e.isExpense)
                  Text(hide ? 'Tap to see' : (e.isIncome ? 'Income' : 'Moved'), style: small),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class EntriesPage extends StatefulWidget {
  const EntriesPage({super.key});
  @override
  State<EntriesPage> createState() => _EntriesPageState();
}

class _EntriesPageState extends State<EntriesPage> {
  String who = '', words = '';

  @override
  Widget build(BuildContext context) {
    final f = context.family, now = f.now(), people = f.members;
    if (who.isNotEmpty && !people.any((m) => m.id == who)) who = '';
    final q = words.trim().toLowerCase();
    final found = f.entries
        .where(
          (e) =>
              (who.isEmpty || e.person == who) &&
              (q.isEmpty ||
                  '${f.titleOf(e)} ${aboutEntry(f, e)} ${e.isTransfer ? '' : e.parts.map((p) => f.categoryInFull(p.category)).join(' ')} ${e.isIncome ? '' : e.amount}'
                      .toLowerCase()
                      .contains(q)),
        )
        .toList();

    // A heading for each day, then that day's entries. Only the rows on the
    // screen are built, so years of entries stay quick.
    final lines = <Object>[];
    String? day;
    for (final e in found) {
      if (e.r.text('date') != day) {
        day = e.r.text('date');
        lines.add(nearDay(e.date, now));
      }
      lines.add(e.r);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Entries'),
        automaticallyImplyLeading: false,
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(people.length > 1 ? 124 : 68),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: TextField(
                  onChanged: (s) => setState(() => words = s),
                  style: const TextStyle(fontSize: 17),
                  decoration: const InputDecoration(
                    hintText: 'Search shop, person or amount',
                    prefixIcon: Icon(Icons.search, color: C.sub),
                    contentPadding: EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              if (people.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: People(
                    names: [('', 'All'), for (final m in people) (m.id, m.name)],
                    chosen: who,
                    onPick: (id) => setState(() => who = id),
                  ),
                ),
            ],
          ),
        ),
      ),
      body: RefreshIndicator(
        color: C.maroon,
        onRefresh: () => context.sync.run(),
        child: lines.isEmpty
            ? ListView(
                padding: const EdgeInsets.all(28),
                children: [
                  Text(
                    f.entries.isEmpty
                        ? 'Nothing here yet. Tap + to add your first entry.'
                        : 'No entries match. Try another word or person.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 17, color: C.sub),
                  ),
                ],
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                itemCount: lines.length,
                itemBuilder: (_, i) => switch (lines[i]) {
                  final String day => Padding(
                    padding: const EdgeInsets.only(top: 14, bottom: 2),
                    child: Text(
                      day,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: C.maroon,
                      ),
                    ),
                  ),
                  final Object r => EntryRow(Entry(r as Rec), key: ValueKey(r.id)),
                },
              ),
      ),
    );
  }
}

/// What one category's total in the chart is made of.
class CategoryEntriesPage extends StatelessWidget {
  const CategoryEntriesPage({
    super.key,
    required this.month,
    required this.category,
    required this.who,
  });
  final String month, category, who;

  @override
  Widget build(BuildContext context) {
    final f = context.family;
    final list = f.entries
        .where(
          (e) =>
              e.isExpense &&
              e.month == month &&
              (who.isEmpty || e.person == who) &&
              e.parts.any((p) => p.amount > 0 && f.mainOf(p.category) == category),
        )
        .toList();
    final total = f
        .spentOn(month, who: who)
        .where((s) => s.category == category)
        .fold(0, (n, s) => n + s.amount);
    return Scaffold(
      appBar: AppBar(title: Text(f.category(category))),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        itemCount: list.length + 1,
        itemBuilder: (_, i) => i > 0
            ? EntryRow(list[i - 1], key: ValueKey(list[i - 1].id))
            : Text(
                '${rupees(total)} from the ${monthName(month, f.now())} budget'
                '${who.isEmpty ? '' : ', by ${f.person(who)}'}'
                '${list.any((e) => e.parts.length > 1) ? '. A split bill shows its whole amount here' : ''}',
                style: const TextStyle(fontSize: 16, color: C.sub),
              ),
      ),
    );
  }
}

/// One entry, with its split and what was changed.
class EntryPage extends StatelessWidget {
  const EntryPage(this.tab, this.id, {super.key});
  final Tab tab;
  final String id;

  @override
  Widget build(BuildContext context) {
    final f = context.family, now = f.now(), r = f.find(tab, id);
    if (r == null || r.removed) {
      return Scaffold(
        appBar: AppBar(title: const Text('Entry')),
        body: const Center(child: Text('This entry was deleted.', style: mid)),
      );
    }
    final e = Entry(r), history = f.historyOf(id), mine = f.canChange(e);
    const colors = [C.maroon, C.gold, C.blue, C.pink, C.sub];
    final split = !e.isTransfer && e.parts.length > 1;

    return Scaffold(
      appBar: AppBar(title: Text(f.titleOf(e))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          Text(
            rupees(e.amount),
            style: TextStyle(
              fontSize: 52,
              height: 1.1,
              fontWeight: FontWeight.w600,
              color: e.isExpense ? C.maroon : C.blue,
            ),
          ),
          const SizedBox(height: 12),
          if (split) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 20,
                child: Row(
                  children: [
                    for (final (i, p) in e.parts.indexed) ...[
                      if (i > 0) const SizedBox(width: 3),
                      Expanded(
                        flex: p.amount < 1 ? 1 : p.amount,
                        child: ColoredBox(
                          color: colors[i % colors.length],
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (final (i, p) in e.parts.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Icon(Icons.square_rounded, size: 14, color: colors[i % colors.length]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        f.categoryInFull(p.category),
                        style: const TextStyle(fontSize: 17),
                      ),
                    ),
                    Text(rupees(p.amount), style: money.copyWith(fontSize: 17)),
                  ],
                ),
              ),
            const SizedBox(height: 10),
          ],
          if (!split && !e.isTransfer)
            FieldRow('Category', f.categoryInFull(e.parts.single.category)),
          FieldRow('Date', longDay(e.date, now)),
          if (e.isExpense) ...[
            FieldRow('Paid by', f.person(e.person)),
            FieldRow('Paid from', f.account(e.from)),
            FieldRow('Paid for', f.person(e.forWhom)),
            FieldRow('Counts in', f.countsIn(e.month)),
          ] else if (e.isIncome) ...[
            FieldRow('Whose', f.person(e.person)),
            FieldRow('Into', f.account(e.to)),
            FieldRow('For month', e.month == outsideBudget ? '' : monthName(e.month, now)),
          ] else ...[
            FieldRow('From', f.account(e.from)),
            FieldRow('To', f.account(e.to)),
          ],
          if (e.typed != e.person || e.isTransfer) FieldRow('Added by', f.person(e.typed)),
          if (f.connected && !r.sent)
            FieldRow(
              'Sent',
              'Not sent yet. ${inBrowser ? 'Keep this page open' : 'It is safe on this phone'}',
            ),
          for (final (i, h) in history.indexed)
            FieldRow(
              i == 0 ? 'Changed' : '',
              '${f.person(h.text('person'))}: ${h.text('what')} (${h.text('when')})',
              faded: true,
            ),
          const Divider(height: 1),
          const SizedBox(height: 18),
          if (mine) ...[
            FilledButton(
              onPressed: () =>
                  Navigator.push(context, MaterialPageRoute(builder: (_) => AddEntryPage(old: e))),
              child: const Text('Change'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () async {
                final nav = Navigator.of(context), bar = ScaffoldMessenger.of(context);
                await f.removeEntry(e);
                nav.pop();
                bar
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      persist: false,
                      content: Text('${f.titleOf(e)} deleted'),
                      action: SnackBarAction(label: 'Undo', onPressed: () => f.restoreEntry(e)),
                    ),
                  );
              },
              child: const Text('Delete'),
            ),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.lock_outline, size: 18, color: C.sub),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Everyone can see this. Only ${f.person(e.typed)}${e.typed == e.person ? '' : ' or ${f.person(e.person)}'} can change or delete it.',
                    style: const TextStyle(fontSize: 15, color: C.sub),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
