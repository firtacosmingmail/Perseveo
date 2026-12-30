import '../../core/config/feature_flags.dart';

export '../../core/config/feature_flags.dart' show RemoteFlags;

/// The `feature-flags` Edge Function (contract: "Feature flags" in
/// `supabase/API.md`). Works signed in (tester check) and signed out.
abstract interface class FeatureFlagsApi {
  /// `GET /feature-flags?platform=&build=`: the evaluated remote flags of
  /// this [platform] (`ios` / `android`) and [build] number. Throws
  /// [ApiException] on failure (`isNetwork` when offline) and
  /// [FormatException] on a malformed answer.
  Future<RemoteFlags> fetch({required String platform, required int build});
}
