/// Puts the app together on an Android phone.
library;

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import 'app.dart';
import 'family.dart';
import 'google.dart';
import 'lock.dart';
import 'store.dart';
import 'sync.dart';

Future<Widget> start() async {
  final family = Family(await Store.onPhone());
  await family.load();
  return FamilyBook(
    family: family,
    sync: Syncer(family, Sheets(PhoneAccess(), http.Client())),
    lock: Lock(family, PhoneOwner()),
  );
}
