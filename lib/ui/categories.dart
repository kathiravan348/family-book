library;

import 'package:material_ui/material_ui.dart';

import '../family.dart';
import '../records.dart';
import 'look.dart';
import 'scope.dart';

/// Lets the person choose a category and then, if it has any, a sub-category.
/// Returns its id, '+split' for "Split this bill", or null if they close it.
/// [not] are the ones already used on the same bill.
Future<String?> pickCategory(
  BuildContext context,
  String title, {
  String? now,
  Set<String> not = const {},
  bool split = false,
  bool income = false,
}) async {
  putKeyboardAway();
  while (true) {
    final f = context.family;
    final got = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _Picker(f, title, now: now, not: not, split: split, income: income),
    );
    if (got != '+edit' || !context.mounted) return got;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CategoriesPage(income: income)),
    );
    if (!context.mounted) return null;
  }
}

class _Picker extends StatefulWidget {
  const _Picker(
    this.f,
    this.title, {
    this.now,
    required this.not,
    required this.split,
    required this.income,
  });
  final Family f;
  final String title;
  final String? now;
  final Set<String> not;
  final bool split, income;
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  /// The category whose sub-categories are shown.
  Category? open;

  /// What this person chose last, so that everyday things take one tap. Not a
  /// category that has sub-categories: a tap on it should show them.
  late final List<String> lately = () {
    if (widget.income) return <String>[];
    final f = widget.f, me = f.me?.id, can = <String>{};
    for (final c in f.categories(income: false)) {
      final subs = f.subCategories(c.id);
      can.addAll(subs.isEmpty ? [c.id] : [for (final s in subs) s.id]);
    }
    return {
      for (final e in f.entries.where((e) => e.isExpense && e.typed == me).take(40))
        for (final p in e.parts)
          if (can.contains(p.category) && !widget.not.contains(p.category)) p.category,
    }.take(3).toList();
  }();

  Widget _row(
    String text, {
    IconData? icon,
    bool on = false,
    bool more = false,
    required VoidCallback tap,
  }) => Semantics(
    button: true,
    selected: on,
    child: InkWell(
      onTap: tap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Row(
          children: [
            if (icon != null) ...[Pic(icon), const SizedBox(width: 12)],
            Expanded(child: Text(text, style: mid)),
            if (on) const Icon(Icons.check, color: C.maroon),
            if (more) const Icon(Icons.chevron_right, color: C.sub),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final f = widget.f, o = open, now = widget.now;
    void take(String id) => Navigator.pop(context, id);
    bool free(String id) => !widget.not.contains(id);
    final mains = f.categories(income: widget.income);
    return PopScope(
      canPop: o == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => open = null);
      },
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .82),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(o == null ? 20 : 8, 0, 20, 8),
                child: Row(
                  children: [
                    if (o != null)
                      IconButton(
                        tooltip: 'All categories',
                        onPressed: () => setState(() => open = null),
                        icon: const Icon(Icons.arrow_back),
                      ),
                    Expanded(
                      child: Text(
                        o == null ? widget.title : o.name,
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ListView(
                  key: ValueKey(o?.id),
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  children: o == null
                      ? [
                          if (lately.isNotEmpty) ...[
                            const Text('Used lately', style: small),
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final id in lately)
                                  ActionChip(
                                    backgroundColor: C.goldPale,
                                    side: const BorderSide(color: C.gold),
                                    avatar: Icon(picFor(f.mainOf(id)), color: C.maroon, size: 18),
                                    label: Text(
                                      f.category(id),
                                      style: const TextStyle(
                                        fontFamily: 'Anek',
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                        color: C.ink,
                                      ),
                                    ),
                                    onPressed: () => take(id),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                          ],
                          for (final c in mains)
                            if (f.subCategories(c.id).where((s) => free(s.id)).isNotEmpty)
                              _row(
                                c.name,
                                icon: picFor(c.id),
                                on: now != null && f.mainOf(now) == c.id,
                                more: true,
                                tap: () => setState(() => open = c),
                              )
                            else if (free(c.id))
                              _row(
                                c.name,
                                icon: picFor(c.id),
                                on: now == c.id,
                                tap: () => take(c.id),
                              ),
                        ]
                      : [
                          for (final s in f.subCategories(o.id))
                            if (free(s.id)) _row(s.name, on: now == s.id, tap: () => take(s.id)),
                          if (free(o.id))
                            _row('No sub-category', on: now == o.id, tap: () => take(o.id)),
                        ],
                ),
              ),
              // Always in sight, however long the list is.
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.split && o == null)
                      OutlinedButton.icon(
                        onPressed: () => take('+split'),
                        icon: const Icon(Icons.call_split),
                        label: const Text('Split this bill'),
                      ),
                    if (f.canSetCategories)
                      TextButton.icon(
                        onPressed: () => take('+edit'),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Add or change categories'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Every category of the family: for expenses with their sub-categories, and
/// for income.
class CategoriesPage extends StatefulWidget {
  const CategoriesPage({super.key, this.income = false});

  /// Which of the two to show first.
  final bool income;
  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  final open = <String>{};
  late bool income = widget.income;

  @override
  Widget build(BuildContext context) {
    final f = context.family, can = f.canSetCategories;
    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          Switcher(
            names: const ['Expenses', 'Income'],
            at: income ? 1 : 0,
            onPick: (i) => setState(() => income = i == 1),
          ),
          const SizedBox(height: 12),
          if (can)
            FilledButton.icon(
              onPressed: () => _name(
                context,
                income ? 'New income category' : 'New category',
                add: (name) => f.addCategory(name, income: income),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Add a category'),
            )
          else
            const Note('Only an adult in the family can change these.', icon: Icons.lock_outline),
          const SizedBox(height: 10),
          if (income)
            for (final c in f.categories(income: true)) _income(context, c, can)
          else
            for (final c in f.categories(income: false)) ..._category(context, f, c, can),
        ],
      ),
    );
  }

  Widget _income(BuildContext context, Category c, bool can) => InkWell(
    onTap: can ? () => _name(context, 'Income category', old: c) : null,
    child: Container(
      constraints: const BoxConstraints(minHeight: 60),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: C.line)),
      ),
      child: Row(
        children: [
          Pic(picFor(c.id), blue: true),
          const SizedBox(width: 12),
          Expanded(child: Text(c.name, style: mid)),
          if (can) const Icon(Icons.edit_outlined, color: C.sub, size: 20),
        ],
      ),
    ),
  );

  List<Widget> _category(BuildContext context, Family f, Category c, bool can) {
    final subs = f.subCategories(c.id), on = open.contains(c.id);
    return [
      Semantics(
        button: true,
        expanded: on,
        child: InkWell(
          onTap: () => setState(() => on ? open.remove(c.id) : open.add(c.id)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Row(
              children: [
                Pic(picFor(c.id)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.name, style: mid),
                      Text(
                        subs.isEmpty
                            ? 'No sub-categories'
                            : subs.length == 1
                            ? '1 sub-category'
                            : '${subs.length} sub-categories',
                        style: small,
                      ),
                    ],
                  ),
                ),
                Icon(on ? Icons.expand_less : Icons.expand_more, color: C.sub),
              ],
            ),
          ),
        ),
      ),
      if (on)
        Padding(
          padding: const EdgeInsets.only(left: 54, bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final s in subs)
                InkWell(
                  onTap: can ? () => _name(context, 'Sub-category', old: s) : null,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Row(
                      children: [
                        Expanded(child: Text(s.name, style: const TextStyle(fontSize: 17))),
                        if (can) const Icon(Icons.edit_outlined, color: C.sub, size: 20),
                      ],
                    ),
                  ),
                ),
              if (can)
                Wrap(
                  spacing: 12,
                  children: [
                    TextButton.icon(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: () => _name(
                        context,
                        'New sub-category of ${c.name}',
                        add: (name) => f.addCategory(name, under: c.id),
                      ),
                      icon: const Icon(Icons.add),
                      label: const Text('Add a sub-category'),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: () => _name(context, 'Category', old: c),
                      icon: const Icon(Icons.edit_outlined),
                      label: Text('Change ${c.name}'),
                    ),
                  ],
                ),
            ],
          ),
        ),
      const Divider(height: 1),
    ];
  }

  /// Asks for a name: for something new with [add], or to change [old].
  Future<void> _name(
    BuildContext context,
    String title, {
    Category? old,
    Future<String?> Function(String)? add,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _NameSheet(context.family, title, old: old, add: add),
  );
}

class _NameSheet extends StatefulWidget {
  const _NameSheet(this.f, this.title, {this.old, this.add});
  final Family f;
  final String title;
  final Category? old;
  final Future<String?> Function(String)? add;
  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final box = TextEditingController(text: widget.old?.name ?? '');
  String? wrong;
  bool busy = false;

  @override
  void dispose() {
    box.dispose();
    super.dispose();
  }

  Future<void> _do(Future<String?> Function() work) async {
    if (busy) return;
    busy = true;
    final said = await work();
    busy = false;
    if (!mounted) return;
    said == null ? Navigator.pop(context) : setState(() => wrong = said);
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.f, old = widget.old;
    void save() => _do(() => old == null ? widget.add!(box.text) : f.renameCategory(old, box.text));
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 14),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
              const SizedBox(height: 14),
              TextField(
                controller: box,
                autofocus: true,
                maxLength: 30,
                textCapitalization: TextCapitalization.sentences,
                style: const TextStyle(fontSize: 18),
                decoration: InputDecoration(labelText: 'Name', errorText: wrong),
                onSubmitted: (_) => save(),
              ),
              const SizedBox(height: 6),
              FilledButton(onPressed: save, child: const Text('Save')),
              if (old != null) ...[
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () async {
                    final yes = await sure(
                      context,
                      'Remove ${old.name}?',
                      'Nobody can choose it any more. Past entries keep it, and the totals stay the same.',
                      'Remove',
                    );
                    if (yes) await _do(() => f.removeCategory(old));
                  },
                  child: Text('Remove ${old.name}'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
