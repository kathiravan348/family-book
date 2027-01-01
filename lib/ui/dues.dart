library;

import 'package:material_ui/material_ui.dart' hide Tab;

import '../dues.dart';
import '../money.dart';
import '../records.dart';
import 'accounts.dart';
import 'look.dart';
import 'planned.dart';
import 'scope.dart';

/// How a card stands, in a few words and without any amount.
String aboutCard(CardNow c, DateTime now) => switch (c.stand) {
  Stand.unknown => 'to pay',
  Stand.nothing => 'no bill to pay',
  Stand.paid => 'bill paid',
  Stand.late => 'bill is late',
  Stand.taking => 'was the bill debited?',
  _ when c.card.autoFrom.isNotEmpty && c.due != null => 'auto debit on ${shortDay(c.due!, now)}',
  _ => c.due == null ? 'bill to pay' : 'pay the bill by ${shortDay(c.due!, now)}',
};

String aboutLoan(LoanNow l) => switch (l.months) {
  _ when l.loan.monthly == 0 => 'The monthly payment is not typed yet',
  null => '',
  0 => 'No payments left',
  final n => l.exact ? _months(n) : 'About ${_months(n)}',
};

String _months(int n) => n == 1 ? '1 month left' : '$n months left';

/// One credit card or one loan. Its amounts are covered, unless they were
/// already shown on the page before.
class DuesPage extends StatefulWidget {
  const DuesPage(this.id, {super.key, this.show = false});
  final String id;
  final bool show;
  @override
  State<DuesPage> createState() => _DuesPageState();
}

class _DuesPageState extends State<DuesPage> {
  late bool show = widget.show;

  String amt(int n) => show ? rupees(n) : covered;
  void _flip() => setState(() => show = !show);

  @override
  Widget build(BuildContext context) {
    final f = context.family, r = f.find(Tab.accounts, widget.id);
    // Someone may remove the account while this page is open.
    if (r == null || r.removed) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This account was removed.', style: mid)),
      );
    }
    final a = Account(r), now = f.now(), isCard = a.type == AccountType.card;
    final (top, body) = isCard ? _card(CardNow(f, a), now) : _loan(LoanNow(f, a), now);
    return Scaffold(
      appBar: AppBar(title: Text(a.name)),
      body: Column(
        children: [
          top,
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              children: [
                ...body,
                const SizedBox(height: 22),
                if (f.canSetBudget)
                  OutlinedButton(
                    onPressed: () => editAccount(context, old: a),
                    child: Text(isCard ? 'Change this card' : 'Change this loan'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  (Widget, List<Widget>) _card(CardNow c, DateTime now) {
    final a = c.card, adult = context.family.canSetBudget, over = c.free < 0;
    final from = context.family.account(a.autoFrom);
    String day(DateTime? d) => shortDay(d!, now);
    final top = CoveredTop(
      label: 'Used so far and not paid yet',
      amount: amt(c.used),
      shown: show,
      onTap: _flip,
      below: [
        if (a.limit > 0) ...[
          const SizedBox(height: 8),
          if (show) ...[
            PartsBar([(c.used, C.pink), (over ? 0 : c.free, C.gold)]),
            const SizedBox(height: 8),
          ],
          TwoWords(
            'Limit ${amt(a.limit)}',
            over ? 'Over the limit by ${amt(-c.free)}' : 'Free ${amt(c.free)}',
          ),
        ],
      ],
    );
    if (c.made == null) {
      return (
        top,
        [
          const SizedBox(height: 18),
          Note(
            adult
                ? 'Tap "Change this card" and type its limit, the day its bill comes and the last day to pay. Then you see each bill here.'
                : 'An adult can add the limit and the bill day of this card.',
            icon: Icons.lightbulb_outline,
          ),
        ],
      );
    }
    final made = day(c.made), next = day(c.next);
    return (
      top,
      [
        PartTitle('Bill of $made', c.stand),
        if (c.stand == Stand.unknown)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'The app knows this card only since ${day(readDay(a.since))}, so it can\'t add up this bill. ${adult ? 'Type what the bank\'s bill says. If you paid it before that day, leave it.' : ''}',
              style: const TextStyle(fontSize: 16),
            ),
          )
        else ...[
          AmountLine(c.typed ? 'Bill, as the bank says' : 'Bill generated', amt(c.billed!)),
          AmountLine('Paid', amt(c.paid)),
          AmountLine(
            'Left to pay',
            amt(c.left),
            strong: true,
            note: !c.stand.isOpen || c.due == null ? null : whenDue(billOf(c)!, now, from: from),
          ),
        ],
        if (c.missing > 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Note(
              'The bank\'s bill is ${amt(c.missing)} more than your entries. An entry or a bank charge may be missing. Add it with +.',
              icon: Icons.info_outline,
            ),
          ),
        const SizedBox(height: 14),
        if (billOf(c) case final d?) PayButtons(d, paid: 'I paid this bill'),
        if (adult)
          TextButton(
            onPressed: () => _bill(c),
            child: Text(
              c.stand == Stand.unknown ? 'Type the bill' : 'The bank\'s bill says another amount',
              textAlign: TextAlign.center,
            ),
          ),
        PartTitle('Next bill, in progress', null),
        if (c.stand == Stand.unknown)
          Text('The next bill comes on $next.', style: const TextStyle(fontSize: 16))
        else
          AmountLine('Not on a bill yet', amt(c.fresh), note: 'The next bill comes on $next'),
      ],
    );
  }

  (Widget, List<Widget>) _loan(LoanNow l, DateTime now) {
    final a = l.loan, n = l.months;
    final top = CoveredTop(
      label: 'Loan balance left to pay',
      amount: amt(l.left),
      shown: show,
      onTap: _flip,
      below: [
        if (n != null) ...[
          const SizedBox(height: 6),
          TwoWords(
            n == 0 ? 'No payments left' : '${l.exact ? '' : 'About '}${_months(n)}',
            n == 0 ? '' : 'Until ${monthAndYear(l.last)}',
          ),
        ],
      ],
    );
    if (a.monthly == 0) {
      return (
        top,
        [
          const SizedBox(height: 18),
          Note(
            context.family.canSetBudget
                ? 'Tap "Change this loan" and type what you pay every month and how many months are left.'
                : 'An adult can add the monthly payment of this loan.',
            icon: Icons.lightbulb_outline,
          ),
        ],
      );
    }
    final f = context.family, this_ = monthKey(now), name = monthName(l.month, now);
    final due = paymentOf(f, l, l.month);
    final when = due?.day == null ? null : whenDue(due!, now, from: f.account(a.autoFrom));
    return (
      top,
      [
        if (l.done) ...[
          PartTitle('${monthName(this_, now)} payment', Stand.paid),
          AmountLine('Paid', amt(l.paidNow)),
        ],
        if (due != null && l.month.compareTo(this_) <= 0) ...[
          PartTitle('$name payment', l.stand),
          AmountLine('Monthly payment', amt(a.monthly)),
          if (l.paid > 0) AmountLine('Paid', amt(l.paid)),
          AmountLine('Left to pay', amt(l.toPay), strong: true, note: when),
          const SizedBox(height: 14),
          PayButtons(due, paid: 'I paid for $name'),
        ] else if (due != null) ...[
          PartTitle('$name payment', l.stand),
          AmountLine('To pay', amt(l.toPay), note: when),
        ],
        PartTitle('Until the end', null),
        AmountLine('Months left', n == 0 ? 'None' : '${l.exact ? '' : 'About '}$n'),
        if (n != 0) ...[
          AmountLine('Last payment', monthAndYear(l.last)),
          if (l.exact)
            AmountLine('All payments together', amt(l.whole), note: 'With the interest in them')
          else
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                'Worked out without interest, so it can take longer. Type the months left to see it exactly.',
                style: small,
              ),
            ),
        ],
        if (l.exact)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              'The bank adds interest to a loan. Correct the balance here when the bank tells you a new one.',
              style: small,
            ),
          ),
      ],
    );
  }

  Future<void> _bill(CardNow c) => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => _BillSheet(c),
  );
}

class _BillSheet extends StatefulWidget {
  const _BillSheet(this.now);
  final CardNow now;
  @override
  State<_BillSheet> createState() => _BillSheetState();
}

class _BillSheetState extends State<_BillSheet> {
  late final amount = TextEditingController(
    text: widget.now.typed ? rupees(widget.now.billed!).substring(1) : '',
  );

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = context.family, c = widget.now, nav = Navigator.of(context);
    Future<void> put(int? n) async {
      await f.setBill(c.card, c.made!, n);
      nav.pop();
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'The bill of ${shortDay(c.made!, f.now())}',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              RupeeField(
                amount,
                'Total on the bank\'s bill',
                autofocus: true,
                onChanged: (_) => setState(() {}),
                help: 'The whole bill, also if you paid a part of it',
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: amount.text.isEmpty ? null : () => put(readRupees(amount.text)),
                child: const Text('Save'),
              ),
              if (c.typed)
                TextButton(
                  onPressed: () => put(null),
                  child: const Text('Add it up from the entries again'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Side by side, or below each other when the letters are large.
class TwoWords extends StatelessWidget {
  const TwoWords(this.a, this.b, {super.key});
  final String a, b;
  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    spacing: 18,
    children: [
      for (final s in [a, b])
        if (s.isNotEmpty) Text(s, style: const TextStyle(fontSize: 16, color: C.onMaroon)),
    ],
  );
}

/// How a payment stands: a word with a picture, never only a colour.
class StandSign extends StatelessWidget {
  const StandSign(this.stand, {super.key});
  final Stand stand;
  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (stand) {
      Stand.paid || Stand.nothing => (C.bluePale, Icons.check),
      Stand.late => (C.redPale, Icons.warning_amber),
      Stand.taking => (C.goldPale, Icons.autorenew),
      Stand.planned => (C.rose, Icons.event_outlined),
      _ => (C.goldPale, Icons.schedule),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17),
          const SizedBox(width: 6),
          Text(stand.title, style: const TextStyle(fontSize: 15)),
        ],
      ),
    );
  }
}

/// The name of a part of the page, and how it stands.
class PartTitle extends StatelessWidget {
  const PartTitle(this.text, this.stand, {super.key});
  final String text;
  final Stand? stand;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 4),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 4,
      children: [
        Text(text, style: head.copyWith(color: C.maroon)),
        if (stand != null && stand != Stand.unknown) StandSign(stand!),
      ],
    ),
  );
}

/// What an amount is, and the amount.
class AmountLine extends StatelessWidget {
  const AmountLine(this.label, this.value, {super.key, this.note, this.strong = false});
  final String label, value;
  final String? note;
  final bool strong;
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 46),
    padding: const EdgeInsets.symmetric(vertical: 8),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: C.line)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: strong ? head : mid),
              if (note != null) Text(note!, style: small),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Text(value, style: money),
      ],
    ),
  );
}
