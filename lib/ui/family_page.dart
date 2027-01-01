library;

import 'package:material_ui/material_ui.dart';

import '../google.dart';
import '../money.dart';
import '../place.dart';
import '../records.dart';
import '../sync.dart';
import 'categories.dart';
import 'look.dart';
import 'pin.dart';
import 'scope.dart';
import 'start.dart';
import 'waiting.dart';

class FamilyPage extends StatelessWidget {
  const FamilyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final f = context.family, s = context.sync, lock = context.lock, me = f.me!;
    final last = DateTime.tryParse(f.setting('lastSync'));

    String about(Member m) => m.isProfile
        ? 'No phone, others add for them'
        : m.id == me.id
        ? 'You'
        : m.joined
        ? 'Own login'
        : 'Invited, not joined yet';

    return Scaffold(
      appBar: AppBar(title: const Text('Our family'), automaticallyImplyLeading: false),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          if (f.connected)
            const Note(
              'Everyone sees everything. Home shows only the budget. Balances and income open with a tap.',
            )
          else ...[
            const Note(
              'Your book is only on this phone. If the phone is lost, so is the book. Connect Google to keep a copy and to invite your family.',
              icon: Icons.phone_android,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: me.isAdmin ? () => _connect(context) : null,
              child: const Text('Connect Google'),
            ),
          ],
          const SizedBox(height: 10),
          for (final m in f.members)
            InkWell(
              onTap: f.canInvite && m.id != me.id ? () => _member(context, m) : null,
              child: Container(
                constraints: const BoxConstraints(minHeight: 60),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: C.line)),
                ),
                child: Row(
                  children: [
                    Letter(m.name),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.name, style: mid),
                          Text(about(m), style: small),
                        ],
                      ),
                    ),
                    Text(m.role, style: const TextStyle(fontSize: 16, color: C.sub)),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
          if (f.canInvite)
            OutlinedButton.icon(
              onPressed: () =>
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const InvitePage())),
              icon: const Icon(Icons.person_add_alt),
              label: const Text('Add someone'),
            ),
          const SizedBox(height: 14),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Pic(Icons.sell_outlined),
            title: const Text('Categories', style: mid),
            subtitle: const Text('For expenses and income', style: small),
            trailing: const Icon(Icons.chevron_right, color: C.sub),
            onTap: () =>
                Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoriesPage())),
          ),
          const SizedBox(height: 14),
          Text(inBrowser ? 'In this browser' : 'On this phone', style: head),
          if (inBrowser)
            const BrowserLockLines()
          else
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: C.maroon,
              title: const Text('App lock', style: mid),
              subtitle: const Text('This phone\'s fingerprint or PIN', style: small),
              value: lock.on,
              onChanged: (v) async {
                final wrong = await lock.turn(v);
                if (wrong != null && context.mounted) say(context, wrong);
              },
            ),
          if (f.connected) ...[
            const Divider(height: 1),
            const GeminiSwitch(),
            const Divider(height: 1),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Family sheets', style: mid),
              subtitle: Text(
                [
                  if (last != null) 'Last updated ${clock(last)}',
                  if (f.unsent > 0) '${f.unsent} not sent yet',
                  if (s.unreadable > 0)
                    '${s.unreadable} ${s.unreadable == 1 ? 'row' : 'rows'} in the sheets can\'t be read',
                ].join('. '),
                style: small,
              ),
              trailing: const Icon(Icons.open_in_new, color: C.sub, size: 20),
              onTap: () async {
                final got = await choose<String>(
                  context,
                  'Open in Google Sheets',
                  const [
                    ('budgetSheet', 'Family budget', Icons.table_chart_outlined),
                    ('keptSheet', 'Kept aside', Icons.lock_outline),
                  ],
                  below: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        [
                          'Only look there. Make changes in the app.',
                          if (f.hasFolder)
                            'The app put both in the folder "$folderTitle" in your Google Drive.',
                        ].join(' '),
                        style: small,
                      ),
                    ),
                  ],
                );
                if (got != null) await s.sheets.access.openSheet(f.setting(got));
              },
            ),
            if (s.trouble != null)
              Note(s.trouble!.say, color: C.redPale, icon: Icons.cloud_off_outlined),
          ],
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(f.connected ? 'Log out' : 'Empty this phone', style: mid),
            subtitle: Text(
              f.connected ? f.setting('email') : 'Start again from the first screen',
              style: small,
            ),
            trailing: const Icon(Icons.logout, color: C.sub, size: 20),
            onTap: () => _leave(context),
          ),
        ],
      ),
    );
  }

  /// Sends this phone's book to Google. If that account already has a family
  /// book, the person says which of the two to go on with.
  Future<void> _connect(BuildContext context) async {
    final f = context.family, s = context.sync;
    Login? who;
    var found = <FoundFamily>[];
    final ok = await withGoogle(context, 'Logging in and looking for your family book', () async {
      who = await s.login();
      found = await s.find(who!.email);
    });
    if (!ok || !context.mounted) return;
    // This phone's own sheets, from a start that stopped half way, go on.
    found = [
      for (final x in found)
        if (x.id != f.setting('familyId')) x,
    ];
    FoundFamily? other;
    if (found.isNotEmpty) {
      final pick = await choose<Object>(context, 'This Google account already has a family book', [
        for (final x in found) (x, 'Open the book of ${familyPeople(x)}', Icons.menu_book_outlined),
        ('new', 'Keep this phone\'s book and make new sheets', Icons.add),
      ]);
      if (pick == null || !context.mounted) return;
      if (pick is FoundFamily) {
        final sureOfIt = await sure(
          context,
          'Open that book?',
          'What you typed on this phone is not in that book. It will be gone for good.',
          'Open it',
        );
        if (!sureOfIt || !context.mounted) return;
        other = pick;
      }
    }
    await withGoogle(
      context,
      other == null ? 'Making your two family sheets' : 'Opening your family book',
      () => other == null ? s.startSheets(who!.email) : s.open(who!.email, other),
    );
  }

  Future<void> _leave(BuildContext context) async {
    final f = context.family, s = context.sync, lock = context.lock;
    if (f.connected && f.unsent > 0) await s.run();
    if (!context.mounted) return;
    final n = f.unsent;
    final ok = await sure(
      context,
      f.connected ? 'Log out?' : 'Empty this phone?',
      !f.connected
          ? 'Everything you typed is only on this phone. It will be gone for good.'
          : n > 0
          ? '$n ${n == 1 ? 'thing is' : 'things are'} not sent to the family yet and will be lost. Connect to the internet first to keep them.'
          : inBrowser
          ? 'The family sheets keep everything. On a shared computer, also log out of Google in this browser.'
          : 'The family sheets keep everything. You can log in again any time.',
      !f.connected
          ? 'Empty it'
          : n > 0
          ? 'Log out and lose them'
          : 'Log out',
    );
    if (!ok) return;
    await s.rest();
    await f.clear();
    await lock.leave();
  }

  Future<void> _member(BuildContext context, Member m) async {
    final f = context.family, s = context.sync;
    final got = await choose<String>(context, m.name, [
      if (!m.isProfile && f.connected) ('share', 'Share the sheets again', Icons.share_outlined),
      if (!m.isProfile)
        ('role', m.role == 'Child' ? 'Make an adult' : 'Make a child', Icons.swap_vert),
      ('remove', 'Remove from the family', Icons.person_remove_outlined),
    ]);
    if (got == null || !context.mounted) return;
    if (got == 'role') {
      return f.changeMember(m, {'role': m.role == 'Child' ? 'Adult' : 'Child'});
    }
    if (got == 'share') {
      final ok = await withGoogle(context, 'Sharing the sheets', () => s.shareAgain(m));
      if (ok && context.mounted) say(context, 'Shared again with ${m.email}.');
      return;
    }
    final yes = await sure(
      context,
      'Remove ${m.name}?',
      '${m.isProfile ? '' : 'The sheets are no longer shared with them. '}Their past entries stay in the totals.',
      'Remove',
    );
    if (yes && context.mounted) {
      await withGoogle(context, 'Removing ${m.name}', () => s.removeMember(m));
    }
  }
}

class InvitePage extends StatefulWidget {
  const InvitePage({super.key});
  @override
  State<InvitePage> createState() => _InvitePageState();
}

class _InvitePageState extends State<InvitePage> {
  final name = TextEditingController(), mail = TextEditingController();
  String role = 'Adult';
  String? wrong;

  @override
  void dispose() {
    name.dispose();
    mail.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final f = context.family, s = context.sync, who = name.text.trim();
    final address = mail.text.trim().toLowerCase();
    if (who.isEmpty) return setState(() => wrong = 'Type their name first.');
    if (role == 'Profile') {
      final nav = Navigator.of(context);
      await f.addMember(who, role);
      return nav.pop();
    }
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(address)) {
      return setState(() => wrong = 'Type their Google address, such as name@gmail.com.');
    }
    if (f.members.any((m) => m.email == address)) {
      return setState(() => wrong = 'This address is already in the family.');
    }
    final ok = await withGoogle(
      context,
      'Sharing the family sheets',
      () => s.invite(who, role, address),
    );
    if (!ok || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: C.page,
        title: const Text('Shared', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
        content: Text(
          'Ask $who to install the app, log in as $address and tap "Join my family".',
          style: const TextStyle(fontSize: 17),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final online = context.family.connected, needs = role != 'Profile';
    return Scaffold(
      appBar: AppBar(title: const Text('Add someone')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextField(
              controller: name,
              textCapitalization: TextCapitalization.words,
              style: const TextStyle(fontSize: 18),
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: 14),
            RadioGroup<String>(
              groupValue: role,
              onChanged: (r) => setState(() => role = r!),
              child: Column(
                children: [
                  for (final (r, about) in const [
                    ('Adult', 'Adds entries, sets the budget and accounts'),
                    ('Child', 'Adds their own entries. Sees everything'),
                    ('Profile', 'No phone. Adults add entries for them'),
                  ])
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      activeColor: C.maroon,
                      value: r,
                      title: Text(r == 'Profile' ? 'Without a phone' : r, style: mid),
                      subtitle: Text(about, style: small),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (needs && online) ...[
              TextField(
                controller: mail,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                style: const TextStyle(fontSize: 18),
                decoration: const InputDecoration(labelText: 'Their Google address'),
              ),
              const SizedBox(height: 8),
              const Text('Google sends them an email with the two sheets.', style: small),
              const SizedBox(height: 14),
            ],
            if (needs && !online)
              const Note(
                'Connect Google first, on the Family page. Then you can invite people with their own login.',
                icon: Icons.phone_android,
              )
            else ...[
              if (wrong != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(wrong!, style: const TextStyle(fontSize: 16, color: C.red)),
                ),
              FilledButton(
                onPressed: _go,
                child: Text(needs ? 'Share the family sheets' : 'Add to the family'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
