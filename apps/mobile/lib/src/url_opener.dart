import 'package:url_launcher/url_launcher.dart';

/// Opens a link in whatever app the device uses for it. Returns false when
/// nothing could be opened.
typedef UrlOpener = Future<bool> Function(Uri url);

/// Opens links through `url_launcher`, always in another app.
///
/// `LaunchMode.externalApplication` is the point: the studio's site and the
/// Facebook page open in the browser, not inside the app, and a link that
/// the phone cannot handle reports false instead of leaving a tap with no
/// answer. HTTPS only, because that is the only kind of link this app has.
final class PlatformUrlOpener {
  const PlatformUrlOpener();

  Future<bool> call(Uri url) async {
    if (!url.isScheme('https')) return false;
    try {
      return await launchUrl(url, mode: LaunchMode.externalApplication);
    } on Object {
      // No browser, a platform without the plugin, a refused intent: the
      // row says the phone has nothing to open the link with.
      return false;
    }
  }
}
