import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// The developer's support address, and the only contact route the app
/// offers. No phone number: this is the address the developer chose.
const kSupportEmail = 'sakina.app.su@gmail.com';

/// Where to get the app. A permanent page, not a version's APK: it reads
/// the release manifest when it opens, so a link sent today still points at
/// the newest build next month.
const kDownloadUrl = 'https://darkstore-eg.github.io/sakinah/download/';

/// The share message: what the app is, and where to get it.
const kShareText =
    '$kAppNameAr — مصحف ومواقيت صلاة وأذكار. نزّلها من هنا:\n$kDownloadUrl';

/// Opening things outside the app: the mail composer and the share sheet.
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

  Future<bool> _launch(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }
}
