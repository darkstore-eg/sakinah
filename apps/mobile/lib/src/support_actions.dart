import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// The developer's support address, and the only contact route the app
/// offers. No phone number: this is the address the developer chose.
const kSupportEmail = 'sakina.app.su@gmail.com';

/// Where the app can be found once it is listed. Play opens this URL for
/// an installed app's listing; the same link is what the share sheet
/// sends.
const kPlayStoreUrl =
    'https://play.google.com/store/apps/details?id=com.sakina.sakina_mobile';

/// The share message: what the app is, and where to get it.
const kShareText =
    '$kAppNameAr — مواقيت الصلاة والقبلة والتقويم الهجري، مجاني بالكامل '
    'وبدون إعلانات.\n$kPlayStoreUrl';

/// Opening things outside the app: the mail composer, the share sheet,
/// the store listing.
///
/// Every method reports whether the phone had something to open the
/// request with, so the screen can say "مفيش تطبيق بريد" instead of
/// doing nothing when a tap lands.
class SupportActions {
  const SupportActions();

  Future<bool> email({String address = kSupportEmail}) async {
    final uri = Uri(
      scheme: 'mailto',
      path: address,
      query: 'subject=${Uri.encodeComponent(kAppNameAr)}',
    );
    return _launch(uri);
  }

  Future<bool> share({String text = kShareText}) async {
    try {
      final result = await SharePlus.instance.share(ShareParams(text: text));
      return result.status != ShareResultStatus.unavailable;
    } on Object {
      return false;
    }
  }

  Future<bool> rate({String url = kPlayStoreUrl}) => _launch(Uri.parse(url));

  Future<bool> _launch(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }
}
