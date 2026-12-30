import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/config/backend_config.dart';
import 'package:habit_quest/data/remote/api_exception.dart';
import 'package:habit_quest/data/remote/api_transport.dart';
import 'package:habit_quest/data/remote/authenticated_transport.dart';
import 'package:habit_quest/data/remote/feature_flags_api.dart';
import 'package:habit_quest/data/remote/http_feature_flags_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _config = BackendConfig(
  supabaseUrl: 'https://proj.supabase.co/',
  anonKey: 'anon-key',
);

class _Tokens implements AccessTokenProvider {
  String? token;
  _Tokens(this.token);

  @override
  Future<String?> accessToken() async => token;

  @override
  Future<String?> refreshAfterUnauthorized(String rejectedToken) async => null;
}

http.Response _json(Object? body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  late List<http.Request> requests;
  late http.Response Function(http.Request) answer;
  late _Tokens tokens;
  late HttpFeatureFlagsApi api;

  setUp(() {
    requests = [];
    answer = (_) => _json({
      'flags': {'paywall': true, 'rewardedAds': false},
    });
    tokens = _Tokens('access-1');
    api = HttpFeatureFlagsApi(
      AuthenticatedTransport(
        transport: ApiTransport(
          client: MockClient((r) async {
            requests.add(r);
            return answer(r);
          }),
          config: _config,
        ),
        tokens: tokens,
      ),
    );
  });

  test('GET /feature-flags?platform=&build= with the token', () async {
    final flags = await api.fetch(platform: 'ios', build: 8);
    expect(flags, const RemoteFlags(paywall: true));
    final r = requests.single;
    expect(r.method, 'GET');
    expect(r.url.path, '/functions/v1/feature-flags');
    expect(r.url.queryParameters, {'platform': 'ios', 'build': '8'});
    expect(r.headers['authorization'], 'Bearer access-1');
  });

  test('signed out: no Authorization header', () async {
    tokens.token = null;
    await api.fetch(platform: 'android', build: 3);
    expect(requests.single.headers.containsKey('authorization'), isFalse);
  });

  test('a stale 401 retries without a token (signed out by refresh)', () async {
    var n = 0;
    answer = (r) => n++ == 0
        ? _json({
            'error': {'code': 'unauthorized', 'message': 'expired'},
          }, 401)
        : _json({
            'flags': {'paywall': false, 'rewardedAds': false},
          });
    expect(await api.fetch(platform: 'ios', build: 1), RemoteFlags.off);
    expect(requests, hasLength(2));
    expect(requests.last.headers.containsKey('authorization'), isFalse);
  });

  test('unknown keys are ignored; non-booleans are malformed', () async {
    answer = (_) => _json({
      'flags': {'paywall': true, 'rewardedAds': true, 'somethingNew': 'x'},
    });
    expect(
      await api.fetch(platform: 'ios', build: 1),
      const RemoteFlags(paywall: true, rewardedAds: true),
    );
    answer = (_) => _json({
      'flags': {'paywall': 'yes'},
    });
    expect(api.fetch(platform: 'ios', build: 1), throwsFormatException);
    answer = (_) => _json({'nothing': true});
    expect(api.fetch(platform: 'ios', build: 1), throwsFormatException);
  });

  test('server errors throw ApiException', () async {
    answer = (_) => _json({
      'error': {'code': 'internal_error', 'message': 'x'},
    }, 500);
    expect(
      api.fetch(platform: 'ios', build: 1),
      throwsA(isA<ApiException>()),
    );
  });
}
