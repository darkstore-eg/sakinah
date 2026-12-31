/// Where the mushaf page images come from.
///
/// The section ships pre-rendered images, not a PDF: a 604-page vector PDF
/// is ~208 MB and a PDF renderer would put a native dependency in the app,
/// while the same pages as 1-bit images decode with the engine that is
/// already there.
///
/// The pages are PNG in the repository. A release build may replace them
/// with lossless WebP first (`scripts/optimize_mushaf_pages.sh`, 33.6 MB →
/// 26.3 MB, same pixels page for page) and then build with
/// `--dart-define=SAKINA_MUSHAF_WEBP=true`, which is what
/// [defaultPageExtension] reads. A checkout that never ran the script keeps
/// the PNGs and needs no flag: the default is `.png`.
abstract class MushafPageSource {
  const MushafPageSource();

  /// Pages in the mushaf, 1-based.
  int get pageCount;

  /// The asset key of page [page] (1-based).
  String assetFor(int page);
}

/// The extension of the page files this build carries.
///
/// Read at compile time, so a build that never ran the conversion (and a
/// plain `flutter test`) reads `.png` and cannot ask for a file that is not
/// in the bundle. Set by the build: `--dart-define=SAKINA_MUSHAF_WEBP=true`.
const String defaultPageExtension = bool.fromEnvironment('SAKINA_MUSHAF_WEBP')
    ? '.webp'
    : '.png';

/// The pages bundled with this package, at `assets/pages/001.png` (or
/// `001.webp` in a build that converted them).
class AssetMushafPages extends MushafPageSource {
  const AssetMushafPages({this.extension = defaultPageExtension});

  /// The file extension of the pages, with its dot. Tests and callers that
  /// know which build they are in pass it; otherwise the build decides.
  final String extension;

  @override
  int get pageCount => 604;

  @override
  String assetFor(int page) =>
      'packages/sakina_quran/assets/pages/'
      '${page.toString().padLeft(3, '0')}$extension';
}

/// Pixel size of one rendered page: the crop box is 335.9 x 485.8 pt of the
/// original 135 x 193 mm page.
const int mushafPageWidthPx = 1440;
const int mushafPageHeightPx = 2083;

/// Aspect ratio of one rendered page.
const double mushafPageAspect = mushafPageWidthPx / mushafPageHeightPx;
