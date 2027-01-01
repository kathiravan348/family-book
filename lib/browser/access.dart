/// Google's permission in a browser. Google gives it for about an hour, and
/// only a tap by the person can bring a new one.
library;

import '../google.dart';
import 'store.dart';

const sheetsScope = 'https://www.googleapis.com/auth/drive.file';
const tasksScope = 'https://www.googleapis.com/auth/tasks.readonly';

typedef Answer = ({String token, Set<String> scopes, Duration lasts});

/// Google's own windows, which open on top of the page.
abstract interface class GoogleWindows {
  /// Without an [email] the person chooses the account.
  Future<Answer> ask(Set<String> scopes, {String? email});

  /// Empty if the person closes it.
  Future<List<String>> pick(String token);
  void openSheet(String id);
}

class BrowserAccess implements Access {
  BrowserAccess(
    this.store,
    this.windows, {
    required this.whose,
    required this.usesTasks,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;
  final BrowserStore store;
  final GoogleWindows windows;
  final Future<String> Function(String token) whose;

  /// Someone who uses the entries from Gemini is asked for both permissions at
  /// once: a browser lets one tap open only one window.
  final bool Function() usesTasks;
  final DateTime Function() now;

  @override
  Future<String> token({String? email, bool mayAsk = false, bool tasks = false}) async {
    final need = tasks ? tasksScope : sheetsScope, has = store.permit;
    if (has != null &&
        email != null &&
        has['email'] == email &&
        (has['scopes'] as List).contains(need) &&
        now().millisecondsSinceEpoch < (has['until'] as int)) {
      return has['token'] as String;
    }
    if (!mayAsk) throw const GoogleTrouble(Trouble.needsPerson);
    final got = await windows.ask({
      sheetsScope,
      if (tasks || email != null && usesTasks()) tasksScope,
    }, email: email);
    // Google lets people untick a permission, and choose another account.
    if (!got.scopes.contains(need)) throw const GoogleTrouble(Trouble.cancelled, 'not allowed');
    final who = await whose(got.token);
    if (email != null && who != email) throw GoogleTrouble(Trouble.otherAccount, email);
    await store.keepPermit({
      'token': got.token,
      'scopes': [...got.scopes],
      'email': who,
      // A little early, so that it does not end in the middle of something.
      'until': now().add(got.lasts - const Duration(minutes: 1)).millisecondsSinceEpoch,
    });
    return got.token;
  }

  @override
  Future<void> forget(String token) async {
    if (store.permit?['token'] == token) await store.keepPermit(null);
  }

  @override
  Future<List<String>> pickSheets(String email) async {
    final picked = await windows.pick(await token(email: email, mayAsk: true));
    if (picked.isEmpty) throw const GoogleTrouble(Trouble.cancelled);
    return picked;
  }

  @override
  Future<void> openSheet(String id) async {
    if (RegExp(r'^[A-Za-z0-9_-]{10,}$').hasMatch(id)) windows.openSheet(id);
  }
}
