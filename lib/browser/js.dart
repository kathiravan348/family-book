/// Everything that talks to the browser itself and to Google's own scripts.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../google.dart';
import 'access.dart';
import 'store.dart';

/// The browser's own small database, with one text in it.
class BrowserShelf implements Shelf {
  static const _name = 'family_book', _table = 'book', _row = 'book';
  web.IDBDatabase? _db;

  Future<T> _done<T extends JSAny?>(web.IDBRequest r) {
    final c = Completer<T>();
    r.onsuccess = ((web.Event _) => c.complete(r.result as T)).toJS;
    r.onerror = ((web.Event _) => c.completeError(StateError('${r.error?.name}'))).toJS;
    return c.future;
  }

  Future<web.IDBDatabase> _open() async {
    if (_db case final db?) return db;
    final r = web.window.indexedDB.open(_name, 1);
    r.onupgradeneeded = ((web.Event _) {
      (r.result as web.IDBDatabase).createObjectStore(_table);
    }).toJS;
    return _db = await _done<web.IDBDatabase>(r);
  }

  /// Done only when the browser says that it is really written.
  Future<void> _change(void Function(web.IDBObjectStore) what) async {
    final t = (await _open()).transaction(_table.toJS, 'readwrite'), c = Completer<void>();
    void fail(web.Event _) {
      if (!c.isCompleted) c.completeError(StateError('${t.error?.name}'));
    }

    t.oncomplete = ((web.Event _) => c.complete()).toJS;
    t.onerror = fail.toJS;
    t.onabort = fail.toJS;
    what(t.objectStore(_table));
    return c.future;
  }

  @override
  Future<String?> read() async {
    try {
      final t = (await _open()).transaction(_table.toJS, 'readonly');
      return (await _done<JSString?>(t.objectStore(_table).get(_row.toJS)))?.toDart;
    } catch (_) {
      return null; // such as a private window that keeps nothing
    }
  }

  @override
  Future<void> write(String text) => _change((s) => s.put(text.toJS, _row.toJS));
  @override
  Future<void> remove() async {
    try {
      await _change((s) => s.delete(_row.toJS));
    } catch (_) {
      // A browser that could not keep anything has nothing to remove.
      if (await read() != null) rethrow;
    }
  }
}

/// AES-GCM with a key made from the PIN by PBKDF2, both the browser's own. The
/// many rounds make trying out PINs slow.
class BrowserSealer implements Sealer {
  static const _rounds = 600000, _ivLength = 12;
  web.SubtleCrypto get _subtle => web.window.crypto.subtle;

  @override
  Future<Object> key(String pin, Uint8List salt) async {
    final raw = await _subtle
        .importKey('raw', utf8.encode(pin).toJS, 'PBKDF2'.toJS, false, ['deriveKey'.toJS].toJS)
        .toDart;
    final how = {'name': 'PBKDF2', 'hash': 'SHA-256', 'salt': salt, 'iterations': _rounds};
    final key = await _subtle
        .deriveKey(
          how.jsify()!,
          raw,
          {'name': 'AES-GCM', 'length': 256}.jsify()!,
          false,
          ['encrypt'.toJS, 'decrypt'.toJS].toJS,
        )
        .toDart;
    return key!;
  }

  JSAny _how(Uint8List iv) => {'name': 'AES-GCM', 'iv': iv}.jsify()!;

  @override
  Future<Uint8List> seal(Object key, Uint8List plain) async {
    final iv = Uint8List(_ivLength);
    web.window.crypto.getRandomValues(iv.toJS);
    final got = await _subtle.encrypt(_how(iv), key as web.CryptoKey, plain.toJS).toDart;
    return Uint8List.fromList([...iv, ...(got as JSArrayBuffer).toDart.asUint8List()]);
  }

  @override
  Future<Uint8List?> unseal(Object key, Uint8List sealed) async {
    if (sealed.length < _ivLength) return null;
    final iv = Uint8List.fromList(sealed.sublist(0, _ivLength));
    final rest = Uint8List.fromList(sealed.sublist(_ivLength));
    try {
      final got = await _subtle.decrypt(_how(iv), key as web.CryptoKey, rest.toJS).toDart;
      return (got as JSArrayBuffer).toDart.asUint8List();
    } catch (_) {
      return null;
    }
  }
}

// ---- Google's login window and file picker ----

@JS('google')
external JSAny? get _google;
@JS('google.accounts.oauth2.initTokenClient')
external _TokenClient _tokenClient(_TokenHow how);
@JS('gapi.load')
external void _gapiLoad(String what, JSFunction done);

extension type _TokenHow._(JSObject _) implements JSObject {
  // ignore_for_file: non_constant_identifier_names
  external factory _TokenHow({
    String client_id,
    String scope,
    String prompt,
    String login_hint,
    bool include_granted_scopes,
    JSFunction callback,
    JSFunction error_callback,
  });
}

extension type _TokenClient._(JSObject _) implements JSObject {
  external void requestAccessToken();
}

extension type _TokenAnswer._(JSObject _) implements JSObject {
  external String? get access_token;
  external JSAny? get expires_in;
  external String? get scope;
  external String? get error;
}

extension type _WindowError._(JSObject _) implements JSObject {
  external String? get type;
}

@JS('google.picker.DocsView')
extension type _DocsView._(JSObject _) implements JSObject {
  external _DocsView(String view);
}

@JS('google.picker.PickerBuilder')
extension type _PickerBuilder._(JSObject _) implements JSObject {
  external _PickerBuilder();
  external void addView(_DocsView view);
  external void enableFeature(String feature);
  external void setOAuthToken(String token);
  external void setDeveloperKey(String key);
  external void setAppId(String id);
  external void setTitle(String title);
  external void setCallback(JSFunction f);
  external _Picker build();
}

extension type _Picker._(JSObject _) implements JSObject {
  external void setVisible(bool on);
  external void dispose();
}

extension type _Picked._(JSObject _) implements JSObject {
  external String? get action;
  external JSArray<_Doc>? get docs;
}

extension type _Doc._(JSObject _) implements JSObject {
  external String get id;
}

class BrowserGoogle implements GoogleWindows {
  BrowserGoogle({required this.clientId, required this.pickerKey});

  /// Both come from the admin's own Google project. Neither is a secret:
  /// Google accepts them only from the address the admin typed there.
  final String clientId, pickerKey;

  static final _scripts = <String, Future<void>>{};
  static Future<void> _script(String url) {
    final c = Completer<void>();
    return _scripts[url] ??= () {
      final s = web.HTMLScriptElement()
        ..src = url
        ..async = true;
      s.onload = ((web.Event _) => c.complete()).toJS;
      s.onerror = ((web.Event _) {
        _scripts.remove(url); // so that the next tap tries again
        s.remove();
        c.completeError(const GoogleTrouble(Trouble.offline));
      }).toJS;
      web.document.head!.append(s);
      return c.future;
    }();
  }

  /// Brings Google's login script early. A browser opens a window only right
  /// after a tap, so there is no time to fetch it then.
  Future<void> prepare() async {
    if (clientId.isEmpty) return;
    try {
      await _script('https://accounts.google.com/gsi/client');
    } on GoogleTrouble {
      // No internet just now. Logging in tries again.
    }
  }

  @override
  Future<Answer> ask(Set<String> scopes, {String? email}) async {
    if (clientId.isEmpty) throw const GoogleTrouble(Trouble.setup);
    if (_google == null) await _script('https://accounts.google.com/gsi/client');
    final c = Completer<Answer>();
    void fail(Trouble kind, [String detail = '']) {
      if (!c.isCompleted) c.completeError(GoogleTrouble(kind, detail));
    }

    _tokenClient(
      _TokenHow(
        client_id: clientId,
        scope: scopes.join(' '),
        prompt: email == null ? 'select_account' : '',
        login_hint: email ?? '',
        include_granted_scopes: false,
        callback: ((_TokenAnswer a) {
          final token = a.access_token;
          if (a.error == 'access_denied') return fail(Trouble.cancelled);
          if (token == null || token.isEmpty) return fail(Trouble.other, a.error ?? 'no token');
          if (c.isCompleted) return;
          c.complete((
            token: token,
            scopes: {...(a.scope ?? '').split(' ')},
            lasts: Duration(
              seconds: int.tryParse('${a.expires_in?.dartify()}'.split('.').first) ?? 0,
            ),
          ));
        }).toJS,
        error_callback: ((_WindowError e) => switch (e.type) {
          'popup_failed_to_open' => fail(Trouble.popup),
          'popup_closed' => fail(Trouble.cancelled),
          _ => fail(Trouble.other, e.type ?? ''),
        }).toJS,
      ),
    ).requestAccessToken();
    return c.future;
  }

  @override
  Future<List<String>> pick(String token) async {
    await _script('https://apis.google.com/js/api.js');
    final loaded = Completer<void>();
    _gapiLoad('picker', (() => loaded.complete()).toJS);
    await loaded.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () => throw const GoogleTrouble(Trouble.offline),
    );
    final c = Completer<List<String>>();
    final b = _PickerBuilder()
      ..addView(_DocsView('spreadsheets'))
      ..enableFeature('multiselectEnabled')
      ..setOAuthToken(token)
      // The number of the Google project, which every client id begins with.
      ..setAppId(clientId.split('-').first)
      ..setTitle('Choose "Family budget" and "Kept aside"')
      ..setCallback(
        ((_Picked p) {
          if (c.isCompleted) return;
          if (p.action == 'picked') {
            c.complete([for (final d in p.docs?.toDart ?? const <_Doc>[]) d.id]);
          } else if (p.action == 'cancel') {
            c.complete(const []);
          } else if (p.action == 'error') {
            c.completeError(const GoogleTrouble(Trouble.other, 'picker'));
          }
        }).toJS,
      );
    if (pickerKey.isNotEmpty) b.setDeveloperKey(pickerKey);
    final picker = b.build()..setVisible(true);
    try {
      return await c.future;
    } finally {
      picker.dispose();
    }
  }

  @override
  void openSheet(String id) => web.window.open(
    'https://docs.google.com/spreadsheets/d/$id/edit',
    '_blank',
    'noopener,noreferrer',
  );
}

// ---- the page itself ----

/// True if this is the only tab with the family book. Two tabs would write
/// over each other's copy.
Future<bool> onlyTab() async {
  for (var again = false; ; again = true) {
    final got = Completer<bool>();
    web.window.navigator.locks.request(
      'family_book',
      web.LockOptions(ifAvailable: true),
      ((web.Lock? lock) {
        got.complete(lock != null);
        // Held until the tab is closed.
        return lock == null ? Future<JSAny?>.value().toJS : Completer<JSAny?>().future.toJS;
      }).toJS,
    );
    if (await got.future) return true;
    if (again) return false;
    // A page that is just being loaded again may not have let go yet.
    await Future<void>.delayed(const Duration(seconds: 1));
  }
}

/// Asks the browser not to clear the copy by itself when space is short.
Future<void> keepForLong() async {
  try {
    await web.window.navigator.storage.persist().toDart;
  } catch (_) {
    // Only a wish. Not every browser knows it.
  }
}

/// The browser asks "Leave this page?" while [wouldLose] says so.
void warnBeforeLeaving(bool Function() wouldLose) {
  web.window.addEventListener(
    'beforeunload',
    ((web.Event e) {
      if (wouldLose()) e.preventDefault();
    }).toJS,
  );
}

void loadAgain() => web.window.location.reload();
