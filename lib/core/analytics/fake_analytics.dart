import 'analytics.dart';

/// One recorded [FakeAnalytics] call.
typedef RecordedEvent = ({String name, Map<String, Object> properties});

/// Records every call, for tests. Behaves like the real service: while
/// [enabled] is false, events are not recorded (starts enabled).
class FakeAnalytics implements Analytics {
  FakeAnalytics({bool enabled = true}) : _enabled = enabled;

  bool _enabled;
  final events = <RecordedEvent>[];
  final screens = <String>[];
  final exceptions = <Object>[];
  final identified = <String>[];
  int resets = 0;
  int flushes = 0;
  String? userId;

  /// Names of [events], in order.
  List<String> get names => [for (final e in events) e.name];

  /// [events] as `name {key: value}` strings, easy to compare in tests.
  List<String> get log => [
    for (final e in events)
      e.properties.isEmpty ? e.name : '${e.name} ${e.properties}',
  ];

  /// The properties of the last event called [name].
  Map<String, Object>? last(String name) {
    for (final e in events.reversed) {
      if (e.name == name) return e.properties;
    }
    return null;
  }

  @override
  bool get enabled => _enabled;

  @override
  Future<void> setEnabled(bool enabled) async {
    _enabled = enabled;
    final user = userId;
    if (enabled && user != null) identified.add(user);
  }

  @override
  void capture(String event, [Map<String, Object> properties = const {}]) {
    if (_enabled) events.add((name: event, properties: Map.of(properties)));
  }

  @override
  void screen(String name) {
    if (_enabled) screens.add(name);
  }

  @override
  void identify(String userId) {
    this.userId = userId;
    if (_enabled) identified.add(userId);
  }

  @override
  void reset() {
    userId = null;
    resets++;
  }

  @override
  void captureException(
    Object error,
    StackTrace? stackTrace, {
    bool fatal = false,
  }) {
    if (_enabled) exceptions.add(error);
  }

  @override
  Future<void> flush() async => flushes++;
}
