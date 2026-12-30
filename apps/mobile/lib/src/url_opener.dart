import 'package:flutter/services.dart';

/// Opens a link in whatever app the device uses for it. Returns false when
/// nothing could be opened.
typedef UrlOpener = Future<bool> Function(Uri url);

/// Opens links through the platform channel `MainActivity` installs.
///
/// HTTPS only, refused here and again on the Kotlin side. There is no
/// browser plugin in this app: the update screen needs one thing — hand a
/// download link to the system — and one channel does that without a
/// dependency that could drift.
final class PlatformUrlOpener {
  const PlatformUrlOpener();

  static const MethodChannel _channel = MethodChannel(
    'com.sakina.sakina_mobile/open_url',
  );

  Future<bool> call(Uri url) async {
    if (!url.isScheme('https')) return false;
    try {
      final opened = await _channel.invokeMethod<bool>('open', {
        'url': url.toString(),
      });
      return opened ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      // Not Android/iOS (tests, or a platform without the channel): the
      // link simply cannot be opened from here.
      return false;
    }
  }
}
