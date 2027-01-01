/// The family book in a browser. It stays only in the page's memory until the
/// person sets a PIN. Then a scrambled copy is kept in the browser too, and
/// nobody can read it without that PIN.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import '../records.dart';
import '../saved.dart';

/// One place in the browser that keeps one text.
abstract interface class Shelf {
  Future<String?> read();
  Future<void> write(String text);
  Future<void> remove();
}

/// Scrambles the book with a key made from the PIN.
abstract interface class Sealer {
  Future<Object> key(String pin, Uint8List salt);
  Future<Uint8List> seal(Object key, Uint8List plain);

  /// Null when it was sealed with another key, or someone changed it.
  Future<Uint8List?> unseal(Object key, Uint8List sealed);
}

/// What lies on the shelf. Anyone at this computer can look at it, so besides
/// the scrambled book it holds only what is needed to try a PIN.
class _Box {
  const _Box(this.salt, this.sealed, {this.wrong = 0, this.until = 0});
  final Uint8List salt, sealed;

  /// Wrong PINs since the last right one, and when the next may be tried.
  final int wrong, until;

  String get text => jsonEncode({
    'salt': base64Encode(salt),
    'sealed': base64Encode(sealed),
    'wrong': wrong,
    'until': until,
  });

  static _Box? read(String? text) {
    if (text == null) return null;
    try {
      final m = jsonDecode(text) as Map;
      return _Box(
        base64Decode(m['salt'] as String),
        base64Decode(m['sealed'] as String),
        wrong: m['wrong'] as int,
        until: m['until'] as int,
      );
    } catch (_) {
      return null; // damaged: the family's sheets still have everything
    }
  }
}

class BrowserStore implements Saved {
  BrowserStore._(this._shelf, this._sealer, this.now);
  final Shelf _shelf;
  final Sealer _sealer;
  final DateTime Function() now;

  static Future<BrowserStore> open(Shelf shelf, Sealer sealer, {DateTime Function()? now}) async {
    final s = BrowserStore._(shelf, sealer, now ?? DateTime.now);
    s._box = _Box.read(await shelf.read());
    return s;
  }

  _Box? _box;
  Object? _key;
  final _recs = <(Tab, String), Rec>{};
  final _settings = <String, String>{};
  Map<String, Object?>? _permit;

  /// The person said that others use this computer too: nothing is kept.
  bool shared = false;

  bool get hasPin => _box != null;
  bool get isOpen => _key != null;

  // ---- the book ----

  @override
  Future<List<Rec>> everything() async => [..._recs.values];
  @override
  Future<Map<String, String>> allSettings() async => {..._settings};

  @override
  Future<void> put(Iterable<Rec> recs) {
    _mustBeOpen();
    for (final r in recs) {
      _recs[(r.tab, r.id)] = r;
    }
    return _save();
  }

  @override
  Future<void> set(String key, String value) {
    _mustBeOpen();
    _settings[key] = value;
    return _save();
  }

  /// Empties the book, to put another in its place. The PIN and the login stay.
  @override
  Future<void> clear() {
    _mustBeOpen();
    _recs.clear();
    _settings.clear();
    return _save();
  }

  @override
  Future<void> close() => _settled();

  /// Google's permission for about an hour. It is never kept unscrambled.
  Map<String, Object?>? get permit => _permit;
  Future<void> keepPermit(Map<String, Object?>? permit) {
    _mustBeOpen();
    _permit = permit;
    return _save();
  }

  /// Something that was still running when the book was locked may not write
  /// into it any more.
  void _mustBeOpen() {
    if (hasPin && !isOpen) throw StateError('The book is locked');
  }

  // ---- the PIN ----

  static const _triesAtOnce = 5;

  /// How long to wait before the next PIN may be tried.
  Duration get wait {
    final left = (_box?.until ?? 0) - now().millisecondsSinceEpoch;
    return Duration(milliseconds: max(0, left));
  }

  Future<void> setPin(String pin) async {
    final random = Random.secure();
    final salt = Uint8List.fromList([for (var i = 0; i < 16; i++) random.nextInt(256)]);
    final key = await _sealer.key(pin, salt);
    await _settled();
    final box = _box, oldKey = _key;
    _box = _Box(salt, Uint8List(0));
    _key = key;
    try {
      await _save();
    } catch (_) {
      _box = box; // the browser refused: everything stays as it was
      _key = oldKey;
      rethrow;
    }
    shared = false;
  }

  /// Whether [pin] is the right one. A wrong one counts, also after the page
  /// is loaded again.
  Future<bool> isPin(String pin) async => await _tryPin(pin) != null;

  /// Brings the book back into memory if [pin] is right.
  Future<bool> unlock(String pin) async {
    final got = await _tryPin(pin);
    if (got == null) return false;
    final m = jsonDecode(utf8.decode(got.plain)) as Map;
    _forget();
    for (final [tab, id, v, at, by, removed, sent] in (m['recs'] as List).cast<List>()) {
      final t = Tab.values.asNameMap()[tab];
      if (t == null) continue;
      _recs[(t, id as String)] = Rec(
        t,
        id,
        (v as Map).cast<String, Object?>(),
        at: at as int,
        by: by as String,
        removed: removed as bool,
        sent: sent as bool,
      );
    }
    _settings.addAll((m['settings'] as Map).cast<String, String>());
    _permit = (m['permit'] as Map?)?.cast<String, Object?>();
    _key = got.key;
    return true;
  }

  Future<({Object key, Uint8List plain})?> _tryPin(String pin) async {
    await _settled();
    final box = _box;
    if (box == null || wait > Duration.zero) return null;
    final key = await _sealer.key(pin, box.salt);
    final plain = await _sealer.unseal(key, box.sealed);
    final wrong = plain == null ? box.wrong + 1 : 0;
    if (wrong != box.wrong) {
      final over = wrong - _triesAtOnce + 1;
      _box = _Box(
        box.salt,
        box.sealed,
        wrong: wrong,
        until: over > 0 ? now().millisecondsSinceEpoch + min(over * 30, 300) * 1000 : 0,
      );
      await _shelf.write(_box!.text);
    }
    return plain == null ? null : (key: key, plain: plain);
  }

  /// Forgets the key and the book. Only the scrambled copy is left.
  Future<void> lock() async {
    await _settled();
    _forget();
  }

  /// Takes everything out of this browser, also the scrambled copy.
  Future<void> wipe() async {
    await _settled();
    _forget();
    _box = null;
    shared = false;
    await _shelf.remove();
  }

  void _forget() {
    _key = null;
    _permit = null;
    _recs.clear();
    _settings.clear();
  }

  // ---- writing, one at a time ----

  Future<void> _last = Future.value();
  Future<void>? _next;

  /// Done when everything up to now is on the shelf. Changes that come while
  /// one is being written go out together in the next.
  Future<void> _save() {
    if (_key == null) return Future.value();
    return _next ??= _last.catchError((_) {}).then((_) {
      _next = null;
      return _last = _write();
    });
  }

  Future<void> _settled() async {
    try {
      await (_next ?? _last);
    } catch (_) {
      // Whoever asked for that write has been told.
    }
  }

  Future<void> _write() async {
    final key = _key, box = _box;
    if (key == null || box == null) return;
    final plain = utf8.encode(
      jsonEncode({
        'recs': [
          for (final r in _recs.values) [r.tab.name, r.id, r.v, r.at, r.by, r.removed, r.sent],
        ],
        'settings': _settings,
        'permit': _permit,
      }),
    );
    final next = _Box(box.salt, await _sealer.seal(key, plain));
    await _shelf.write(next.text);
    _box = next;
  }
}
