import 'authenticated_transport.dart';
import 'feature_flags_api.dart';

/// [FeatureFlagsApi] over HTTP (Edge Function `feature-flags`).
///
/// Sent with `allowAnonymous: true` like the `quotes` reads: signed out it
/// goes out with no `Authorization` header; signed in, an expired token is
/// refreshed and the request retried once by [AuthenticatedTransport].
class HttpFeatureFlagsApi implements FeatureFlagsApi {
  final AuthenticatedTransport transport;

  HttpFeatureFlagsApi(this.transport);

  @override
  Future<RemoteFlags> fetch({
    required String platform,
    required int build,
  }) async {
    final json = await transport.sendForObject(
      'GET',
      'feature-flags',
      query: {'platform': platform, 'build': '$build'},
      allowAnonymous: true,
    );
    return RemoteFlags.fromJson(json['flags']);
  }
}
