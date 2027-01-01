/// The app lock: this phone's own fingerprint, face or PIN.
library;

import 'package:flutter/widgets.dart';
import 'package:local_auth/local_auth.dart';

import 'family.dart';

abstract class Owner {
  /// False when the phone has no fingerprint and no PIN set up.
  Future<bool> canAsk();
  Future<bool> ask(String why);
}

class PhoneOwner implements Owner {
  final _auth = LocalAuthentication();
  @override
  Future<bool> canAsk() => _auth.isDeviceSupported();
  @override
  Future<bool> ask(String why) async {
    try {
      return await _auth.authenticate(localizedReason: why, persistAcrossBackgrounding: true);
    } on LocalAuthException {
      return false;
    }
  }
}

class Lock extends ChangeNotifier with WidgetsBindingObserver {
  Lock(this.family, this.owner, {DateTime Function()? now}) : now = now ?? DateTime.now {
    locked = on;
  }
  final Family family;
  final Owner owner;
  final DateTime Function() now;

  /// Going to another app for a moment, to read an amount, does not lock.
  static const grace = Duration(seconds: 30);

  bool locked = false;

  /// Covers the screen while the app is in the background, so that the list
  /// of recent apps never shows the family's money.
  bool covered = false;
  bool _asking = false;
  DateTime? _left;

  bool get on => family.setting('lock') == 'on';

  /// The web version asks for a PIN before it shows the book the first time.
  bool get mustChoose => false;

  /// A new number closes every page that was open.
  int get session => 0;

  void start() => WidgetsBinding.instance.addObserver(this);
  void stop() => WidgetsBinding.instance.removeObserver(this);

  /// After logging out.
  Future<void> leave() async {}

  Future<void> unlock() async {
    if (_asking) return;
    _asking = true;
    // Removing the phone's PIN needs that PIN, so a phone without one was
    // opened up by its owner. Asking for it would only shut them out.
    final ok = !await owner.canAsk() || await owner.ask('Open the family book');
    _asking = false;
    if (ok) {
      locked = false;
      covered = false;
      _left = null;
      notifyListeners();
    }
  }

  /// Turning it on or off both need the owner. Returns what went wrong.
  Future<String?> turn(bool want) async {
    if (want && !await owner.canAsk()) {
      return 'Set a fingerprint or PIN in this phone\'s settings first.';
    }
    _asking = true;
    final ok = await owner.ask(want ? 'Turn on the app lock' : 'Turn off the app lock');
    _asking = false;
    if (!ok) return 'The app lock was not changed.';
    await family.set('lock', want ? 'on' : 'off');
    notifyListeners();
    return null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!on || _asking) return;
    if (state == AppLifecycleState.resumed) {
      if (_left != null && now().difference(_left!) >= grace) locked = true;
      _left = null;
      covered = false;
    } else {
      covered = true;
      if (state != AppLifecycleState.inactive) _left ??= now();
    }
    notifyListeners();
  }
}
