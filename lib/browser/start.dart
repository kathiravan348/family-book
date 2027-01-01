/// Puts the app together in a browser.
library;

import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../family.dart';
import '../google.dart';
import '../sync.dart';
import '../ui/look.dart';
import 'access.dart';
import 'js.dart';
import 'lock.dart';
import 'store.dart';

/// From the file web-settings.json, when the web version is built.
const _clientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
const _pickerKey = String.fromEnvironment('GOOGLE_PICKER_KEY');

Future<Widget> start() async {
  if (!await onlyTab()) return const _OtherTab();
  final google = BrowserGoogle(clientId: _clientId, pickerKey: _pickerKey);
  unawaited(google.prepare());
  final store = await BrowserStore.open(BrowserShelf(), BrowserSealer());
  final family = Family(store), client = http.Client();
  await family.load();
  final access = BrowserAccess(
    store,
    google,
    whose: (token) async => (await whoIs(client, token)).email,
    usesTasks: () => family.setting('gemini') == 'on',
  );
  final sync = Syncer(family, Sheets(access, client));
  // With a PIN, what is not sent yet waits in the scrambled copy.
  warnBeforeLeaving(() => !store.hasPin && family.unsent > 0);
  return FamilyBook(
    family: family,
    sync: sync,
    lock: BrowserLock(family, store, sync, onPin: () => unawaited(keepForLong())),
  );
}

class _OtherTab extends StatelessWidget {
  const _OtherTab();
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Family book',
    debugShowCheckedModeBanner: false,
    theme: look(),
    home: Scaffold(
      backgroundColor: C.maroon,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Family book is already open in another tab',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: C.white),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Go on there, or close that tab first.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 17, color: C.onMaroon),
                ),
                const SizedBox(height: 24),
                FilledButton(onPressed: loadAgain, child: const Text('Open it here')),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
