import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sakina_books_search/sakina_books_search.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'fixtures.dart';

BookSearchAnswer answerFrom(String body) => BookSearchAnswer.fromJson(
  const JsonDecoder().convert(body) as Map<String, Object?>,
)!;

Future<void> pumpScreen(
  WidgetTester tester,
  Future<BookSearchOutcome> Function(String query) onSearch,
) async {
  tester.view.physicalSize = const Size(1200, 2600);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: sakinaTheme(),
      home: SakinaBooksSearchScreen(onSearch: onSearch),
    ),
  );
}

/// The snippet is a rich text (it carries the highlight), so it is found by
/// its plain text rather than by `find.text`.
Finder richTextWith(String part) => find.byWidgetPredicate(
  (widget) => widget is RichText && widget.text.toPlainText().contains(part),
);

void main() {
  testWidgets('says what it is before anything is searched', (tester) async {
    await pumpScreen(
      tester,
      (query) async => const BookSearchFailure(BookSearchProblem.offline),
    );
    expect(find.text(kBooksSearchTitle), findsOneWidget);
    expect(find.text(kBooksSearchDisclaimer), findsOneWidget);
    // The line is the point: a passage is not a ruling.
    expect(
      find.textContaining('مش فتوى'),
      findsOneWidget,
      reason: 'the disclaimer must be on the screen before any result',
    );
    expect(find.text('دوّر'), findsOneWidget);
  });

  testWidgets('shows the five passages with book, author, page and source', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      (query) async => BookSearchSuccess(answerFrom(successBody)),
    );
    await tester.enterText(find.byType(TextField), 'زكاة الدهب');
    await tester.tap(find.text('دوّر'));
    await tester.pumpAndSettle();

    expect(find.text('الشرح الكبير'), findsOneWidget);
    expect(find.textContaining('أحمد الدردير'), findsOneWidget);
    expect(find.textContaining('صفحة 1209'), findsOneWidget);
    expect(find.textContaining('CC BY-NC-SA'), findsWidgets);
    expect(richTextWith('نص المقطع'), findsOneWidget);
    // The licence line comes from the answer itself when the service sends
    // one, and is shown once at the bottom.
    expect(
      find.text('الكتب من مشروع OpenITI المفتوح (CC BY-NC-SA 4.0)'),
      findsOneWidget,
    );
  });

  testWidgets('a book with no page numbers is cited by its chapter heading', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      (query) async => BookSearchSuccess(answerFrom(noPageBody)),
    );
    await tester.enterText(find.byType(TextField), 'زكاة الدهب');
    await tester.tap(find.text('دوّر'));
    await tester.pumpAndSettle();

    // The heading stands in for the page.
    expect(find.textContaining('باب زكاة الأثمان'), findsOneWidget);
    // And «صفحة 0» is never printed: that is the broken citation this covers.
    expect(find.textContaining('صفحة 0'), findsNothing);
    expect(find.textContaining('صفحة'), findsNothing);
    // A passage with no heading is cited by its book alone, so the second
    // result carries no place at all.
    expect(find.text('زاد المستقنع'), findsOneWidget);
  });

  testWidgets('an answer with no attribution falls back to the licence line', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      (query) async => BookSearchSuccess(
        BookSearchAnswer(
          query: query,
          results: answerFrom(successBody).results,
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'زكاة');
    await tester.tap(find.text('دوّر'));
    await tester.pumpAndSettle();
    expect(find.text(kBooksAttribution), findsOneWidget);
  });

  testWidgets('a loading state is visible while the search runs', (
    tester,
  ) async {
    final pending = Completer<BookSearchOutcome>();
    await pumpScreen(tester, (query) => pending.future);
    await tester.enterText(find.byType(TextField), 'زكاة');
    await tester.tap(find.text('دوّر'));
    await tester.pump();
    expect(find.text('بندوّر في الكتب…'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    pending.complete(BookSearchSuccess(answerFrom(emptyBody)));
    await tester.pumpAndSettle();
    expect(find.text('بندوّر في الكتب…'), findsNothing);
  });

  testWidgets('an empty answer says nothing close, never "no results"', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      (query) async => BookSearchSuccess(answerFrom(emptyBody)),
    );
    await tester.enterText(find.byType(TextField), 'حاجة ملهاش وجود');
    await tester.tap(find.text('دوّر'));
    await tester.pumpAndSettle();

    expect(find.text(kBooksSearchNothingClose), findsOneWidget);
    expect(find.textContaining('مفيش نتايج'), findsNothing);
    expect(find.textContaining('مفيش نتائج'), findsNothing);
  });

  testWidgets('no connection says it needs a connection, not "nothing found"', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      (query) async => const BookSearchFailure(BookSearchProblem.offline),
    );
    await tester.enterText(find.byType(TextField), 'زكاة');
    await tester.tap(find.text('دوّر'));
    await tester.pumpAndSettle();

    expect(find.text(BookSearchProblem.offline.messageAr), findsOneWidget);
    expect(find.text(kBooksSearchNothingClose), findsNothing);
    expect(find.text('حاول تاني'), findsOneWidget);
  });

  testWidgets('429 and 503 each say their own thing', (tester) async {
    for (final problem in <BookSearchProblem>[
      BookSearchProblem.tooManyRequests,
      BookSearchProblem.serviceUnavailable,
    ]) {
      await pumpScreen(tester, (query) async => BookSearchFailure(problem));
      await tester.enterText(find.byType(TextField), 'زكاة');
      await tester.tap(find.text('دوّر'));
      await tester.pumpAndSettle();
      expect(find.text(problem.messageAr), findsOneWidget);
      expect(find.text(kBooksSearchNothingClose), findsNothing);
    }
  });

  testWidgets('an empty box is not sent', (tester) async {
    var asked = 0;
    await pumpScreen(tester, (query) async {
      asked++;
      return BookSearchSuccess(answerFrom(emptyBody));
    });
    await tester.tap(find.text('دوّر'));
    await tester.pumpAndSettle();
    expect(asked, 0);
    expect(find.text(BookSearchProblem.emptyQuery.messageAr), findsOneWidget);
  });

  testWidgets('retry runs the same search again', (tester) async {
    var attempt = 0;
    await pumpScreen(tester, (query) async {
      attempt++;
      return attempt == 1
          ? const BookSearchFailure(BookSearchProblem.network)
          : BookSearchSuccess(answerFrom(successBody));
    });
    await tester.enterText(find.byType(TextField), 'زكاة');
    await tester.tap(find.text('دوّر'));
    await tester.pumpAndSettle();
    expect(find.text(BookSearchProblem.network.messageAr), findsOneWidget);

    await tester.tap(find.text('حاول تاني'));
    await tester.pumpAndSettle();
    expect(attempt, 2);
    expect(find.text('الشرح الكبير'), findsOneWidget);
  });
}
