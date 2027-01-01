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

  /// How many columns each tab of a sheet has. Google refuses to read or write
  /// further to the right.
  final columns = <String, Map<String, int>>{};

  /// The number of each tab, and the columns the app hid later on.
  final tabIds = <String, Map<String, int>>{};
  final hidden = <String, Set<int>>{};

  /// Runs while one phone gives a sheet new tabs and columns.
  Future<void> Function()? duringWidening;

  /// Columns a new tab has that nobody uses.
  int spare = 0;

  /// Who made a file with the app, or chose it in the app. The app may see a
  /// file only for them, even if it is shared with others too.
  final opened = <String, Set<String>>{};
  final trashed = <String>{};

  /// What Google Drive knows of a file or folder: its owner, where it is, who
  /// may share it, and the app's own marks. "drive of ..." is the top of a Drive.
  final about = <String, Map<String, Object?>>{};

  /// Google Tasks: by person, each list with its tasks.
  final tasks = <String, Map<String, List<Map<String, Object?>>>>{};

  /// Whether the admin turned on the Google Tasks API.
  bool tasksOn = true;

  /// Runs while the app reads the tasks.
  Future<void> Function()? duringTasks;

  /// Set to make changes to files fail with this answer: how many times, what.
  int refuseMoves = 0, refusal = 403;

  /// Runs while Google is making a folder.
  Future<void> Function()? duringFolder;
  final calls = <String>[];
  bool online = true;

  /// Set to make the next append work but lose its answer on the way back.
  bool loseNextAppendAnswer = false;
  int expiredTokens = 0;

  http.Client client() => MockClient((q) async {
    if (!online) throw http.ClientException('no internet');
    final token = (q.headers['Authorization'] ?? '').replaceFirst('Bearer token-', '');
    final who = token.replaceFirst(' for tasks', '');
    if (expiredTokens > 0) {
      expiredTokens--;
      return http.Response('{}', 401);
    }
    final path = Uri.decodeComponent(q.url.path), args = q.url.queryParametersAll;
    calls.add('${q.method} $path');
    http.Response ok(Object? o) => http.Response.bytes(utf8.encode(jsonEncode(o)), 200);
    final body = q.body.isEmpty ? null : jsonDecode(q.body) as Map;

    if (path.startsWith('/tasks/v1/')) {
      if (token == who) return http.Response('{"reason": "ACCESS_TOKEN_SCOPE_INSUFFICIENT"}', 403);
      if (!tasksOn) return http.Response('{"reason": "SERVICE_DISABLED"}', 403);
      if (q.method != 'GET') return http.Response('{}', 403);
      final lists = tasks[who] ?? {'My Tasks': []};
      List<Object?> page(List<Object?> all, int most) {
        final from = int.parse(args['pageToken']?.single ?? '0');
        return all.skip(from).take(most).toList();
      }

      Map<String, Object?> answer(List<Object?> all, int most) {
        final to = int.parse(args['pageToken']?.single ?? '0') + most;
        return {'items': page(all, most), if (to < all.length) 'nextPageToken': '$to'};
      }

      if (path == '/tasks/v1/users/@me/lists') {
        await duringTasks?.call();
        return ok(
          answer([
            for (final l in lists.keys) {'id': l, 'title': l},
          ], 1000),
        );
      }
      final list = lists[RegExp(r'^/tasks/v1/lists/(.+)/tasks$').firstMatch(path)?[1]];
      if (list == null) return http.Response('{}', 404);
      final done = args['showCompleted']?.single != 'false';
      return ok(
        answer([
          for (final t in list)
            if (done || t['status'] != 'completed') t,
        ], int.parse(args['maxResults']?.single ?? '20')),
      );
    }
    // The permission for tasks does not open the sheets.
    if (token != who) return http.Response('{}', 403);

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
      columns[id] = {
        for (final t in files[id]!.entries)
          t.key: spare + t.value.fold(2, (most, r) => r.length > most ? r.length : most),
      };
      sharedWith[id] = {who};
      opened[id] = {who};
      about[id] = _made(who, 'application/vnd.google-apps.spreadsheet');
      return ok({'spreadsheetId': id});
    }
    bool sees(String id) => sharedWith[id]!.contains(who) && (opened[id]?.contains(who) ?? false);
    Map<String, Object?> facts(String id) => {
      'id': id,
      'ownedByMe': about[id]!['owner'] == who,
      'parents': [if (about[id]!['owner'] == who) about[id]!['parent']],
      'appProperties': about[id]!['appProperties'],
    };
    if (path == '/drive/v3/files' && q.method == 'POST') {
      final id = 'folder-number-${about.length + 1}';
      about[id] = _made(who, body!['mimeType'] as String)
        ..['name'] = body['name']
        ..['appProperties'] = body['appProperties'];
      sharedWith[id] = {who};
      opened[id] = {who};
      await duringFolder?.call();
      return ok({'id': id});
    }
    if (path == '/drive/v3/files') {
      final type = RegExp("mimeType='([^']+)'").firstMatch(args['q']!.single)![1];
      return ok({
        'files': [
          for (final id in about.keys)
            if (about[id]!['type'] == type && sees(id) && !trashed.contains(id)) facts(id),
        ],
      });
    }
    final one = RegExp(r'^/drive/v3/files/([^/]+)$').firstMatch(path);
    if (one != null) {
      final id = one[1]!;
      if (!about.containsKey(id) || !sees(id)) return http.Response('{}', 404);
      if (q.method == 'GET') return ok(facts(id));
      if (refuseMoves > 0) {
        refuseMoves--;
        return http.Response('{}', refusal);
      }
      final to = args['addParents']?.single, from = args['removeParents']?.single;
      if (about[id]!['owner'] != who) return http.Response('{}', 403);
      if (to != null) {
        // A file is in one folder: the old one must be named, the new one real.
        if (from != about[id]!['parent'] || about[to]?['owner'] != who || trashed.contains(to)) {
          return http.Response('{}', 400);
        }
        about[id]!['parent'] = to;
      }
      about[id]!.addAll((body ?? {}).cast());
      return ok({'id': id});
    }
    final whole = RegExp(r'^/v4/spreadsheets/([^/:]+)(:batchUpdate)?$').firstMatch(path);
    if (whole != null) {
      final id = whole[1]!, file = files[id];
      if (file == null || !sees(id)) return http.Response('{}', 403);
      final wide = columns[id]!, ids = tabIds.putIfAbsent(id, () => {});
      for (final (i, t) in file.keys.indexed) {
        ids.putIfAbsent(t, () => 100 + i);
      }
      if (q.method == 'GET') {
        return ok({
          'sheets': [
            for (final t in file.keys)
              {
                'properties': {
                  'sheetId': ids[t],
                  'title': t,
                  'gridProperties': {'rowCount': 1000, 'columnCount': wide[t]},
                },
              },
          ],
        });
      }
      final asked = (body!['requests'] as List).cast<Map>();
      await duringWidening?.call();
      String? named(Object? tab) => ids.entries.where((e) => e.value == tab).firstOrNull?.key;
      for (final r in asked) {
        // Google does all of them or none, and a new tab comes first here.
        if (r['addSheet'] case final Map a) {
          final p = a['properties'] as Map, title = p['title'] as String;
          if (file.containsKey(title) || named(p['sheetId']) != null) {
            return http.Response('{}', 400);
          }
          file[title] = [[]];
          ids[title] = p['sheetId'] as int;
          wide[title] = (p['gridProperties'] as Map)['columnCount'] as int;
        } else if (r['updateSheetProperties'] case final Map u) {
          if (u['fields'] != 'gridProperties.columnCount') return http.Response('{}', 400);
          final p = u['properties'] as Map;
          wide[named(p['sheetId'])!] = (p['gridProperties'] as Map)['columnCount'] as int;
        } else if (r['updateDimensionProperties'] case final Map u) {
          final at = u['range'] as Map, tab = named(at['sheetId'])!;
          if (u['fields'] != 'hiddenByUser' || at['dimension'] != 'COLUMNS') {
            return http.Response('{}', 400);
          }
          if ((at['endIndex'] as int) > wide[tab]!) return http.Response('{}', 400);
          hidden.putIfAbsent('$id $tab', () => {}).add(at['startIndex'] as int);
        } else if (r['updateCells'] case final Map u) {
          final at = u['start'] as Map, tab = named(at['sheetId'])!;
          final row = file[tab]![at['rowIndex'] as int], from = at['columnIndex'] as int;
          final cells = ((u['rows'] as List).single as Map)['values'] as List;
          if (from + cells.length > wide[tab]!) return http.Response('{}', 400);
          while (row.length < from + cells.length) {
            row.add('');
          }
          for (final (i, c) in cells.indexed) {
            row[from + i] = ((c as Map)['userEnteredValue'] as Map)['stringValue'];
          }
        } else {
          return http.Response('{}', 400);
        }
      }
      return ok({});
    }
    final sheet = RegExp(r'^/v4/spreadsheets/([^/]+)/(.*)$').firstMatch(path);
    if (sheet != null) {
      final id = sheet[1]!, rest = sheet[2]!, file = files[id];
      if (file == null || !sees(id)) return http.Response('{}', 403);
      bool fits(String range) {
        final r = _parse(range);
        return file.containsKey(r.tab) && r.last <= columns[id]![r.tab]!;
      }

      if (rest == 'values:batchGet') {
        if (!args['ranges']!.every(fits)) return http.Response('{}', 400);
        return ok({
          'valueRanges': [
            for (final r in args['ranges']!) {'range': r, 'values': _read(file, r)},
          ],
        });
      }
      if (rest == 'values:batchUpdate') {
        for (final d in body!['data'] as List) {
          if (!fits(d['range'] as String)) return http.Response('{}', 400);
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
        if (!fits(rest.substring(7))) return http.Response('{}', 400);
        return ok({'values': _read(file, rest.substring(7))});
      }
    }
    final share = RegExp(r'^/drive/v3/files/([^/]+)/permissions(?:/(.+))?$').firstMatch(path);
    if (share != null) {
      final people = sharedWith[share[1]]!, file = about[share[1]]!;
      if (q.method != 'GET' && file['writersCanShare'] == false && file['owner'] != who) {
        return http.Response('{}', 403);
      }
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

  Map<String, Object?> _made(String who, String type) => {
    'owner': who,
    'type': type,
    'parent': 'drive of $who',
    'writersCanShare': true,
  };

  List<String> get folders => [
    for (final e in about.entries)
      if (e.value['type'] == 'application/vnd.google-apps.folder') e.key,
  ];

  ({String tab, int from, int to, int last}) _parse(String range) {
    final m = RegExp(r"^'?([^'!]+)'?!([A-Z])(\d+)?(?::([A-Z])(\d+)?)?$").firstMatch(range)!;
    return (
      tab: m[1]!,
      from: int.parse(m[3] ?? '1'),
      to: int.parse(m[5] ?? (m[4] == null ? m[3]! : '99999')),
      last: (m[4] ?? m[2]!).codeUnitAt(0) - 64,
    );
  }

  /// Like Google, leaves out empty cells and rows at the end.
  List<List<Object?>> _read(Map<String, List<List<Object?>>> file, String range) {
    final r = _parse(range), rows = file[r.tab]!;
    final out = [
      for (final row in rows.take(r.to).skip(r.from - 1).map((x) => x.take(r.last).toList()))
        row.sublist(0, row.lastIndexWhere((c) => '${c ?? ''}'.isNotEmpty) + 1),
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
      // The cells to the right of what is written stay as they are.
      final old = rows[r.from - 1 + i];
      rows[r.from - 1 + i] = [...v, ...old.skip(v.length)];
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

  /// Whether the person says yes to viewing their tasks, and if they did.
  bool sayYes = true, tasksAllowed = false;
  int askedTasks = 0;

  @override
  Future<String> token({String? email, bool mayAsk = false, bool tasks = false}) async {
    if (email != null && email != account) throw const GoogleTrouble(Trouble.needsPerson);
    if (tasks && !tasksAllowed) {
      if (!mayAsk) throw const GoogleTrouble(Trouble.needsPerson);
      askedTasks++;
      if (!sayYes) throw const GoogleTrouble(Trouble.cancelled);
      tasksAllowed = true;
    }
    return 'token-$account${tasks ? ' for tasks' : ''}';
  }

  @override
  Future<void> forget(String token) async => forgotten++;

  @override
  Future<void> openSheet(String id) async {}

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
