/// Where a passage sits in the edition it came from, as a screen shows it.
///
/// Some of the digitised editions carry no page numbers: every passage of
/// theirs arrives with `page` = `0`. «صفحة 0» is a broken citation, so the
/// chapter heading the passage itself carries (`§ باب كذا`) stands in for the
/// page, and a passage with no heading is cited by its book alone.
library;

/// The page as a citation can use it, or an empty string when this edition
/// has no page for the passage.
///
/// The numbered editions use `0` (sometimes `00`) for "no page here", and a
/// dash for the same thing. Neither is a page, so neither is printed.
String citedPage(String page) {
  final trimmed = page.trim();
  if (trimmed.isEmpty || trimmed == '-') return '';
  if (RegExp(r'^[0٠]+$').hasMatch(trimmed)) return '';
  return trimmed;
}

/// The chapter heading a passage carries, or an empty string.
///
/// The numbered editions open a chapter with `§ باب كذا` and sometimes close
/// the marker again (`§ 40- باب بر الوالدين وصلة الأرحام §`). Only the first
/// heading is used: that is the chapter the passage opens. Something longer
/// than a line is not a heading, it is the passage itself, so it is dropped
/// rather than printed as a caption.
String sectionHeading(String text) {
  final match = RegExp(r'§([^§\n]*)').firstMatch(text);
  // A passage that opens a chapter carries the heading without the marker;
  // the editions separate it from the body with `#`.
  final raw =
      match?.group(1) ??
      RegExp(r'^(?:باب|فصل|كتاب|مبحث)\s[^#\n]{0,120}')
          .firstMatch(text)
          ?.group(0);
  if (raw == null) return '';
  var heading = raw;
  // The heading is a prefix of the passage, not the whole of it: the editions
  // write `§ باب زكاة الذهب والفضة . ولا زكاة فيما دون المائتي درهم`, so the
  // name ends at the first full stop.
  heading = heading.split(RegExp(r'[.؟!]')).first.trim();
  // «212- باب فضل قيام الليل»: the number belongs to the edition's own
  // chapter count, not to the name of the chapter.
  heading = heading.replaceFirst(RegExp(r'^\d+\s*[-–]\s*'), '');
  heading = heading.replaceFirst(RegExp(r'\s*[.،]\s*$'), '');
  heading = heading.trim();
  if (heading.isEmpty || heading.length > 120) return '';
  return heading;
}

/// The line under a result: the page when the edition numbers one, the
/// chapter heading when it does not, and nothing when it has neither. The book
/// name above the line is the citation in that last case.
String placeLabel(String page, String section) {
  final cited = citedPage(page);
  if (cited.isNotEmpty) return 'صفحة $cited';
  return section.trim();
}

/// «الكتاب ص120» when the edition numbers a page, «الكتاب — باب كذا» when it
/// does not, and the book alone when there is no heading either.
String bookWithPlace(String book, String page, String text) {
  final cited = citedPage(page);
  if (cited.isNotEmpty) return '$book ص$cited';
  final heading = sectionHeading(text);
  return heading.isEmpty ? book : '$book — $heading';
}
