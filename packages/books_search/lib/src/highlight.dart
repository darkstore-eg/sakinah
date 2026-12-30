import 'package:material_ui/material_ui.dart';

/// [text] with every occurrence of one of [terms] set in [highlight].
///
/// The snippet itself is never changed: only its style. Terms are escaped,
/// matched longest first (so a two-word term wins over its first word), and
/// compared case-insensitively so a Latin term still lands. A term that does
/// not occur leaves the text plain, which is what happens when the service
/// matched a stem the snippet does not spell out.
List<TextSpan> highlightedSpans(
  String text,
  List<String> terms, {
  required TextStyle style,
  required TextStyle highlight,
}) {
  final cleaned = <String>[
    for (final term in terms)
      if (term.trim().isNotEmpty) term.trim(),
  ]..sort((a, b) => b.length.compareTo(a.length));
  if (cleaned.isEmpty || text.isEmpty) {
    return <TextSpan>[TextSpan(text: text, style: style)];
  }
  final pattern = RegExp(
    cleaned.map(RegExp.escape).join('|'),
    caseSensitive: false,
  );
  final spans = <TextSpan>[];
  var cursor = 0;
  for (final match in pattern.allMatches(text)) {
    if (match.start > cursor) {
      spans.add(
        TextSpan(text: text.substring(cursor, match.start), style: style),
      );
    }
    spans.add(
      TextSpan(text: text.substring(match.start, match.end), style: highlight),
    );
    cursor = match.end;
  }
  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor), style: style));
  }
  return spans;
}
