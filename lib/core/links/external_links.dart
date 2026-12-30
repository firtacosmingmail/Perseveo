import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// The public website pages the app links to.
abstract final class PerseveoLinks {
  static final privacyPolicy = Uri.parse('https://perseveo.csmf.ro/privacy');
  static final terms = Uri.parse('https://perseveo.csmf.ro/terms');
  static final deleteAccount = Uri.parse(
    'https://perseveo.csmf.ro/delete-account',
  );
}

/// Opens [uri] outside the app (browser); resolves to false when it could
/// not be opened.
typedef ExternalLinkOpener = Future<bool> Function(Uri uri);

Future<bool> _launch(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Object {
    return false;
  }
}

/// Overridden in tests with a fake that records the opened links.
final externalLinkOpenerProvider = Provider<ExternalLinkOpener>(
  (ref) => _launch,
);
