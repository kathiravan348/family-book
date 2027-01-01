library;

import 'package:material_ui/material_ui.dart' hide Tab;

import '../family.dart';
import '../gemini.dart';
import '../google.dart';
import '../money.dart';
import '../records.dart';
import '../sync.dart';
import 'add_entry.dart';
import 'look.dart';
import 'scope.dart';
import 'start.dart';

/// Something the person has to do. No internet just now is not.
bool _needsHelp(Syncer s) =>
    s.listens &&
    s.tasksTrouble != null &&
    !const [Trouble.offline, Trouble.busy].contains(s.tasksTrouble!.kind);

/// On Home, only when there is something to say. It shows no amounts.
class WaitingCard extends StatelessWidget {
  const WaitingCard({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.sync, n = s.waiting.length;
    if (n == 0 && !_needsHelp(s)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: C.goldPale,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openWaiting(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                const Icon(Icons.mic_none, color: C.maroon, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        n == 0
                            ? 'Entries from Gemini can\'t be read'
                            : n == 1
                            ? '1 entry waits for your OK'
                            : '$n entries wait for your OK',
                        style: mid,
                      ),
                      Text(n == 0 ? 'Tap to see why' : 'From Gemini', style: small),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: C.sub),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void openWaiting(BuildContext context) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => const WaitingPage()));

/// What was told to Gemini. Nothing counts until the person saves it here.
class WaitingPage extends StatefulWidget {
  const WaitingPage({super.key});
  @override
  State<WaitingPage> createState() => _WaitingPageState();
}

class _WaitingPageState extends State<WaitingPage> {
  /// Everything shown since the page was opened, so that a saved one stays in
  /// its place with a tick.
  final _shown = <Spoken>[];
  final _saved = <String, Entry>{};
  final _saving = <String>{};

  Future<void> _save(Draft d) async {
    final f = context.family;
    // A second tap, or it has just come in from another phone.
    if (f.hasEntry(d.id) || !_saving.add(d.id)) return;
    final e = await f.addEntry(
      id: d.id,
      kind: d.kind,
      amount: d.amount,
      date: d.date!,
      what: d.what,
      from: d.from,
      person: f.me!.id,
      forWhom: d.forWhom,
      month: monthKey(d.date!),
      parts: [Part(d.category, d.amount)],
    );
    if (mounted) setState(() => _saved[d.id] = e);
  }

  Future<void> _change(Draft d) async {
    final e = await Navigator.push<Entry>(
      context,
      MaterialPageRoute(builder: (_) => AddEntryPage(draft: d)),
    );
    if (e != null && mounted) setState(() => _saved[d.id] = e);
  }

  Future<void> _dont(Draft d) async {
    final s = context.sync;
    await s.dontAdd(d.id);
    if (!mounted) return;
    say(context, 'Not added.', action: 'Undo', onAction: () => s.askAgain(d.id));
  }

  @override
  Widget build(BuildContext context) {
    final f = context.family, s = context.sync, waiting = {for (final w in s.waiting) w.id: w};
    for (final w in waiting.values) {
      if (!_shown.any((x) => x.id == w.id)) _shown.add(w);
    }
    final list = [
      for (final w in _shown)
        if (_saved.containsKey(w.id) || waiting.containsKey(w.id)) w,
    ];
    return Scaffold(
      appBar: AppBar(
        title: const FittedBox(fit: BoxFit.scaleDown, child: Text('Waiting for your OK')),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: C.maroon,
          onRefresh: s.run,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            children: [
              if (_needsHelp(s)) ...[
                Note(s.tasksTrouble!.say, color: C.redPale, icon: Icons.cloud_off_outlined),
                const SizedBox(height: 12),
              ],
              if (waiting.isNotEmpty)
                const Text(
                  'You told Gemini about these. Nothing is saved until you tap Save.',
                  style: TextStyle(fontSize: 16, color: C.sub),
                ),
              for (final w in list)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _saved.containsKey(w.id)
                      ? _Done(f, _saved[w.id]!)
                      : _Card(f, understand(f, w), onSave: _save, onChange: _change, onDont: _dont),
                ),
              if (list.isEmpty && !_needsHelp(s)) ...const [
                SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: CircleAvatar(
                    radius: 28,
                    backgroundColor: C.goldPale,
                    child: Icon(Icons.check, size: 32, color: C.maroon),
                  ),
                ),
                SizedBox(height: 14),
                Text(
                  'Nothing is waiting',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600, color: C.maroon),
                ),
                SizedBox(height: 8),
                Text(
                  'Tell Gemini about your next expense, for example "Add 640, vegetables, cash". When you open this app again, it shows here.',
                  style: TextStyle(fontSize: 18, color: C.sub),
                ),
              ],
              const SizedBox(height: 18),
              OutlinedButton(
                onPressed: s.running ? null : () => s.run(mayAsk: true),
                child: Text(s.running ? 'Looking' : 'Look again'),
              ),
              const SizedBox(height: 12),
              const Text(
                'The app can only look at Google Tasks, so tick off the saved ones there yourself. None is ever added twice.',
                style: small,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame(this.children);
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: C.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: C.line, width: 1.5),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );
}

class _Card extends StatelessWidget {
  const _Card(this.f, this.d, {required this.onSave, required this.onChange, required this.onDont});
  final Family f;
  final Draft d;
  final ValueChanged<Draft> onSave, onChange, onDont;

  @override
  Widget build(BuildContext context) {
    final ok = d.missing.isEmpty, twin = twinOf(f, d), now = f.now();
    final expense = d.kind == 'Expense', category = f.categoryInFull(d.category);
    final title = d.what.isNotEmpty
        ? d.what
        : category.isNotEmpty
        ? category
        : 'From Gemini';
    final about = [
      if (d.what.isNotEmpty && category.isNotEmpty) category,
      if (d.from.isNotEmpty) f.account(d.from),
      if (d.date != null) nearDay(d.date!, now),
      if (d.date != null && monthKey(d.date!) != monthKey(now)) f.countsIn(monthKey(d.date!)),
    ].join('. ');

    Widget button(String text, VoidCallback go, {bool main = false}) {
      final small = ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size.fromHeight(48)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6)),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: 'Anek', fontSize: 16, fontWeight: FontWeight.w600),
        ),
      );
      final label = FittedBox(fit: BoxFit.scaleDown, child: Text(text));
      return Expanded(
        flex: main ? 5 : 4,
        child: main
            ? FilledButton(style: small, onPressed: go, child: label)
            : OutlinedButton(style: small, onPressed: go, child: label),
      );
    }

    final save = button(twin == null ? 'Save' : 'Save anyway', () => onSave(d), main: true);
    // With large letters three buttons do not fit side by side.
    final large = MediaQuery.textScalerOf(context).scale(16) > 18;

    return _Frame([
      Row(
        children: [
          Pic(d.category.isEmpty ? Icons.mic_none : picFor(f.mainOf(d.category)), blue: !expense),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: mid),
                if (about.isNotEmpty) Text(about, style: small),
              ],
            ),
          ),
          // Income stays hidden, here too.
          if (expense && d.amount > 0) ...[
            const SizedBox(width: 10),
            Text(
              rupees(d.amount),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
      for (final x in [
        ...d.missing,
        if (d.remark.isNotEmpty) d.remark,
        if (twin != null)
          '${twin.typed == f.me!.id ? 'You' : f.person(twin.typed)} already added ${rupees(d.amount)} for this day. Is it the same one?',
      ])
        Padding(
          padding: const EdgeInsets.only(top: 9),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: C.goldPale, borderRadius: BorderRadius.circular(10)),
            child: Text(x, style: const TextStyle(fontSize: 15)),
          ),
        ),
      const SizedBox(height: 10),
      if (ok && large) ...[
        Row(children: [save]),
        const SizedBox(height: 8),
      ],
      Row(
        children: [
          if (ok && !large) ...[save, const SizedBox(width: 8)],
          ok
              ? button('Change', () => onChange(d))
              : button('Complete it', () => onChange(d), main: true),
          const SizedBox(width: 8),
          button('Don\'t add', () => onDont(d)),
        ],
      ),
    ]);
  }
}

class _Done extends StatelessWidget {
  const _Done(this.f, this.e);
  final Family f;
  final Entry e;
  @override
  Widget build(BuildContext context) {
    final u = e.isExpense && e.month != outsideBudget ? f.use(e.month) : null;
    return _Frame([
      Row(
        children: [
          const Icon(Icons.check, color: C.blue, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              [
                e.isExpense
                    ? 'Saved: ${rupees(e.amount)}, ${f.titleOf(e)}.'
                    : 'Saved: ${f.titleOf(e)}.',
                if (u?.budget != null)
                  u!.left < 0
                      ? '${rupees(-u.left)} over the ${monthName(e.month, f.now())} budget'
                      : '${rupees(u.left)} left in the ${monthName(e.month, f.now())} budget',
              ].join(' '),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: C.blue),
            ),
          ),
        ],
      ),
    ]);
  }
}

/// The part of the Family page about Gemini.
class GeminiSwitch extends StatelessWidget {
  const GeminiSwitch({super.key});

  Future<void> _turn(BuildContext context, bool on) async {
    final s = context.sync;
    if (!on) return s.stopListening();
    final yes = await sure(
      context,
      'Show entries from Gemini?',
      'Gemini writes what you tell it in Google Tasks. Google will ask if this app may view your tasks. The app looks for lines that begin with "FB\u00A0|", passes over all others, and can\'t change any. Nothing is saved until you say so.',
      'Go on',
    );
    if (!yes || !context.mounted) return;
    final ok = await withGoogle(context, 'Looking in Google Tasks', s.startListening);
    if (ok && context.mounted) openWaiting(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.sync, n = s.waiting.length;
    return Column(
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeTrackColor: C.maroon,
          title: const Text('Entries from Gemini', style: mid),
          subtitle: const Text('Shows what you told Gemini, for your OK', style: small),
          value: s.listens,
          onChanged: (v) => _turn(context, v),
        ),
        if (s.listens)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Waiting for your OK', style: mid),
            subtitle: Text(
              _needsHelp(s)
                  ? 'Can\'t be read. Tap to see why'
                  : n == 0
                  ? 'Nothing is waiting'
                  : n == 1
                  ? '1 entry'
                  : '$n entries',
              style: small,
            ),
            trailing: const Icon(Icons.chevron_right, color: C.sub),
            onTap: () => openWaiting(context),
          ),
      ],
    );
  }
}
