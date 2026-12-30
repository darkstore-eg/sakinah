import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Hands the hadith text to the platform share sheet.
///
/// Returns false when the sheet could not be shown (no share plugin on this
/// platform, or the plugin refused the text), so the caller can fall back to
/// the clipboard instead of failing silently.
Future<bool> shareHadithText(String text) async {
  if (text.trim().isEmpty) return false;
  try {
    await SharePlus.instance.share(
      ShareParams(text: text, subject: 'حديث من سَكينة'),
    );
    return true;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  } on ArgumentError {
    return false;
  } catch (_) {
    // Anything else the sheet threw still ends as "not shared" here.
    return false;
  }
}

/// Opens a source link in whatever the device uses for it.
///
/// HTTPS only, refused here before anything is handed to the platform.
/// Returns false when the device has nothing that can open the link, so the
/// caller can tell the user rather than crash.
Future<bool> openHadithSource(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.isScheme('https')) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  } catch (_) {
    // No launcher on this device, or the platform refused: the caller shows
    // the message instead of the app dying on a tap.
    return false;
  }
}
