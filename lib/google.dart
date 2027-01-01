/// Talking to Google: the person's permission, and the two family sheets.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'gemini.dart';
import 'place.dart';
import 'records.dart';

enum Trouble {
  offline,
  needsPerson,
  cancelled,
  popup,
  otherAccount,
  setup,
  notShared,
  tasksOff,
  tasksNo,
  busy,
  other,
}

class GoogleTrouble implements Exception {
  const GoogleTrouble(this.kind, [this.detail = '']);
  final Trouble kind;
  final String detail;

  /// What the person reads.
  String get say => switch (kind) {
    Trouble.offline when inBrowser =>
      'No internet just now. Keep this page open. Your entries go out when it is back.',
    Trouble.offline => 'No internet just now. Your entries are safe on this phone.',
    Trouble.needsPerson when inBrowser => 'In a browser, Google ends each login after about an hour. Go to Home and tap "Tap to update" to go on.',
    Trouble.needsPerson => 'Google needs you to log in again.',
    Trouble.cancelled => 'Google login was closed before it finished.',
    Trouble.popup =>
      'The browser did not open Google\'s window. Allow pop-ups for this page and try again.',
    Trouble.otherAccount => 'That was another Google account. This book needs $detail.',
    Trouble.setup => 'Google does not know this app yet. Finish the one-time Google setup first.',
    Trouble.notShared =>
      'This Google account can\'t open the family sheets. Ask the admin to share them again.',
    Trouble.tasksOff => 'Google Tasks is not turned on for this app yet. The admin does this once: Part 4 of the setup guide.',
    Trouble.tasksNo => 'Google did not let the app look at your tasks. Try again and allow it.',
    Trouble.busy => 'Google is busy. The app will try again soon.',
    Trouble.other => 'Google did not accept that. Try again in a minute. ($detail)',
  };
  @override
  String toString() => 'GoogleTrouble(${kind.name}, $detail)';
}

/// Permission from the person, through Google Play services on the phone.
abstract class Access {
  /// For the family sheets, or with [tasks] for looking at Google Tasks. Each
  /// is asked for on its own, so nobody is asked for tasks who does not use it.
  Future<String> token({String? email, bool mayAsk = false, bool tasks = false});
  Future<void> forget(String token);

  /// Shows Google's file picker and returns the ids of the chosen sheets.
  Future<List<String>> pickSheets(String email);

  /// Opens one of the family's own sheets in Google Sheets.
  Future<void> openSheet(String id);
}

class PhoneAccess implements Access {
  static const _channel = MethodChannel('family_book/google');

  Future<Map<Object?, Object?>> _authorize(Map<String, Object?> how) async {
    try {
      return (await _channel.invokeMethod<Map<Object?, Object?>>('authorize', how))!;
    } on PlatformException catch (e) {
      throw GoogleTrouble(switch (e.code) {
        'needs_person' => Trouble.needsPerson,
        'cancelled' => Trouble.cancelled,
        'offline' => Trouble.offline,
        'setup' => Trouble.setup,
        _ => Trouble.other,
      }, e.message ?? '');
    }
  }

  @override
  Future<String> token({String? email, bool mayAsk = false, bool tasks = false}) async {
    final r = await _authorize({'email': email, 'mayAsk': mayAsk, 'pick': false, 'tasks': tasks});
    final t = r['token'] as String?;
    if (t == null || t.isEmpty) throw const GoogleTrouble(Trouble.needsPerson, 'no token');
    return t;
  }

  @override
  Future<List<String>> pickSheets(String email) async {
    final r = await _authorize({'email': email, 'mayAsk': true, 'pick': true});
    return (r['picked'] as List? ?? []).cast<String>();
  }

  @override
  Future<void> forget(String token) => _channel.invokeMethod('clearToken', {'token': token});

  @override
  Future<void> openSheet(String id) => _channel.invokeMethod('open', {'sheet': id});
}

/// One row as it stands in a sheet. [row] is its number there, from 2 down.
class SheetRow {
  const SheetRow(this.row, this.rec);
  final int row;

  /// Null when a person typed something the app can't read.
  final Rec? rec;
}

/// Whose Google account gave this permission.
Future<({String email, String name})> whoIs(http.Client client, String token) async {
  final Map<String, Object?> about;
  try {
    final r = await client
        .get(
          Uri.parse('${Sheets._drive}/about?fields=user(emailAddress,displayName)'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) {
      throw GoogleTrouble(r.statusCode == 403 ? Trouble.setup : Trouble.other, '${r.statusCode}');
    }
    about = ((jsonDecode(utf8.decode(r.bodyBytes)) as Map)['user'] as Map).cast<String, Object?>();
  } on SocketException {
    throw const GoogleTrouble(Trouble.offline);
  } on http.ClientException {
    throw const GoogleTrouble(Trouble.offline);
  } on TimeoutException {
    throw const GoogleTrouble(Trouble.offline);
  }
  return (
    email: (about['emailAddress'] as String).toLowerCase(),
    name: (about['displayName'] as String?) ?? '',
  );
}

const _bookTitles = {Book.budget: 'Family budget', Book.kept: 'Kept aside'};
const _aboutKind = 'Family book app';

/// How the sheets are laid out, written on their About tab. It goes up when
/// that sheet gets new tabs or columns: 2 since 1.0.6, for cards, loans and
/// planned payments, and 3 since 1.0.7, for planned money to someone outside
/// the book.
const _layouts = {Book.budget: '1', Book.kept: '3'};
const folderTitle = 'Family book';
const _sheetType = 'application/vnd.google-apps.spreadsheet';
const _folderType = 'application/vnd.google-apps.folder';

/// The few calls the app makes to Google Sheets and Google Drive.
class Sheets {
  Sheets(this.access, this.client);
  final Access access;
  final http.Client client;
  String? email;

  /// The sheets that are known to have every column.
  final _wide = <String>{};

  static const _sheets = 'https://sheets.googleapis.com/v4/spreadsheets';
  static const _drive = 'https://www.googleapis.com/drive/v3';
  static const _tasks = 'https://tasks.googleapis.com/tasks/v1';

  Future<Map<String, Object?>> _call(
    String method,
    String url, {
    Object? body,
    bool mayAsk = false,
    bool tasks = false,
    bool again = true,
  }) async {
    final token = await access.token(email: email, mayAsk: mayAsk, tasks: tasks);
    final http.Response r;
    try {
      final q = http.Request(method, Uri.parse(url))..headers['Authorization'] = 'Bearer $token';
      if (body != null) {
        q.headers['Content-Type'] = 'application/json; charset=utf-8';
        q.body = jsonEncode(body);
      }
      r = await http.Response.fromStream(await client.send(q).timeout(const Duration(seconds: 30)));
    } on SocketException {
      throw const GoogleTrouble(Trouble.offline);
    } on http.ClientException {
      throw const GoogleTrouble(Trouble.offline);
    } on TimeoutException {
      throw const GoogleTrouble(Trouble.offline);
    }
    if (r.statusCode == 401) {
      await access.forget(token);
      if (again) {
        return _call(method, url, body: body, mayAsk: mayAsk, tasks: tasks, again: false);
      }
      throw const GoogleTrouble(Trouble.needsPerson);
    }
    final text = utf8.decode(r.bodyBytes, allowMalformed: true);
    if (r.statusCode >= 200 && r.statusCode < 300) {
      return text.isEmpty ? {} : (jsonDecode(text) as Map).cast<String, Object?>();
    }
    throw GoogleTrouble(switch (r.statusCode) {
      403 when text.contains('SERVICE_DISABLED') || text.contains('accessNotConfigured') =>
        Trouble.setup,
      403 when text.contains('rateLimitExceeded') || text.contains('RATE_LIMIT') => Trouble.busy,
      403 || 404 => Trouble.notShared,
      429 || >= 500 => Trouble.busy,
      _ => Trouble.other,
    }, '${r.statusCode}');
  }

  /// Lets the person choose a Google account, and returns whose it is.
  Future<({String email, String name})> login() async {
    email = null;
    // Google asks once here. The calls after it must not ask again, and must
    // not fall back to another account on the phone.
    final token = await access.token(mayAsk: true);
    final who = await whoIs(client, token);
    email = who.email;
    return who;
  }

  // ---- making and finding the two sheets ----

  static Map<String, Object?> _cell(String s, {bool bold = false}) => {
    'userEnteredValue': {'stringValue': s},
    if (bold)
      'userEnteredFormat': {
        'textFormat': {'bold': true},
      },
  };

  Future<String> create(Book book, String familyId) async {
    final tabs = Tab.values.where((t) => t.book == book);
    final r = await _call(
      'POST',
      '$_sheets?fields=spreadsheetId',
      body: {
        'properties': {'title': _bookTitles[book]},
        'sheets': [
          for (final t in tabs)
            {
              'properties': {
                'title': t.title,
                'gridProperties': {'frozenRowCount': 1},
              },
              'data': [
                {
                  'rowData': [
                    {
                      'values': [for (final c in t.cols) _cell(c.title, bold: true)],
                    },
                  ],
                  'columnMetadata': [
                    for (final c in t.cols)
                      c.hidden
                          ? {'hiddenByUser': true}
                          : {'pixelSize': c.key == 'what' ? 200 : 120},
                  ],
                },
              ],
            },
          if (book == Book.budget)
            {
              'properties': {'title': 'Report'},
            },
          {
            'properties': {'title': 'About'},
            'data': [
              {
                'rowData': [
                  {
                    'values': [
                      _cell(_aboutKind), _cell(book.name), _cell(familyId), //
                      _cell(_layouts[book]!),
                    ],
                  },
                  {
                    'values': [
                      _cell(
                        'Please make changes only in the app. Do not delete or move rows here.',
                      ),
                    ],
                  },
                ],
              },
            ],
          },
        ],
      },
    );
    return r['spreadsheetId'] as String;
  }

  /// The spreadsheets the app may open for this person: the ones it made for
  /// them, and the ones they once chose in it. Google shows it no others.
  Future<List<String>> mine() async => [
    for (final f in await _files(_sheetType, 'id')) f['id'] as String,
  ];

  Future<List<Map<String, Object?>>> _files(String type, String fields) =>
      _all('$_drive/files', 'files', fields, {
        'q': "mimeType='$type' and trashed=false",
        'corpora': 'user', // their own files and those shared with them
        'orderBy': 'createdTime',
        'pageSize': '100',
      });

  /// Every item of a long list, which Google gives page by page.
  Future<List<Map<String, Object?>>> _all(
    String url,
    String items,
    String fields,
    Map<String, String> how, {
    bool tasks = false,
  }) async {
    final got = <Map<String, Object?>>[];
    String? page;
    do {
      final q = {...how, 'fields': 'nextPageToken,$items($fields)', 'pageToken': ?page};
      final r = await _call(
        'GET',
        Uri.parse(url).replace(queryParameters: q).toString(),
        tasks: tasks,
      );
      got.addAll([for (final f in r[items] as List? ?? []) (f as Map).cast()]);
      page = r['nextPageToken'] as String?;
    } while (page != null);
    return got;
  }

  // ---- what Gemini wrote in Google Tasks ----

  /// Asks the person if the app may look at their tasks. It can never change
  /// them.
  Future<void> askTasks() => _forTasks(() => access.token(email: email, mayAsk: true, tasks: true));

  /// The lines from Gemini in the tasks that are not ticked off. All other
  /// tasks are passed over and kept nowhere.
  Future<List<Spoken>> spoken() => _forTasks(() async {
    final lists = await _all('$_tasks/users/@me/lists', 'items', 'id', {}, tasks: true);
    final tasks = await Future.wait([
      for (final l in lists)
        _all(
          '$_tasks/lists/${Uri.encodeComponent('${l['id']}')}/tasks',
          'items',
          'id,title,notes',
          {'showCompleted': 'false', 'maxResults': '100'},
          tasks: true,
        ),
    ]);
    return [
      for (final list in tasks)
        for (final t in list) ...Spoken.inTask(t),
    ];
  });

  Future<T> _forTasks<T>(Future<T> Function() work) async {
    try {
      return await work();
    } on GoogleTrouble catch (e) {
      throw switch (e.kind) {
        Trouble.setup => GoogleTrouble(Trouble.tasksOff, e.detail),
        Trouble.needsPerson || Trouble.notShared => GoogleTrouble(Trouble.tasksNo, e.detail),
        _ => e,
      };
    }
  }

  // ---- the folder ----

  /// Puts these sheets of one family in a folder of their own, and lets only
  /// their owner share them. The folder itself is shared with nobody.
  ///
  /// Each sheet is moved once and then carries a mark, so one that its owner
  /// moves somewhere else later stays there. False if they are someone else's.
  Future<bool> tidy(List<String> ids, String familyId) async {
    final now = await Future.wait(
      ids.map((id) => _call('GET', '$_drive/files/$id?fields=ownedByMe,parents,appProperties')),
    );
    if (now.any((f) => f['ownedByMe'] != true)) return false;
    final left = [
      for (final (i, f) in now.indexed)
        if ((f['appProperties'] as Map?)?['tidied'] == null) i,
    ];
    if (left.isEmpty) return true;
    final folder = await _folder(familyId);
    await Future.wait([
      for (final i in left)
        () {
          final from = (now[i]['parents'] as List? ?? const []).cast<String>();
          final move = from.contains(folder)
              ? ''
              : '&addParents=$folder${from.isEmpty ? '' : '&removeParents=${from.join(',')}'}';
          return _call(
            'PATCH',
            '$_drive/files/${ids[i]}?fields=id$move',
            body: {
              'writersCanShare': false,
              'appProperties': {'tidied': 'yes'},
            },
          );
        }(),
    ]);
    return true;
  }

  /// The folder made for this family before, or a new one. Google shows the
  /// app only the folders that the app made.
  Future<String> _folder(String familyId) async {
    for (final f in await _files(_folderType, 'id,ownedByMe,appProperties')) {
      if (f['ownedByMe'] == true && (f['appProperties'] as Map?)?['family'] == familyId) {
        return f['id'] as String;
      }
    }
    final r = await _call(
      'POST',
      '$_drive/files?fields=id',
      body: {
        'name': folderTitle,
        'mimeType': _folderType,
        'appProperties': {'family': familyId},
      },
    );
    return r['id'] as String;
  }

  /// Which of the family's sheets this is, or null if it is some other file.
  Future<({Book book, String family})?> identify(String id) async {
    try {
      final r = await _call('GET', '$_sheets/$id/values/${Uri.encodeComponent('About!A1:D1')}');
      final row = ((r['values'] as List?)?.firstOrNull as List?)?.cast<Object?>();
      if (row == null || row.length < 3 || row[0] != _aboutKind) return null;
      final book = Book.values.asNameMap()[row[1]];
      return book == null ? null : (book: book, family: '${row[2]}');
    } on GoogleTrouble catch (e) {
      // A sheet without an About tab answers 400.
      if (e.kind == Trouble.other || e.kind == Trouble.notShared) return null;
      rethrow;
    }
  }

  /// Gives a sheet that an earlier version made the tabs and columns it does
  /// not have yet. Nothing that is in it moves.
  Future<void> _widen(String id, Book book) async {
    if (_layouts[book] == '1' || _wide.contains(id)) return;
    if (await _layoutOf(id) < int.parse(_layouts[book]!)) {
      final r = await _call(
        'GET',
        '$_sheets/$id?fields=sheets.properties(sheetId,title,gridProperties)',
      );
      final tabs = {
        for (final s in (r['sheets'] as List).cast<Map>())
          (s['properties'] as Map)['title']: s['properties'] as Map,
      };
      final ask = <Map<String, Object?>>[];
      for (final t in Tab.values.where((t) => t.book == book)) {
        final wide = {'columnCount': t.cols.length}, there = tabs[t.title];
        var tab = there?['sheetId'] as int? ?? 7000 + t.index;
        while (there == null && tabs.values.any((p) => p['sheetId'] == tab)) {
          tab++;
        }
        if (there == null) {
          ask.add({
            'addSheet': {
              'properties': {
                'sheetId': tab,
                'title': t.title,
                'gridProperties': {'rowCount': 1000, 'frozenRowCount': 1, ...wide},
              },
            },
          });
        } else if (((there['gridProperties'] as Map)['columnCount'] as int) < t.cols.length) {
          ask.add({
            'updateSheetProperties': {
              'properties': {'sheetId': tab, 'gridProperties': wide},
              'fields': 'gridProperties.columnCount',
            },
          });
        }
        ask.add(_words(tab, [for (final c in t.cols) c.title], bold: true));
        for (final (i, c) in t.cols.indexed) {
          if (!c.hidden) continue;
          ask.add({
            'updateDimensionProperties': {
              'range': {'sheetId': tab, 'dimension': 'COLUMNS', 'startIndex': i, 'endIndex': i + 1},
              'properties': {'hiddenByUser': true},
              'fields': 'hiddenByUser',
            },
          });
        }
      }
      if (tabs['About'] case final p?) {
        ask.add(_words(p['sheetId'] as int, [_layouts[book]!], from: 3));
      }
      try {
        await _call('POST', '$_sheets/$id:batchUpdate', body: {'requests': ask});
      } on GoogleTrouble catch (e) {
        // Another phone may have done all of it a moment before.
        if (e.kind != Trouble.other || await _layoutOf(id) < int.parse(_layouts[book]!)) rethrow;
      }
    }
    _wide.add(id);
  }

  Future<int> _layoutOf(String id) async {
    try {
      final r = await _call('GET', '$_sheets/$id/values/${Uri.encodeComponent('About!A1:D1')}');
      final row = (r['values'] as List?)?.firstOrNull as List? ?? const [];
      return row.length < 4 ? 1 : int.tryParse('${row[3]}') ?? 1;
    } on GoogleTrouble catch (e) {
      if (e.kind == Trouble.other) return 1; // someone took the About tab out
      rethrow;
    }
  }

  /// Writes words in the first row, from the column [from] on.
  static Map<String, Object?> _words(
    int tab,
    List<String> all, {
    int from = 0,
    bool bold = false,
  }) => {
    'updateCells': {
      'start': {'sheetId': tab, 'rowIndex': 0, 'columnIndex': from},
      'rows': [
        {
          'values': [for (final s in all) _cell(s, bold: bold)],
        },
      ],
      'fields': 'userEnteredValue${bold ? ',userEnteredFormat.textFormat.bold' : ''}',
    },
  };

  // ---- rows ----

  Future<Map<Tab, List<SheetRow>>> read(String id, Book book) async {
    await _widen(id, book);
    final tabs = Tab.values.where((t) => t.book == book).toList();
    final ranges = tabs.map(
      (t) => 'ranges=${Uri.encodeQueryComponent("'${t.title}'!A2:${t.lastLetter}")}',
    );
    final r = await _call(
      'GET',
      '$_sheets/$id/values:batchGet?${ranges.join('&')}&valueRenderOption=UNFORMATTED_VALUE&dateTimeRenderOption=FORMATTED_STRING',
    );
    final got = r['valueRanges'] as List;
    return {
      for (final (i, t) in tabs.indexed)
        t: [
          for (final (n, row) in ((got[i] as Map)['values'] as List? ?? []).indexed)
            if ((row as List).any((c) => '$c'.isNotEmpty)) SheetRow(n + 2, _readRow(t, row)),
        ],
    };
  }

  static Rec? _readRow(Tab t, List<Object?> row) {
    final v = <String, Object?>{};
    for (final (i, c) in t.cols.indexed) {
      if (c.shown || i >= row.length) continue;
      final x = row[i];
      if (c.number) {
        final n = x is num ? x : num.tryParse('$x'.replaceAll(RegExp(r'[₹,\s]'), ''));
        if (n == null && '$x'.isNotEmpty && !c.ifAny) return null;
        v[c.key] = n?.round() ?? 0;
      } else {
        v[c.key] = '$x';
      }
    }
    String cut(String k) => '${v.remove(k) ?? ''}';
    final id = cut('id'), by = cut('by'), status = cut('status');
    final at = DateTime.tryParse(cut('at'))?.toUtc().millisecondsSinceEpoch ?? 0;
    return checked(Rec(t, id, v, at: at, by: by, removed: status == 'Deleted', sent: true));
  }

  static List<Object> writeRow(Rec r, String Function(Rec r, String key) shown) => [
    for (final c in r.tab.cols)
      if (c.shown)
        shown(r, c.key)
      else
        switch (c.key) {
          'id' => r.id,
          'by' => r.by,
          'at' => DateTime.fromMillisecondsSinceEpoch(r.at, isUtc: true).toIso8601String(),
          'status' => r.removed ? 'Deleted' : '',
          _ when c.ifAny && r.number(c.key) == 0 => '',
          _ => c.number ? r.number(c.key) : r.text(c.key),
        },
  ];

  Future<void> append(String id, Tab t, List<List<Object>> rows) => _call(
    'POST',
    '$_sheets/$id/values/${Uri.encodeComponent("'${t.title}'!A1")}:append'
        '?valueInputOption=RAW&insertDataOption=INSERT_ROWS',
    body: {'values': rows},
  );

  Future<void> overwrite(String id, Map<String, List<List<Object>>> ranges) => _call(
    'POST',
    '$_sheets/$id/values:batchUpdate',
    body: {
      'valueInputOption': 'RAW',
      'data': [
        for (final e in ranges.entries) {'range': e.key, 'values': e.value},
      ],
    },
  );

  // ---- sharing ----

  Future<void> share(String id, String person, String message) => _call(
    'POST',
    '$_drive/files/$id/permissions?sendNotificationEmail=true'
        '&emailMessage=${Uri.encodeQueryComponent(message)}&fields=id',
    body: {'role': 'writer', 'type': 'user', 'emailAddress': person},
  );

  Future<void> unshare(String id, String person) async {
    final r = await _call(
      'GET',
      '$_drive/files/$id/permissions?fields=permissions(id,emailAddress)',
    );
    for (final p in (r['permissions'] as List? ?? []).cast<Map<String, Object?>>()) {
      if ('${p['emailAddress']}'.toLowerCase() == person.toLowerCase()) {
        await _call('DELETE', '$_drive/files/$id/permissions/${p['id']}');
      }
    }
  }
}
