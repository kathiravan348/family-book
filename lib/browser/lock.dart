/// The lock of the web version: the person's own PIN for this browser.
library;

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../family.dart';
import '../lock.dart';
import '../sync.dart';
import 'store.dart';

/// A browser has no fingerprint or phone PIN to ask for.
class _Nobody implements Owner {
  const _Nobody();
  @override
  Future<bool> canAsk() async => false;
  @override
  Future<bool> ask(String why) async => false;
}

class BrowserLock extends Lock {
  BrowserLock(Family family, this.store, this.sync, {this.onPin, super.now})
    : super(family, const _Nobody());
  final BrowserStore store;
  final Syncer sync;

  /// Called when a copy begins to be kept in this browser.
  final void Function()? onPin;

  /// Nobody touched the page for this long: it locks.
  static const idle = Duration(minutes: 5);

  /// A short PIN is tried out quickly by someone who copies the browser's files.
  static const shortest = 6;

  @override
  bool get on => store.hasPin;
  @override
  bool get mustChoose => family.started && !store.hasPin && !store.shared;

  /// A new number closes every page that was open.
  @override
  int get session => _session;
  int _session = 0;

  // ---- choosing ----

  Future<void> usePin(String pin) async {
    await store.setPin(pin);
    onPin?.call();
    notifyListeners();
  }

  void useShared() {
    store.shared = true;
    notifyListeners();
  }

  /// False if [old] is not the PIN.
  Future<bool> changePin(String old, String pin) async {
    if (!await store.isPin(old)) return false;
    await store.setPin(pin);
    return true;
  }

  // ---- opening ----

  /// False if [pin] is not the PIN, or if it is too early to try again.
  Future<bool> open(String pin) async {
    await _locking;
    if (!await store.unlock(pin)) return false;
    await family.load();
    _unlocked();
    return true;
  }

  /// For a shared computer that locked while entries could not be sent: only
  /// the same Google account opens it again.
  Future<void> openWithGoogle() async {
    await sync.sheets.access.token(email: family.setting('email'), mayAsk: true);
    _unlocked();
  }

  void _unlocked() {
    locked = false;
    _touched = now();
    notifyListeners();
    unawaited(sync.run());
  }

  // ---- locking ----

  Future<void>? _locking;

  Future<void> lockNow() => _locking ??= _lock().whenComplete(() => _locking = null);

  Future<void> _lock() async {
    if (locked) return;
    if (!family.started && store.permit == null) return; // only the first page
    locked = true; // covers everything at once
    notifyListeners();
    if (store.hasPin) {
      await _rest();
      await store.lock();
      return _emptied();
    }
    if (family.unsent > 0) await sync.run().timeout(_patience, onTimeout: () {});
    await _rest();
    // Without a PIN nothing is kept. What is not sent yet must not be lost.
    if (family.unsent == 0) return leave();
    await store.keepPermit(null);
  }

  static const _patience = Duration(seconds: 35);
  Future<void> _rest() => sync.rest().timeout(_patience, onTimeout: () {});

  /// Takes everything out of this browser, after logging out or when the PIN
  /// is forgotten.
  @override
  Future<void> leave() async {
    await store.wipe();
    locked = false;
    await _emptied();
  }

  Future<void> _emptied() async {
    _session++;
    sync.forget();
    await family.load();
    notifyListeners();
  }

  // ---- noticing that nobody is there ----

  late DateTime _touched = now();
  Timer? _look;

  @override
  void start() {
    super.start();
    _touched = now();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointer);
    HardwareKeyboard.instance.addHandler(_keys);
    _look = Timer.periodic(const Duration(seconds: 15), (_) => _gone());
  }

  @override
  void stop() {
    _look?.cancel();
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointer);
    HardwareKeyboard.instance.removeHandler(_keys);
    super.stop();
  }

  /// Also looks at the clock itself: a computer that slept has run no timers.
  bool _gone() {
    if (now().difference(_touched) < idle) return false;
    unawaited(lockNow());
    return true;
  }

  void _pointer(PointerEvent _) => _someone();
  bool _keys(KeyEvent _) {
    _someone();
    return false;
  }

  void _someone() {
    if (locked || !_gone()) _touched = now();
  }

  /// A browser window often loses its place in front, also to Google's own
  /// login window. That alone does not cover the page.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _gone();
  }
}
