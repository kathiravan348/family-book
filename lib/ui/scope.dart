library;

import 'package:flutter/widgets.dart';

import '../family.dart';
import '../lock.dart';
import '../sync.dart';

/// Hands the family book to every screen, and redraws them when it changes.
class Scope extends InheritedNotifier<Listenable> {
  Scope({
    super.key,
    required this.family,
    required this.sync,
    required this.lock,
    required super.child,
  }) : super(notifier: Listenable.merge([family, sync, lock]));
  final Family family;
  final Syncer sync;
  final Lock lock;

  static Scope of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<Scope>()!;
}

extension ScopeX on BuildContext {
  Family get family => Scope.of(this).family;
  Syncer get sync => Scope.of(this).sync;
  Lock get lock => Scope.of(this).lock;
}
