import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'family.dart';
import 'google.dart';
import 'lock.dart';
import 'store.dart';
import 'sync.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final family = Family(await Store.onPhone());
  await family.load();
  runApp(
    FamilyBook(
      family: family,
      sync: Syncer(family, Sheets(PhoneAccess(), http.Client())),
      lock: Lock(family, PhoneOwner()),
    ),
  );
}
