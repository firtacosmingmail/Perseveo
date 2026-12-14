import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Web: posthog_flutter forwards every call to `window.posthog`, which the
/// page must have loaded and initialised itself. Instead of the usual
/// snippet in index.html (which would load before any consent and needs the
/// key in the repo), this does the snippet's job at runtime, after consent:
/// it queues `init(apiKey, options)` on a stub and loads posthog-js from the
/// EU assets host; posthog-js runs the queued init when it loads.
Future<void> loadPostHogJs({
  required String apiKey,
  required String host,
}) async {
  final existing = globalContext['posthog'];
  if (existing != null &&
      existing.isA<JSObject>() &&
      (existing as JSObject)['__loaded'].dartify() == true) {
    return;
  }
  final options = <String, Object?>{
    'api_host': host,
    'person_profiles': 'identified_only',
    'autocapture': false,
    'rageclick': false,
    'capture_pageview': false,
    'capture_pageleave': false,
    'capture_dead_clicks': false,
    'disable_session_recording': true,
    'disable_surveys': true,
    'advanced_disable_feature_flags': true,
  };
  final stub = <Object?>[].jsify()! as JSObject;
  stub['_i'] = [
    [apiKey, options],
  ].jsify();
  stub['people'] = <Object?>[].jsify();
  stub['__SV'] = 1.toJS;
  globalContext['posthog'] = stub;

  final loaded = Completer<void>();
  final script = web.HTMLScriptElement()
    ..src =
        '${host.replaceFirst('.i.posthog.com', '-assets.i.posthog.com')}'
        '/static/array.js'
    ..async = true
    ..crossOrigin = 'anonymous';
  script.onload = ((web.Event _) {
    if (!loaded.isCompleted) loaded.complete();
  }).toJS;
  script.onerror = ((web.Event _) {
    if (!loaded.isCompleted) {
      loaded.completeError(StateError('posthog-js could not be loaded'));
    }
  }).toJS;
  web.document.head!.append(script);
  await loaded.future.timeout(const Duration(seconds: 20));
}
