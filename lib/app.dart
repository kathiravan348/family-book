library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'family.dart';
import 'lock.dart';
import 'place.dart';
import 'sync.dart';
import 'ui/add_entry.dart';
import 'ui/budget.dart';
import 'ui/entries.dart';
import 'ui/family_page.dart';
import 'ui/home.dart';
import 'ui/look.dart';
import 'ui/pin.dart';
import 'ui/scope.dart';
import 'ui/start.dart';

class FamilyBook extends StatefulWidget {
  const FamilyBook({super.key, required this.family, required this.sync, required this.lock});
  final Family family;
  final Syncer sync;
  final Lock lock;
  @override
  State<FamilyBook> createState() => _FamilyBookState();
}

class _FamilyBookState extends State<FamilyBook> with WidgetsBindingObserver {
  Timer? _soon, _often;
  int _ticks = 0;
  late int _session = widget.lock.session;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.lock
      ..start()
      ..addListener(_locked);
    // Wait a moment after typing, so that a few quick entries go together.
    widget.family.onTyped = () {
      _soon?.cancel();
      _soon = Timer(const Duration(seconds: 2), widget.sync.run);
    };
    _start();
  }

  void _locked() {
    if (widget.lock.session != _session) setState(() => _session = widget.lock.session);
  }

  /// While the app is open: every minute it tries again if something is
  /// waiting, and every third minute it looks for the others' entries.
  void _start() {
    widget.sync.run();
    _often?.cancel();
    _often = Timer.periodic(const Duration(minutes: 1), (_) {
      _ticks++;
      if (widget.family.unsent > 0 || widget.sync.trouble != null || _ticks % 3 == 0) {
        widget.sync.run();
      }
    });
  }

  @override
  void dispose() {
    _soon?.cancel();
    _often?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.lock
      ..stop()
      ..removeListener(_locked);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _start();
    if (state == AppLifecycleState.paused) _often?.cancel();
  }

  @override
  Widget build(BuildContext context) => Scope(
    family: widget.family,
    sync: widget.sync,
    lock: widget.lock,
    child: MaterialApp(
      key: ValueKey(_session),
      title: 'Family book',
      debugShowCheckedModeBanner: false,
      theme: look(),
      // The lock sits above every page, so it also covers open sheets.
      // Every page has a dark top, so the phone's clock and signs are white.
      builder: (context, page) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: _Narrow(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ExcludeFocus(
                excluding: context.lock.locked,
                child: Offstage(offstage: context.lock.locked, child: page),
              ),
              if (context.lock.locked)
                Positioned.fill(child: inBrowser ? const PinGate() : const _Locked())
              else if (context.lock.covered)
                const Positioned.fill(child: ColoredBox(color: C.maroon)),
            ],
          ),
        ),
      ),
      home: const _Gate(),
    ),
  );
}

class _Gate extends StatelessWidget {
  const _Gate();
  @override
  Widget build(BuildContext context) => !context.family.started
      ? const WelcomePage()
      : context.lock.mustChoose
      ? const ChoosePinPage()
      : const Shell();
}

/// The pages are made for a phone. On a wide computer screen they stay in the
/// middle and do not stretch.
class _Narrow extends StatelessWidget {
  const _Narrow({required this.child});
  final Widget child;
  static const _most = 560.0;
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (!inBrowser || size.width <= _most) return child;
    return ColoredBox(
      color: C.line,
      child: Center(
        child: SizedBox(
          width: _most,
          child: ClipRect(
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(size: Size(_most, size.height)),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _Locked extends StatefulWidget {
  const _Locked();
  @override
  State<_Locked> createState() => _LockedState();
}

class _LockedState extends State<_Locked> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.lock.unlock();
    });
  }

  @override
  Widget build(BuildContext context) => Material(
    color: C.maroon,
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock_outline, size: 48, color: C.gold),
            const SizedBox(height: 16),
            const Text(
              'Family book is locked',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: C.white),
            ),
            const SizedBox(height: 28),
            FilledButton(onPressed: context.lock.unlock, child: const Text('Open')),
          ],
        ),
      ),
    ),
  );
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int at = 0;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: at == 0,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) setState(() => at = 0);
    },
    child: Scaffold(
      body: switch (at) {
        0 => HomePage(
          onSeeAll: () => setState(() => at = 1),
          onFamily: () => setState(() => at = 3),
        ),
        1 => const EntriesPage(),
        2 => const BudgetPage(),
        _ => const FamilyPage(),
      },
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: C.white,
          border: Border(top: BorderSide(color: C.line)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              children: [
                _tab(0, Icons.home_outlined, 'Home'),
                _tab(1, Icons.list, 'Entries'),
                Expanded(
                  child: Center(
                    heightFactor: 1,
                    child: Semantics(
                      button: true,
                      label: 'Add an entry',
                      child: Material(
                        color: C.gold,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const AddEntryPage()),
                          ),
                          child: const SizedBox(
                            width: 60,
                            height: 60,
                            child: Icon(Icons.add, size: 32, color: C.ink),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _tab(2, Icons.pie_chart_outline, 'Budget'),
                _tab(3, Icons.people_outline, 'Family'),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _tab(int i, IconData icon, String label) {
    final on = i == at, color = on ? C.maroon : C.sub;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => at = i),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 25, color: color),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 14,
                    color: color,
                    fontWeight: on ? FontWeight.w600 : FontWeight.w400,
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
