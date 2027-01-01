/// The web version's pages for its PIN.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../browser/lock.dart';
import '../google.dart';
import 'look.dart';
import 'scope.dart';

BrowserLock _lockOf(BuildContext context) => context.lock as BrowserLock;

const _withGoogle =
    'If Google stays logged in in this browser, someone here can still open your sheets there. So lock the computer itself too when you leave it.';

/// What is wrong with a new PIN, or null.
String? _check(String pin, String again) => pin.length < BrowserLock.shortest
    ? 'Use at least ${BrowserLock.shortest} numbers or letters.'
    : pin.split('').toSet().length < 3
    ? 'That is too easy to guess. Use at least 3 different ones.'
    : pin != again
    ? 'The two are not the same. Type them again.'
    : null;

class PinField extends StatelessWidget {
  const PinField(
    this.box,
    this.label, {
    super.key,
    this.onDone,
    this.autofocus = false,
    this.focus,
  });
  final TextEditingController box;
  final String label;
  final VoidCallback? onDone;
  final bool autofocus;
  final FocusNode? focus;
  @override
  Widget build(BuildContext context) => TextField(
    controller: box,
    focusNode: focus,
    autofocus: autofocus,
    obscureText: true,
    autocorrect: false,
    enableSuggestions: false,
    textInputAction: onDone == null ? TextInputAction.next : TextInputAction.done,
    onSubmitted: onDone == null ? null : (_) => onDone!(),
    style: const TextStyle(fontSize: 18),
    decoration: InputDecoration(labelText: label),
  );
}

class _Wrong extends StatelessWidget {
  const _Wrong(this.text);
  final String? text;
  @override
  Widget build(BuildContext context) => text == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(text!, style: const TextStyle(fontSize: 16, color: C.red)),
        );
}

/// Once after the login, before the book shows.
class ChoosePinPage extends StatefulWidget {
  const ChoosePinPage({super.key});
  @override
  State<ChoosePinPage> createState() => _ChoosePinPageState();
}

class _ChoosePinPageState extends State<ChoosePinPage> {
  final pin = TextEditingController(), again = TextEditingController();
  String? wrong;
  bool busy = false;

  @override
  void dispose() {
    pin.dispose();
    again.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final no = _check(pin.text, again.text);
    setState(() => wrong = no);
    if (no != null || busy) return;
    setState(() => busy = true);
    try {
      await _lockOf(context).usePin(pin.text);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        busy = false;
        wrong = 'This browser can\'t keep the book. Use "This is a shared computer" instead.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Protect this browser')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Your own computer or phone', style: head),
        const SizedBox(height: 4),
        Text(
          'Choose a PIN or password only for this browser. The book is kept here scrambled, and opens only with it. It locks after ${BrowserLock.idle.inMinutes} minutes without a touch.',
          style: const TextStyle(fontSize: 17),
        ),
        const SizedBox(height: 16),
        PinField(pin, 'New PIN or password'),
        const SizedBox(height: 12),
        PinField(again, 'The same again', onDone: _go),
        _Wrong(wrong),
        const SizedBox(height: 14),
        FilledButton(onPressed: busy ? null : _go, child: const Text('Use this PIN')),
        const SizedBox(height: 14),
        const Note(_withGoogle, icon: Icons.info_outline),
        const SizedBox(height: 28),
        const Text('Others use this computer too', style: head),
        const SizedBox(height: 4),
        const Text(
          'Nothing is kept here. You log in with Google each time, and the book is gone when you close or reload the page.',
          style: TextStyle(fontSize: 17),
        ),
        const SizedBox(height: 14),
        OutlinedButton(
          onPressed: busy ? null : _lockOf(context).useShared,
          child: const Text('This is a shared computer'),
        ),
      ],
    ),
  );
}

/// Covers the book while it is locked. It lies above all pages, so it brings
/// its own place for questions and for typing.
class PinGate extends StatelessWidget {
  const PinGate({super.key});
  @override
  Widget build(BuildContext context) => HeroControllerScope.none(
    child: Navigator(
      onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => const _LockedPage()),
    ),
  );
}

class _LockedPage extends StatefulWidget {
  const _LockedPage();
  @override
  State<_LockedPage> createState() => _LockedPageState();
}

class _LockedPageState extends State<_LockedPage> {
  final pin = TextEditingController(), typing = FocusNode();
  String? wrong;
  bool busy = false;
  Timer? _again;

  @override
  void dispose() {
    _again?.cancel();
    pin.dispose();
    typing.dispose();
    super.dispose();
  }

  Future<void> _try(Future<String?> Function(BrowserLock lock) open) async {
    if (busy) return;
    setState(() {
      busy = true;
      wrong = null;
    });
    final no = await open(_lockOf(context));
    if (!mounted) return;
    setState(() {
      busy = false;
      wrong = no;
    });
  }

  Future<void> _open() => _try((lock) async {
    final ok = await lock.open(pin.text);
    pin.clear();
    if (ok || !mounted) return null;
    typing.requestFocus();
    _countDown();
    return 'That is not the PIN.';
  });

  /// Shows the seconds until the next try.
  void _countDown() {
    _again?.cancel();
    if (_lockOf(context).store.wait == Duration.zero) return;
    _again = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      if (_lockOf(context).store.wait == Duration.zero) t.cancel();
      setState(() {});
    });
  }

  Future<void> _google() => _try((lock) async {
    try {
      await lock.openWithGoogle();
      return null;
    } on GoogleTrouble catch (e) {
      return e.say;
    }
  });

  Future<void> _leave(String title, String body, String yes) async {
    final lock = _lockOf(context);
    if (await sure(context, title, body, yes)) await lock.leave();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The page may have been loaded again in the middle of a wait.
    if (_again == null) _countDown();
  }

  @override
  Widget build(BuildContext context) {
    final store = _lockOf(context).store, wait = store.wait.inMilliseconds / 1000;
    final unsent = context.family.unsent;
    return Scaffold(
      backgroundColor: C.maroon,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.lock_outline, size: 48, color: C.gold),
                const SizedBox(height: 16),
                const Text(
                  'Family book is locked',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: C.white),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(color: C.page, borderRadius: BorderRadius.circular(18)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: store.hasPin
                        ? [
                            PinField(
                              pin,
                              'PIN or password',
                              onDone: _open,
                              autofocus: true,
                              focus: typing,
                            ),
                            _Wrong(
                              wait > 0
                                  ? 'Too many wrong tries. Wait ${wait.ceil()} seconds.'
                                  : wrong,
                            ),
                            const SizedBox(height: 14),
                            FilledButton(
                              onPressed: busy || wait > 0 ? null : _open,
                              child: const Text('Open'),
                            ),
                            const SizedBox(height: 4),
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => _leave(
                                      'Forgot the PIN?',
                                      'The copy in this browser is taken away, and you log in with Google again. Entries that were not sent yet are lost. The family sheets keep everything else.',
                                      'Take it away',
                                    ),
                              child: const Text('I forgot the PIN'),
                            ),
                          ]
                        : unsent == 0
                        ? const [Text('One moment', textAlign: TextAlign.center, style: mid)]
                        : [
                            Text(
                              '$unsent ${unsent == 1 ? 'entry is' : 'entries are'} not sent to the family yet. Log in with Google again to go on.',
                              style: mid,
                            ),
                            _Wrong(wrong),
                            const SizedBox(height: 14),
                            FilledButton(
                              onPressed: busy ? null : _google,
                              child: const Text('Continue with Google'),
                            ),
                            const SizedBox(height: 4),
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => _leave(
                                      'Log out?',
                                      'What is not sent yet is lost.',
                                      'Log out and lose it',
                                    ),
                              child: const Text('Log out'),
                            ),
                          ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ChangePinPage extends StatefulWidget {
  const ChangePinPage({super.key});
  @override
  State<ChangePinPage> createState() => _ChangePinPageState();
}

class _ChangePinPageState extends State<ChangePinPage> {
  final old = TextEditingController();
  final pin = TextEditingController(), again = TextEditingController();
  String? wrong;
  bool busy = false;

  @override
  void dispose() {
    for (final c in [old, pin, again]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _go() async {
    final no = _check(pin.text, again.text);
    setState(() => wrong = no);
    if (no != null || busy) return;
    final lock = _lockOf(context), nav = Navigator.of(context);
    setState(() => busy = true);
    final ok = await lock.changePin(old.text, pin.text);
    if (!mounted) return;
    if (ok) return nav.pop();
    final wait = lock.store.wait;
    setState(() {
      busy = false;
      wrong = wait > Duration.zero
          ? 'Too many wrong tries. Wait ${(wait.inMilliseconds / 1000).ceil()} seconds.'
          : 'The PIN you have now is another one.';
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Change the PIN')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        PinField(old, 'The PIN you have now', autofocus: true),
        const SizedBox(height: 12),
        PinField(pin, 'New PIN or password'),
        const SizedBox(height: 12),
        PinField(again, 'The same again', onDone: _go),
        _Wrong(wrong),
        const SizedBox(height: 14),
        FilledButton(onPressed: busy ? null : _go, child: const Text('Change it')),
      ],
    ),
  );
}

/// On the Family page, in place of the phone's app lock.
class BrowserLockLines extends StatelessWidget {
  const BrowserLockLines({super.key});
  @override
  Widget build(BuildContext context) {
    final lock = _lockOf(context);
    return Column(
      children: [
        if (lock.store.hasPin) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Lock now', style: mid),
            subtitle: Text(
              'It also locks after ${BrowserLock.idle.inMinutes} minutes without a touch',
              style: small,
            ),
            trailing: const Icon(Icons.lock_outline, color: C.sub, size: 20),
            onTap: lock.lockNow,
          ),
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Change the PIN', style: mid),
            subtitle: const Text('Only for this browser', style: small),
            trailing: const Icon(Icons.chevron_right, color: C.sub),
            onTap: () =>
                Navigator.push(context, MaterialPageRoute(builder: (_) => const ChangePinPage())),
          ),
        ] else
          const ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Shared computer', style: mid),
            subtitle: Text('Nothing is kept here. Log out when you are done', style: small),
          ),
      ],
    );
  }
}
