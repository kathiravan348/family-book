library;

import 'package:material_ui/material_ui.dart';

import '../family.dart';
import '../money.dart';
import '../records.dart';
import 'accounts.dart';
import 'look.dart';
import 'scope.dart';

/// Adds an entry, or changes [old].
class AddEntryPage extends StatefulWidget {
  const AddEntryPage({super.key, this.old});
  final Entry? old;
  @override
  State<AddEntryPage> createState() => _AddEntryPageState();
}

class _AddEntryPageState extends State<AddEntryPage> {
  String kind = 'Expense';
  int amount = 0;
  List<Part> parts = const [];
  String from = '', to = '', person = '', forWhom = everyone, what = '';

  /// Null means the month of the date, which is nearly always right.
  String? month;
  late DateTime date;
  bool ready = false, saving = false;

  /// Shown above the keys until the person changes something.
  String? wrong;
  Entry? saved;

  @override
  void setState(VoidCallback fn) {
    final before = wrong;
    super.setState(() {
      fn();
      if (wrong == before) wrong = null;
    });
  }

  Family get f => context.family;
  String get inMonth => month ?? monthKey(date);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ready) return;
    ready = true;
    final e = widget.old;
    if (e == null) {
      _fresh();
      return;
    }
    kind = e.kind;
    amount = e.amount;
    parts = e.isTransfer ? const [] : e.parts;
    from = e.from;
    to = e.to;
    person = e.person;
    if (e.isExpense) forWhom = e.forWhom;
    what = e.what;
    date = e.date;
    month = e.month == monthKey(e.date) ? null : e.month;
  }

  void _fresh() {
    final n = f.now();
    date = DateTime(n.year, n.month, n.day);
    amount = 0;
    what = '';
    month = null;
    parts = const [];
    forWhom = everyone;
    person = f.me!.id;
    saved = null;
    _defaults();
  }

  /// Starts from what this person used last time.
  void _defaults() {
    String pick(String slot, bool Function(Account) fits) {
      final can = f.accounts.where(fits).toList();
      if (can.isEmpty) return '';
      final last = f.setting(slot);
      if (can.any((a) => a.id == last && (a.person == person || a.person == everyone))) return last;
      return can
          .firstWhere(
            (a) => a.person == person,
            orElse: () => can.firstWhere((a) => a.person == everyone, orElse: () => can.first),
          )
          .id;
    }

    from = pick(
      'last$kind',
      (a) => kind == 'Transfer' ? a.type != AccountType.loan : a.type.canPay,
    );
    to = kind == 'Income'
        ? pick('lastInto', (a) => a.type == AccountType.bank || a.type == AccountType.cash)
        : '';
  }

  void _setKind(String k) => setState(() {
    kind = k;
    parts = const [];
    month = null;
    person = f.me!.id;
    _defaults();
  });

  void _type(String k) => setState(() {
    final s = k == '<' ? '$amount'.substring(0, '$amount'.length - 1) : '$amount$k';
    final n = s.isEmpty ? 0 : int.parse(s);
    if (n > 999999999) return;
    amount = n;
    if (parts.length == 1) parts = [Part(parts.single.category, n)];
  });

  String get _splitSays => switch (parts.length) {
    0 => 'Choose one',
    1 => f.category(parts.single.category),
    _ => parts.map((p) => '${f.category(p.category)} ${rupees(p.amount)}').join(', '),
  };

  /// What stops this entry from being saved, in the order of the screen.
  String? get _missing {
    if (amount == 0) return 'Type the amount first.';
    if (kind != 'Transfer') {
      if (parts.isEmpty) return 'Choose a category.';
      if (parts.fold(0, (s, p) => s + p.amount) != amount) {
        return 'The split does not add up to ${rupees(amount)}. Tap Category to correct it.';
      }
    }
    if (kind == 'Income' ? to.isEmpty : from.isEmpty) return 'Choose an account.';
    if (kind == 'Transfer' && to.isEmpty) return 'Choose where the money went.';
    if (kind == 'Transfer' && from == to) return 'From and To are the same account.';
    return null;
  }

  String get _hint {
    if (kind == 'Income') return 'Income goes to accounts. The budget does not grow.';
    if (kind == 'Transfer') return 'Moving money is not spending. The budget does not change.';
    if (month == outsideBudget) {
      return 'The ${monthName(monthKey(date), f.now())} budget does not change';
    }
    final u = f.use(inMonth), name = monthName(inMonth, f.now());
    if (u.budget == null) return 'No budget is set for $name yet';
    final old = widget.old;
    final before = old != null && old.isExpense && old.month == inMonth ? old.amount : 0;
    final left = u.left + before - amount;
    return left < 0
        ? '${rupees(left.abs())} over the $name budget'
        : '${rupees(left)} left in the budget after this';
  }

  Future<void> _save() async {
    final missing = _missing;
    if (missing != null) return setState(() => wrong = missing);
    if (saving) return;
    saving = true;
    final old = widget.old, nav = Navigator.of(context);
    if (old != null) {
      await f.changeEntry(old, {
        'amount': amount, 'date': dayKey(date), 'what': what.trim(), 'month': inMonth,
        'from': from, 'person': person, //
        if (kind != 'Expense') 'to': to,
        if (kind == 'Expense') 'for': forWhom,
        if (kind != 'Transfer') 'split': writeParts(parts),
      });
      return nav.pop();
    }
    final e = await f.addEntry(
      kind: kind,
      amount: amount,
      date: date,
      what: what,
      from: kind == 'Income' ? '' : from,
      to: kind == 'Expense' ? '' : to,
      person: person,
      forWhom: forWhom,
      month: inMonth,
      parts: parts,
    );
    if (kind == 'Income') {
      await f.set('lastInto', to);
    } else {
      await f.set('last$kind', from);
    }
    saving = false;
    if (mounted) setState(() => saved = e);
  }

  // ---- choosing ----

  Future<void> _category() async {
    final income = kind == 'Income';
    final got = await choose<String>(
      context,
      income ? 'What kind of income?' : 'What was it for?',
      [for (final c in f.categories(income: income)) (c.id, c.name, picFor(c.id))],
      now: parts.length == 1 ? parts.single.category : null,
      below: [
        if (!income) ...[
          const SizedBox(height: 10),
          Builder(
            builder: (c) => OutlinedButton.icon(
              onPressed: () => Navigator.pop(c, '+split'),
              icon: const Icon(Icons.call_split),
              label: const Text('Split this bill'),
            ),
          ),
        ],
      ],
    );
    if (got == null || !mounted) return;
    if (got != '+split') return setState(() => parts = [Part(got, amount)]);
    if (amount == 0) return setState(() => wrong = 'Type the whole amount first, then split it.');
    final split = await Navigator.push<List<Part>>(
      context,
      MaterialPageRoute(
        builder: (_) => SplitPage(total: amount, parts: parts),
      ),
    );
    if (split != null) setState(() => parts = split);
  }

  Future<void> _account(
    String title,
    String now,
    bool Function(Account) fits,
    void Function(String) put,
  ) async {
    final list = f.accounts.where(fits).toList();
    // The person's own accounts first.
    list.sort((a, b) => (a.person == person ? 0 : 1).compareTo(b.person == person ? 0 : 1));
    final got = await choose<String>(
      context,
      title,
      [for (final a in list) (a.id, a.name, picForAccount(a.type))],
      now: now,
      below: [
        if (list.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('No account yet. Add your bank account or cash first.', style: mid),
          ),
        if (f.canSetBudget)
          Builder(
            builder: (c) => TextButton.icon(
              onPressed: () => Navigator.pop(c, '+new'),
              icon: const Icon(Icons.add),
              label: const Text('Add an account'),
            ),
          ),
      ],
    );
    if (got == null || !mounted) return;
    if (got != '+new') return setState(() => put(got));
    final before = {for (final a in f.accounts) a.id};
    await editAccount(context);
    if (!mounted) return;
    final made = f.accounts.where((a) => !before.contains(a.id) && fits(a));
    if (made.isNotEmpty) setState(() => put(made.first.id));
  }

  Future<void> _person(
    String title,
    List<(String, String, IconData?)> who,
    String now,
    void Function(String) put,
  ) async {
    final got = await choose<String>(context, title, who, now: now);
    if (got != null && mounted) setState(() => put(got));
  }

  Future<void> _date() async {
    final n = f.now();
    final got = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(n.year - 5),
      lastDate: DateTime(n.year, n.month + 2, 0),
    );
    if (got != null) setState(() => date = got);
  }

  Future<void> _month() async {
    final own = monthKey(date), next = nextMonth(own), income = kind == 'Income';
    final got = await choose<String>(
      context,
      income ? 'Income for which month?' : 'Which budget pays for this?',
      [
        for (final m in [own, next]) (m, income ? monthName(m, f.now()) : f.countsIn(m), null),
        if (!income) (outsideBudget, 'Not in the budget (a planned big spend)', null),
      ],
      now: inMonth,
    );
    if (got != null) setState(() => month = got == own ? null : got);
  }

  Future<void> _note() async {
    final box = TextEditingController(text: what);
    final got = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(c).bottom + 20),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: box,
                autofocus: true,
                maxLength: 60,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (s) => Navigator.pop(c, s),
                style: const TextStyle(fontSize: 18),
                decoration: const InputDecoration(labelText: 'Shop or note'),
              ),
              const SizedBox(height: 10),
              FilledButton(onPressed: () => Navigator.pop(c, box.text), child: const Text('Done')),
            ],
          ),
        ),
      ),
    );
    if (got != null) setState(() => what = got.trim());
  }

  @override
  Widget build(BuildContext context) {
    final now = f.now(), editing = widget.old != null;
    if (saved != null) return _done(saved!);
    bool pays(Account a) => a.type.canPay;
    bool holds(Account a) => a.type == AccountType.bank || a.type == AccountType.cash;
    String acc(String id) => id.isEmpty ? 'Choose one' : f.account(id);
    final names = [for (final m in f.canAddFor) (m.id, m.name, null as IconData?)];

    final fields = [
      if (kind != 'Transfer')
        FieldRow('Category', _splitSays, onTap: _category, faded: parts.isEmpty),
      if (kind == 'Expense') ...[
        FieldRow('Counts in', f.countsIn(inMonth), onTap: _month),
        FieldRow(
          'Paid from',
          acc(from),
          onTap: () => _account('Paid from', from, pays, (s) => from = s),
          faded: from.isEmpty,
        ),
        if (names.length > 1)
          FieldRow(
            'Paid by',
            f.person(person),
            onTap: () => _person('Who paid?', names, person, (s) {
              person = s;
              _defaults();
            }),
          ),
        if (f.members.length > 1)
          FieldRow(
            'Paid for',
            f.person(forWhom),
            onTap: () => _person(
              'Who was it for?',
              [
                (everyone, 'Everyone', Icons.people_outline),
                for (final m in f.members) (m.id, m.name, null),
              ],
              forWhom,
              (s) => forWhom = s,
            ),
          ),
      ] else if (kind == 'Income') ...[
        FieldRow(
          'Into',
          acc(to),
          onTap: () => _account('Into which account?', to, holds, (s) => to = s),
          faded: to.isEmpty,
        ),
        if (names.length > 1)
          FieldRow(
            'Whose',
            f.person(person),
            onTap: () => _person('Whose income?', names, person, (s) => person = s),
          ),
        FieldRow('For month', monthName(inMonth, now), onTap: _month),
      ] else ...[
        FieldRow(
          'From',
          acc(from),
          onTap: () => _account('From which account?', from, (_) => true, (s) => from = s),
          faded: from.isEmpty,
        ),
        FieldRow(
          'To',
          acc(to),
          onTap: () => _account('To which account?', to, (_) => true, (s) => to = s),
          faded: to.isEmpty,
        ),
      ],
      FieldRow('Date', nearDay(date, now), onTap: _date),
      FieldRow('Note', what.isEmpty ? 'Add a note' : what, onTap: _note, faded: what.isEmpty),
    ];

    return Scaffold(
      // Typing happens in sheets above this page, so it need not shrink.
      resizeToAvoidBottomInset: false,
      appBar: AppBar(title: Text(editing ? 'Change entry' : 'Add entry')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              children: [
                if (!editing) _Kinds(now: kind, onPick: _setKind),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      rupees(amount),
                      style: const TextStyle(
                        fontSize: 52,
                        height: 1.1,
                        fontWeight: FontWeight.w600,
                        color: C.maroon,
                      ),
                    ),
                  ),
                ),
                ...fields,
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                wrong ?? _hint,
                textAlign: TextAlign.center,
                style: wrong == null
                    ? const TextStyle(fontSize: 15, color: C.sub)
                    : const TextStyle(fontSize: 16, color: C.red, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          _Keys(onKey: _type, onSave: _save, save: editing ? 'Save the change' : 'Save'),
        ],
      ),
    );
  }

  Widget _done(Entry e) => Scaffold(
    appBar: AppBar(title: const Text('Add entry'), automaticallyImplyLeading: false),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 32, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: CircleAvatar(
                radius: 28,
                backgroundColor: C.goldPale,
                child: Icon(Icons.check, size: 32, color: C.maroon),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '${e.kind} of ${rupees(e.amount)} saved',
              style: const TextStyle(
                fontSize: 28,
                height: 1.15,
                fontWeight: FontWeight.w600,
                color: C.maroon,
              ),
            ),
            const SizedBox(height: 12),
            Text(_after(e), style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 12),
            Text(
              f.connected
                  ? 'The others see it when their app next updates. With no internet it stays safe on this phone and is sent when the app is open and online again.'
                  : 'It is saved on this phone only, until you connect Google.',
              style: const TextStyle(fontSize: 16, color: C.sub),
            ),
            const Spacer(),
            FilledButton(onPressed: () => setState(_fresh), child: const Text('Add another')),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
          ],
        ),
      ),
    ),
  );

  String _after(Entry e) {
    if (e.isIncome) return 'Home still shows only the budget.';
    if (e.isTransfer) return 'Moving money is not spending. The budget does not change.';
    if (e.month == outsideBudget) return 'The budget does not change.';
    final u = f.use(e.month), name = monthName(e.month, f.now());
    if (u.budget == null) return 'The family spent ${rupees(u.used)} in $name so far.';
    return u.left < 0
        ? 'The family is ${rupees(u.left.abs())} over the $name budget.'
        : '${rupees(u.left)} is left in the $name budget.';
  }
}

class _Kinds extends StatelessWidget {
  const _Kinds({required this.now, required this.onPick});
  final String now;
  final ValueChanged<String> onPick;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: C.rose, borderRadius: BorderRadius.circular(14)),
    child: Row(
      children: [
        for (final k in const ['Expense', 'Income', 'Transfer'])
          Expanded(
            child: Semantics(
              button: true,
              selected: k == now,
              child: Material(
                color: k == now ? C.maroon : Colors.transparent,
                borderRadius: BorderRadius.circular(11),
                child: InkWell(
                  borderRadius: BorderRadius.circular(11),
                  onTap: k == now ? null : () => onPick(k),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Center(
                      child: Text(
                        k,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: k == now ? C.white : C.maroon,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _Keys extends StatelessWidget {
  const _Keys({required this.onKey, required this.onSave, required this.save});
  final ValueChanged<String> onKey;
  final VoidCallback onSave;
  final String save;

  @override
  Widget build(BuildContext context) => Container(
    color: C.rose,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, 8, 11, 12),
        child: Column(
          children: [
            for (final line in const [
              ['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9'], ['00', '0', '<'], //
            ])
              Row(
                children: [
                  for (final k in line)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(3.5),
                        child: Material(
                          color: C.white,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => onKey(k),
                            child: SizedBox(
                              // Leaves room for the form on a short screen.
                              height: MediaQuery.sizeOf(context).height < 700 ? 40 : 48,
                              child: Center(
                                child: k == '<'
                                    ? const Icon(
                                        Icons.backspace_outlined,
                                        size: 24,
                                        semanticLabel: 'Delete last digit',
                                      )
                                    : Text(
                                        k,
                                        style: const TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(3.5, 4, 3.5, 0),
              child: FilledButton(onPressed: onSave, child: Text(save)),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Shares one bill between categories. The last line always takes the rest.
class SplitPage extends StatefulWidget {
  const SplitPage({super.key, required this.total, required this.parts});
  final int total;
  final List<Part> parts;
  @override
  State<SplitPage> createState() => _SplitPageState();
}

class _SplitPageState extends State<SplitPage> {
  final lines = <({String category, TextEditingController box})>[];
  bool ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ready) return;
    ready = true;
    final cats = context.family.categories(income: false);
    final start = widget.parts.length > 1
        ? widget.parts
        : [
            Part(widget.parts.isEmpty ? cats.first.id : widget.parts.single.category, 0),
            Part(
              cats
                  .firstWhere(
                    (c) => widget.parts.isEmpty
                        ? c != cats.first
                        : c.id != widget.parts.single.category,
                  )
                  .id,
              0,
            ),
          ];
    for (final p in start) {
      lines.add((category: p.category, box: TextEditingController(text: _show(p.amount))));
    }
  }

  @override
  void dispose() {
    for (final l in lines) {
      l.box.dispose();
    }
    super.dispose();
  }

  String _show(int n) => n == 0 ? '' : rupees(n).substring(1);
  int get _typed => lines.fold(0, (s, l) => s + readRupees(l.box.text));

  Future<void> _pick(int i) async {
    final f = context.family;
    final used = {
      for (final (n, l) in lines.indexed)
        if (n != i) l.category,
    };
    final got = await choose<String>(context, 'What was this part for?', [
      for (final c in f.categories(income: false))
        if (!used.contains(c.id)) (c.id, c.name, picFor(c.id)),
    ], now: i < lines.length ? lines[i].category : null);
    if (got == null) return;
    setState(() {
      if (i < lines.length) {
        lines[i] = (category: got, box: lines[i].box);
      } else {
        lines.add((category: got, box: TextEditingController()));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final f = context.family, rest = widget.total - _typed;
    final empty = [
      for (final l in lines)
        if (readRupees(l.box.text) == 0) l,
    ];
    return Scaffold(
      appBar: AppBar(title: Text('Split ${rupees(widget.total)}')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            for (final (i, l) in lines.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _pick(i),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 56),
                          child: Row(
                            children: [
                              Expanded(child: Text(f.category(l.category), style: mid)),
                              const Icon(Icons.expand_more, color: C.sub),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 136,
                      child: RupeeField(
                        l.box,
                        'Amount',
                        autofocus: i == 0,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    if (lines.length > 2)
                      IconButton(
                        tooltip: 'Remove this part',
                        onPressed: () => setState(() => lines.removeAt(i).box.dispose()),
                        icon: const Icon(Icons.close, color: C.sub),
                      ),
                  ],
                ),
              ),
            if (lines.length < f.categories(income: false).length)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _pick(lines.length),
                  icon: const Icon(Icons.add),
                  label: const Text('Add a part'),
                ),
              ),
            const SizedBox(height: 8),
            Note(
              rest == 0
                  ? 'It adds up to ${rupees(widget.total)}.'
                  : rest > 0
                  ? '${rupees(rest)} is still to split.'
                  : 'That is ${rupees(-rest)} too much.',
              color: rest == 0
                  ? C.bluePale
                  : rest > 0
                  ? C.goldPale
                  : C.redPale,
            ),
            if (rest > 0 && empty.length == 1) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => setState(() => empty.single.box.text = _show(rest)),
                child: Text('Put ${rupees(rest)} in ${f.category(empty.single.category)}'),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: rest != 0 || empty.isNotEmpty
                  ? null
                  : () => Navigator.pop(context, [
                      for (final l in lines) Part(l.category, readRupees(l.box.text)),
                    ]),
              child: const Text('Use this split'),
            ),
          ],
        ),
      ),
    );
  }
}
