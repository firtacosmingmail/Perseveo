import 'dart:async';

import 'package:habit_quest/data/remote/feature_flags_api.dart';

/// A pending `fetch` the test answers by hand ([FakeFeatureFlagsApi.hold]).
class PendingFetch {
  final String platform;
  final int build;
  final Completer<RemoteFlags> completer = Completer<RemoteFlags>();

  PendingFetch(this.platform, this.build);

  void answer(RemoteFlags flags) => completer.complete(flags);
}

/// In-memory [FeatureFlagsApi]: answers [answer] (or throws [error]) at
/// once, or, with [hold], keeps every call in [pending] until the test
/// completes it (to deliver an answer late).
class FakeFeatureFlagsApi implements FeatureFlagsApi {
  FakeFeatureFlagsApi({this.answer = RemoteFlags.off});

  RemoteFlags answer;

  /// Thrown by every call while set (offline, 5xx, bad JSON...).
  Object? error;

  bool hold = false;
  final List<PendingFetch> pending = [];

  /// `platform/build` of every call, in order.
  final List<String> calls = [];

  @override
  Future<RemoteFlags> fetch({required String platform, required int build}) {
    calls.add('$platform/$build');
    final e = error;
    if (e != null) return Future.error(e);
    if (hold) {
      final p = PendingFetch(platform, build);
      pending.add(p);
      return p.completer.future;
    }
    return Future.value(answer);
  }
}
