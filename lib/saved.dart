/// The device's own copy of the family book.
library;

import 'records.dart';

abstract interface class Saved {
  Future<List<Rec>> everything();

  /// All of [recs] are saved, or none of them.
  Future<void> put(Iterable<Rec> recs);
  Future<Map<String, String>> allSettings();
  Future<void> set(String key, String value);
  Future<void> clear();
  Future<void> close();
}
