import 'package:flutter_test/flutter_test.dart';
import 'package:sakina_books_search/sakina_books_search.dart';

void main() {
  test('a page the edition numbers is cited as a page', () {
    expect(citedPage('1209'), '1209');
    expect(placeLabel('1209', 'باب زكاة الذهب والفضة'), 'صفحة 1209');
  });

  test('an edition with no page numbers is not cited as «صفحة 0»', () {
    // زاد المستقنع and عمدة الفقه arrive from the pack with page = 0 on
    // every passage: there is no page to print.
    expect(citedPage('0'), '');
    expect(citedPage('00'), '');
    expect(citedPage('٠'), '');
    expect(citedPage(''), '');
    expect(placeLabel('0', 'باب زكاة الذهب والفضة'), 'باب زكاة الذهب والفضة');
  });

  test('no page and no heading leaves the book name alone', () {
    expect(placeLabel('0', ''), '');
    expect(bookWithPlace('زاد المستقنع', '0', 'نص بلا عنوان'), 'زاد المستقنع');
  });

  test('the heading is the chapter the passage opens', () {
    expect(
      sectionHeading(
        '§ باب زكاة الذهب والفضة . ولا زكاة فيما دون المائتي درهم',
      ),
      'باب زكاة الذهب والفضة',
    );
    // The edition's own chapter number is not part of the name.
    expect(sectionHeading('§ 212- باب فضل قيام الليل .'), 'باب فضل قيام الليل');
    // A closed marker: the second § ends the heading.
    expect(
      sectionHeading('§ 40- باب بر الوالدين وصلة الأرحام § 41- باب صلة الرحم'),
      'باب بر الوالدين وصلة الأرحام',
    );
    expect(sectionHeading('نص عادي بلا عنوان'), '');
    // A passage that opens a chapter without the marker still names it.
    expect(
      sectionHeading('باب صيام التطوع  # أفضل الصيام صيام داود عليه السلام'),
      'باب صيام التطوع',
    );
  });

  test('something longer than a line is the passage, not a heading', () {
    final long = '§ ${'باب '}${'كلام طويل ' * 30}';
    expect(sectionHeading(long), '');
  });

  test('a quote verdict cites the heading when the edition has no page', () {
    expect(bookWithPlace('عمدة الفقه', '1644', 'نص'), 'عمدة الفقه ص1644');
    expect(
      bookWithPlace('عمدة الفقه', '0', '§ باب زكاة الأثمان . وهي نوعان'),
      'عمدة الفقه — باب زكاة الأثمان',
    );
  });
}
