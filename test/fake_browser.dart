/// A pretend browser: its storage, its scrambling and Google's windows.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:family_book/browser/access.dart';
import 'package:family_book/browser/lock.dart';
import 'package:family_book/browser/store.dart';
import 'package:family_book/family.dart';
import 'package:family_book/google.dart';
import 'package:family_book/records.dart';
import 'package:family_book/sync.dart';

import 'fake_google.dart';

class FakeShelf implements Shelf {
  String? text;
  bool full = false;
  int writes = 0;

  @override
  Future<String?> read() async => text;
  @override
  Future<void> write(String t) async {
    if (full) throw StateError('QuotaExceededError');
    writes++;
    text = t;
  }

  @override
  Future<void> remove() async => text = null;
}

/// Not safe at all, but like the real one it opens only with the same key.
class FakeSealer implements Sealer {
  @override
  Future<Object> key(String pin, Uint8List salt) async => '$pin/$salt';

  /// Done twice, it gives back what it began with.
  Uint8List _turn(List<int> text) =>
      Uint8List.fromList([for (final (i, b) in text.indexed) b ^ ((i * 7 + 129) & 255)]);

  @override
  Future<Uint8List> seal(Object key, Uint8List plain) async =>
      _turn(utf8.encode(jsonEncode([key, utf8.decode(plain)])));

  @override
  Future<Uint8List?> unseal(Object key, Uint8List sealed) async {
    final [was, plain] = jsonDecode(utf8.decode(_turn(sealed))) as List;
    return was == key ? utf8.encode(plain as String) : null;
  }
}

class FakeWindows implements GoogleWindows {
  FakeWindows(this.google, this.account);
  final FakeGoogle google;

  /// Which account the person chooses in Google's window.
  String account;
  Set<String>? allowed;
  final asked = <Set<String>>[];
  final opened = <String>[];
  List<String>? picks;

  @override
  Future<Answer> ask(Set<String> scopes, {String? email}) async {
    asked.add(scopes);
    return (token: 'token-$account', scopes: allowed ?? scopes, lasts: const Duration(hours: 1));
  }

  @override
  Future<List<String>> pick(String token) async {
    final chosen =
        picks ??
        [
          for (final e in google.sharedWith.entries)
            if (e.value.contains(account)) e.key,
        ];
    for (final id in chosen) {
      google.opened.putIfAbsent(id, () => {}).add(account);
    }
    return chosen;
  }

  @override
  void openSheet(String id) => opened.add(id);
}

/// One tab. Give the same [shelf] to another to load the page again.
class TestTab {
  TestTab._(this.google, this.shelf, this.now);
  final FakeGoogle google;
  final FakeShelf shelf;
  DateTime now;
  late final BrowserStore store;
  late final Family family;
  late final FakeWindows windows;
  late final BrowserAccess access;
  late final Syncer sync;
  late final BrowserLock lock;

  static Future<TestTab> open(
    FakeGoogle google, {
    FakeShelf? shelf,
    String account = 'ravi@example.com',
    DateTime? now,
  }) async {
    final t = TestTab._(google, shelf ?? FakeShelf(), now ?? DateTime(2026, 12, 18, 9));
    final client = google.client();
    t.store = await BrowserStore.open(t.shelf, FakeSealer(), now: () => t.now);
    t.family = Family(t.store, now: () => t.now);
    await t.family.load();
    t.windows = FakeWindows(google, account);
    t.access = BrowserAccess(
      t.store,
      t.windows,
      whose: (token) async => (await whoIs(client, token)).email,
      usesTasks: () => t.family.setting('gemini') == 'on',
      now: () => t.now,
    );
    t.sync = Syncer(t.family, Sheets(t.access, client));
    t.lock = BrowserLock(t.family, t.store, t.sync, now: () => t.now);
    return t;
  }

  /// Logs in and opens the one family book of this account.
  Future<void> login() async {
    final who = await sync.login();
    await sync.open(who.email, (await sync.find(who.email)).single);
  }

  Future<void> spend(int amount, String what) => family.addEntry(
    kind: 'Expense',
    amount: amount,
    date: now,
    what: what,
    from: family.accounts.first.id,
    person: family.me!.id,
    month: '2026-12',
    parts: [Part('groceries', amount)],
  );
}

/// A Google with Ravi's family book in it.
Future<FakeGoogle> googleWithBook({DateTime? now}) async {
  final google = FakeGoogle(), t = await TestTab.open(google, now: now), f = t.family;
  await f.start('Ravi', email: 'ravi@example.com');
  await f.addAccount('Ravi\'s bank', AccountType.bank, f.me!.id, 90000);
  await f.addAccount('Cash', AccountType.cash, everyone, 9000);
  await f.setBudget('2026-12', 62000);
  await t.sync.login();
  await t.sync.startSheets('ravi@example.com');
  await t.spend(640, 'Vegetables');
  await t.sync.run();
  return google;
}
