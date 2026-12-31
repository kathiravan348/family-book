/// A small stand-in for Google Sheets and Drive, kept in memory.
/// It behaves like the real service for the calls the app makes.
library;

import 'dart:convert';

import 'package:family_book/google.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class FakeGoogle {
  final files = <String, Map<String, List<List<Object?>>>>{};
  final sharedWith = <String, Set<String>>{};

  /// Who made a file with the app, or chose it in the app. The app may see a
  /// file only for them, even if it is shared with others too.
  final opened = <String, Set<String>>{};
  final trashed = <String>{};
  final calls = <String>[];
  bool online = true;

  /// Set to make the next append work but lose its answer on the way back.
  bool loseNextAppendAnswer = false;
  int expiredTokens = 0;

  http.Client client() => MockClient((q) async {
    if (!online) throw http.ClientException('no internet');
    final who = (q.headers['Authorization'] ?? '').replaceFirst('Bearer token-', '');
    if (expiredTokens > 0) {
      expiredTokens--;
      return http.Response('{}', 401);
    }
    final path = Uri.decodeComponent(q.url.path), args = q.url.queryParametersAll;
    calls.add('${q.method} $path');
    http.Response ok(Object? o) => http.Response.bytes(utf8.encode(jsonEncode(o)), 200);
    final body = q.body.isEmpty ? null : jsonDecode(q.body) as Map;

    if (path == '/drive/v3/about') {
      return ok({
        'user': {'emailAddress': who, 'displayName': who.split('@').first},
      });
    }
    if (path == '/v4/spreadsheets' && q.method == 'POST') {
      final id = 'sheet-number-${files.length + 1}';
      files[id] = {
        for (final s in body!['sheets'] as List)
          s['properties']['title'] as String: [
            for (final r in ((s['data'] as List?)?.first?['rowData'] as List? ?? []))
              [for (final c in r['values'] as List) c['userEnteredValue']['stringValue']],
          ],
      };
      sharedWith[id] = {who};
      opened[id] = {who};
      return ok({'spreadsheetId': id});
    }
    bool sees(String id) => sharedWith[id]!.contains(who) && (opened[id]?.contains(who) ?? false);
    if (path == '/drive/v3/files') {
      return ok({
        'files': [
          for (final id in files.keys)
            if (sees(id) && !trashed.contains(id)) {'id': id},
        ],
      });
    }
    final sheet = RegExp(r'^/v4/spreadsheets/([^/]+)/(.*)$').firstMatch(path);
    if (sheet != null) {
      final id = sheet[1]!, rest = sheet[2]!, file = files[id];
      if (file == null || !sees(id)) return http.Response('{}', 403);
      if (rest == 'values:batchGet') {
        if (args['ranges']!.any((r) => !file.containsKey(_parse(r).tab))) {
          return http.Response('{}', 400);
        }
        return ok({
          'valueRanges': [
            for (final r in args['ranges']!) {'range': r, 'values': _read(file, r)},
          ],
        });
      }
      if (rest == 'values:batchUpdate') {
        for (final d in body!['data'] as List) {
          _write(file, d['range'] as String, (d['values'] as List).cast());
        }
        return ok({});
      }
      if (rest.endsWith(':append')) {
        final tab = _parse(rest.substring('values/'.length, rest.length - 7)).tab;
        file[tab]!.addAll([
          for (final r in body!['values'] as List) [...(r as List)],
        ]);
        if (loseNextAppendAnswer) {
          loseNextAppendAnswer = false;
          throw http.ClientException('lost on the way back');
        }
        return ok({});
      }
      if (rest.startsWith('values/')) {
        final range = _parse(rest.substring(7));
        if (!file.containsKey(range.tab)) return http.Response('{}', 400);
        return ok({'values': _read(file, rest.substring(7))});
      }
    }
    final share = RegExp(r'^/drive/v3/files/([^/]+)/permissions(?:/(.+))?$').firstMatch(path);
    if (share != null) {
      final people = sharedWith[share[1]]!;
      if (q.method == 'POST') people.add(body!['emailAddress'] as String);
      if (q.method == 'DELETE') {
        people.remove(share[2]);
        return http.Response('', 204);
      }
      return ok({
        'permissions': [
          for (final p in people) {'id': p, 'emailAddress': p},
        ],
      });
    }
    return http.Response('{}', 404);
  });

  ({String tab, int from, int to}) _parse(String range) {
    final m = RegExp(r"^'?([^'!]+)'?!([A-Z])(\d+)?(?::([A-Z])(\d+)?)?$").firstMatch(range)!;
    return (
      tab: m[1]!,
      from: int.parse(m[3] ?? '1'),
      to: int.parse(m[5] ?? (m[4] == null ? m[3]! : '99999')),
    );
  }

  /// Like Google, leaves out empty cells and rows at the end.
  List<List<Object?>> _read(Map<String, List<List<Object?>>> file, String range) {
    final r = _parse(range), rows = file[r.tab]!;
    final out = [
      for (var i = r.from - 1; i < rows.length && i < r.to; i++)
        rows[i].sublist(0, rows[i].lastIndexWhere((c) => '${c ?? ''}'.isNotEmpty) + 1),
    ];
    while (out.isNotEmpty && out.last.isEmpty) {
      out.removeLast();
    }
    return out;
  }

  void _write(Map<String, List<List<Object?>>> file, String range, List<List> values) {
    final r = _parse(range), rows = file[r.tab]!;
    for (final (i, v) in values.indexed) {
      while (rows.length < r.from + i) {
        rows.add([]);
      }
      rows[r.from - 1 + i] = [...v];
    }
  }

  List<List<Object?>> tab(String title) =>
      files.values.firstWhere((f) => f.containsKey(title))[title]!;
}

/// Says yes to every question as one Google account.
class FakeAccess implements Access {
  FakeAccess(this.google, this.account);
  final FakeGoogle google;
  final String account;
  List<String>? picks;
  int forgotten = 0;

  @override
  Future<String> token({String? email, bool mayAsk = false}) async {
    if (email != null && email != account) throw const GoogleTrouble(Trouble.needsPerson);
    return 'token-$account';
  }

  @override
  Future<void> forget(String token) async => forgotten++;

  @override
  Future<List<String>> pickSheets(String email) async {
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
}
