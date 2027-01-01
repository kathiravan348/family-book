import 'package:flutter/widgets.dart';

import 'start_phone.dart' if (dart.library.js_interop) 'browser/start.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(await start());
}
