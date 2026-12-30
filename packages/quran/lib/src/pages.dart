/// Where the mushaf page images come from.
///
/// The section ships pre-rendered images, not a PDF: a 604-page vector PDF
/// is ~208 MB and a PDF renderer would put a native dependency in the app,
/// while the same pages as 1-bit PNGs are ~29 MB and decode with the engine
/// that is already there. See the package README for the numbers.
abstract class MushafPageSource {
  const MushafPageSource();

  /// Pages in the mushaf, 1-based.
  int get pageCount;

  /// The asset key of page [page] (1-based).
  String assetFor(int page);
}

/// The pages bundled with this package, at `assets/pages/001.png` …
class AssetMushafPages extends MushafPageSource {
  const AssetMushafPages();

  @override
  int get pageCount => 604;

  @override
  String assetFor(int page) =>
      'packages/sakina_quran/assets/pages/${page.toString().padLeft(3, '0')}.png';
}

/// Pixel size of one rendered page: the crop box is 335.9 x 485.8 pt of the
/// original 135 x 193 mm page.
const int mushafPageWidthPx = 1440;
const int mushafPageHeightPx = 2083;

/// Aspect ratio of one rendered page.
const double mushafPageAspect = mushafPageWidthPx / mushafPageHeightPx;
