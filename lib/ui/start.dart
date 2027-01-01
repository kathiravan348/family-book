library;

import 'package:material_ui/material_ui.dart';

import '../google.dart';
import '../money.dart';
import '../place.dart';
import '../records.dart';
import '../sync.dart';
import 'look.dart';
import 'scope.dart';

typedef Login = ({String email, String name});

/// Runs [work] behind a "please wait", and says in plain words what went wrong.
Future<bool> withGoogle(BuildContext context, String doing, Future<void> Function() work) async {
  final nav = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: C.page,
        content: Row(
          children: [
            const CircularProgressIndicator(color: C.maroon),
            const SizedBox(width: 20),
            Expanded(child: Text(doing, style: mid)),
          ],
        ),
      ),
    ),
  );
  String? wrong;
  try {
    await work();
  } on GoogleTrouble catch (e) {
    wrong = e.say;
  } on JoinTrouble catch (e) {
    wrong = e.say;
  } catch (e) {
    // Never leave the person behind a "please wait" that does not end.
    wrong = GoogleTrouble(Trouble.other, '$e').say;
  }
  if (nav.mounted) nav.pop(); // the web version may have locked meanwhile
  if (wrong != null && context.mounted) {
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: C.page,
        title: const Text(
          'That did not work',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
        ),
        content: Text(wrong!, style: const TextStyle(fontSize: 17)),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
      ),
    );
  }
  return wrong == null;
}

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        Expanded(
          child: Container(
            color: C.maroon,
            width: double.infinity,
            child: const SafeArea(
              bottom: false,
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(24),
                  child: ExcludeSemantics(child: _Slip()),
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'One money book for the whole family',
                  style: TextStyle(
                    fontSize: 32,
                    height: 1.12,
                    fontWeight: FontWeight.w600,
                    color: C.maroon,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Everyone logs in on their own phone, types in their own income and spending, and sees it all together.',
                  style: TextStyle(fontSize: 17, color: C.sub),
                ),
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: () async {
                    Login? who;
                    var found = <FoundFamily>[];
                    final sync = context.sync;
                    final ok = await withGoogle(
                      context,
                      'Logging in and looking for your family book',
                      () async {
                        who = await sync.login();
                        found = await sync.find(who!.email);
                        // Exactly one: nothing to ask, so go straight in.
                        if (found.length == 1) await sync.open(who!.email, found.single);
                      },
                    );
                    if (ok && found.length != 1 && context.mounted) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FamilyStartPage(who: who!, found: found),
                        ),
                      );
                    }
                  },
                  child: const Text('Continue with Google'),
                ),
                // The web page is open to anyone who has its address, so there
                // it is only a door to a family book that exists already.
                if (!inBrowser) ...[
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SetUpPage()),
                    ),
                    child: const Text('Try it on this phone first'),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  inBrowser
                      ? 'Only for people who are already in a family book.'
                      : 'You add it all yourself. No bank, UPI or SMS access.',
                  textAlign: TextAlign.center,
                  style: small,
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// The paper slip from the plan's first screen.
class _Slip extends StatelessWidget {
  const _Slip();
  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: -.05,
    child: Container(
      width: 250,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      decoration: BoxDecoration(
        color: C.white,
        borderRadius: BorderRadius.circular(6),
        border: const Border(top: BorderSide(color: C.gold, width: 8)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (a, b) in const [
            ('School fees', '18,000'),
            ('Groceries', '640'),
            ('Medicine', '1,250'),
            ('Petrol', '1,500'), //
          ])
            Container(
              padding: const EdgeInsets.symmetric(vertical: 7),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: C.line)),
              ),
              child: Row(
                children: [
                  Expanded(child: Text(a, style: const TextStyle(fontSize: 16))),
                  Text(b, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          const Padding(
            padding: EdgeInsets.only(top: 9),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Family total',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: C.maroon),
                  ),
                ),
                Text(
                  '21,390',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: C.maroon),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// "Ravi, Priya and Anu"
String familyPeople(FoundFamily f) {
  final n = f.people;
  return n.length < 2 ? n.join() : '${n.sublist(0, n.length - 1).join(', ')} and ${n.last}';
}

/// "3 expenses. Last change 18 December, 9:05 am"
String familyFacts(FoundFamily f) =>
    '${f.expenses} ${f.expenses == 1 ? 'expense' : 'expenses'}. Last change ${clock(f.last)}';

/// Shown only when the app can't know by itself: no family book was found in
/// this Google account, or more than one.
class FamilyStartPage extends StatelessWidget {
  const FamilyStartPage({super.key, required this.who, this.found = const []});
  final Login who;
  final List<FoundFamily> found;

  @override
  Widget build(BuildContext context) {
    Widget card(IconData icon, String a, String b, VoidCallback tap) => Material(
      color: C.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: C.edge, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: tap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Pic(icon),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                    Text(b, style: const TextStyle(fontSize: 16, color: C.sub)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: C.sub),
            ],
          ),
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Your family')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            found.isEmpty
                ? 'You are logged in as ${who.email}. No family book was found in this Google account yet.'
                : 'You are logged in as ${who.email}. This Google account has ${found.length} family books. Which one do you want to open?',
            style: const TextStyle(fontSize: 18),
          ),
          const SizedBox(height: 18),
          for (final f in found) ...[
            card(Icons.menu_book_outlined, familyPeople(f), familyFacts(f), () async {
              final sync = context.sync, nav = Navigator.of(context);
              final ok = await withGoogle(
                context,
                'Opening your family book',
                () => sync.open(who.email, f),
              );
              if (ok) nav.popUntil((r) => r.isFirst);
            }),
            const SizedBox(height: 12),
          ],
          if (found.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('None of these?', style: head),
            const SizedBox(height: 10),
          ],
          if (!inBrowser) ...[
            card(
              Icons.home_outlined,
              'Start a new family',
              'You become the admin and invite the others',
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => SetUpPage(who: who))),
            ),
            const SizedBox(height: 12),
          ],
          card(
            Icons.people_outline,
            'Join my family',
            'Someone at home has shared the family sheets with you',
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => JoinPage(who: who))),
          ),
          const SizedBox(height: 18),
          const Note(
            'Only people the admin invites can open your family\'s money book.',
            color: C.rose,
            icon: Icons.lock_outline,
          ),
        ],
      ),
    );
  }
}

/// The first facts: a name, the budget, and what is in hand today.
class SetUpPage extends StatefulWidget {
  const SetUpPage({super.key, this.who});

  /// Null when trying the app without Google.
  final Login? who;
  @override
  State<SetUpPage> createState() => _SetUpPageState();
}

class _SetUpPageState extends State<SetUpPage> {
  late final name = TextEditingController(text: widget.who?.name.split(' ').first ?? '');
  final budget = TextEditingController(), bank = TextEditingController();
  final cash = TextEditingController(), card = TextEditingController();
  String? wrong;
  bool busy = false;

  @override
  void dispose() {
    for (final c in [name, budget, bank, cash, card]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _go() async {
    final who = name.text.trim();
    if (who.isEmpty) return setState(() => wrong = 'Type your name first.');
    if (busy) return;
    busy = true;
    final f = context.family, sync = context.sync, nav = Navigator.of(context);
    await f.start(who, email: widget.who?.email ?? '');
    final me = f.me!.id;
    await f.addAccount('$who\'s bank', AccountType.bank, me, readRupees(bank.text));
    await f.addAccount('Cash', AccountType.cash, everyone, readRupees(cash.text));
    if (card.text.isNotEmpty) {
      await f.addAccount('$who\'s credit card', AccountType.card, me, readRupees(card.text));
    }
    if (budget.text.isNotEmpty && readRupees(budget.text) > 0) {
      await f.setBudget(monthKey(f.now()), readRupees(budget.text));
    }
    // Everything is on the phone now. If Google stops half way, the Family
    // page offers to go on from there.
    if (widget.who != null && mounted) {
      await withGoogle(
        context,
        'Making your two family sheets',
        () => sync.startSheets(widget.who!.email),
      );
    }
    nav.popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final month = monthName(monthKey(context.family.now()), context.family.now());
    return Scaffold(
      appBar: AppBar(title: const Text('Set up your book')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextField(
              controller: name,
              textCapitalization: TextCapitalization.words,
              style: const TextStyle(fontSize: 18),
              decoration: const InputDecoration(labelText: 'Your name in the family'),
            ),
            const SizedBox(height: 22),
            Text('Budget for $month', style: head),
            const Text('Home shows only this. You can change it any time.', style: small),
            const SizedBox(height: 10),
            RupeeField(budget, 'What the family may spend'),
            const SizedBox(height: 22),
            const Text('What you have today', style: head),
            const Text(
              'Always covered in the app until you tap Show. Leave empty if you like.',
              style: small,
            ),
            const SizedBox(height: 10),
            RupeeField(bank, 'In your bank account'),
            const SizedBox(height: 12),
            RupeeField(cash, 'Cash at home'),
            const SizedBox(height: 12),
            RupeeField(card, 'To pay on your credit card'),
            const SizedBox(height: 22),
            if (widget.who == null) ...[
              const Note(
                'This stays on this phone only. You can connect Google later and nothing is lost.',
                icon: Icons.phone_android,
              ),
              const SizedBox(height: 16),
            ],
            if (wrong != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(wrong!, style: const TextStyle(fontSize: 16, color: C.red)),
              ),
            FilledButton(
              onPressed: _go,
              child: Text(widget.who == null ? 'Start' : 'Make our family book'),
            ),
          ],
        ),
      ),
    );
  }
}

class JoinPage extends StatelessWidget {
  const JoinPage({super.key, required this.who});
  final Login who;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Join your family')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Google now shows you a list of sheets. Choose these two, only this once.',
          style: TextStyle(fontSize: 18),
        ),
        const SizedBox(height: 16),
        for (final (a, b) in const [
          ('Family budget', 'Budget and spending'), //
          ('Kept aside', 'Accounts and income. Hidden until you tap'),
        ])
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: C.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: C.edge),
            ),
            child: Row(
              children: [
                const Pic(Icons.table_chart_outlined),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a, style: mid.copyWith(fontSize: 18)),
                      Text(b, style: small.copyWith(fontSize: 15)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 6),
        Text(
          'Can\'t see them? Ask the admin to share them with ${who.email}.',
          style: const TextStyle(fontSize: 16, color: C.sub),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () async {
            final sync = context.sync, nav = Navigator.of(context);
            final ok = await withGoogle(
              context,
              'Opening the family sheets',
              () => sync.join(who.email),
            );
            if (ok) nav.popUntil((r) => r.isFirst);
          },
          child: const Text('Choose the two sheets'),
        ),
      ],
    ),
  );
}
