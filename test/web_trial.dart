/// The web version with a pretend Google, to try its pages, its PIN and the
/// browser's real storage without a login:
///
///     flutter build web -t test/web_trial.dart -o build/web-trial
///
/// Never put this one on the site.
library;

import 'package:family_book/app.dart';
import 'package:family_book/browser/access.dart';
import 'package:family_book/browser/js.dart';
import 'package:family_book/browser/lock.dart';
import 'package:family_book/browser/store.dart';
import 'package:family_book/family.dart';
import 'package:family_book/google.dart';
import 'package:family_book/sync.dart';
import 'package:flutter/widgets.dart';

import 'fake_browser.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!await onlyTab()) {
    return runApp(const Center(child: Text('other tab', textDirection: TextDirection.ltr)));
  }
  final google = await googleWithBook(now: DateTime.now()), client = google.client();
  final store = await BrowserStore.open(BrowserShelf(), BrowserSealer());
  final family = Family(store);
  await family.load();
  final access = BrowserAccess(
    store,
    FakeWindows(google, Uri.base.queryParameters['who'] ?? 'ravi@example.com'),
    whose: (token) async => (await whoIs(client, token)).email,
    usesTasks: () => false,
  );
  final sync = Syncer(family, Sheets(access, client));
  warnBeforeLeaving(() => !store.hasPin && family.unsent > 0);
  runApp(FamilyBook(family: family, sync: sync, lock: BrowserLock(family, store, sync)));
}
