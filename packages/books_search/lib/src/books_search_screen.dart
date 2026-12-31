import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'citation.dart';
import 'highlight.dart';
import 'models.dart';

/// What the tab and the screen are called. Not "اسأل" and not "افتني": the
/// screen finds passages, it does not answer.
const String kBooksSearchTitle = 'دوّر في الكتب';

/// The line under the title. It is there to stop a misunderstanding, not to
/// decorate: a passage about zakat is not a ruling on the reader's zakat.
const String kBooksSearchDisclaimer =
    'نتايج بحث في كتب التراث، مش فتوى. للأحكام الشرعية اسأل أهل العلم.';

/// Shown when the service answered and had nothing close.
const String kBooksSearchNothingClose = 'ملقيتش نص قريب';

/// The licence line, shown once at the bottom. The service sends its own
/// with every answer; this is the fallback for a build whose service does
/// not.
const String kBooksAttribution =
    'الكتب من مشروع OpenITI المفتوح (CC BY-NC-SA 4.0) · '
    'https://creativecommons.org/licenses/by-nc-sa/4.0/ · '
    'https://zenodo.org/records/18613982';

/// «دوّر في الكتب»: a question box, and five passages from digitised
/// heritage books, each with its book, author, page and source.
///
/// The screen keeps three states apart on purpose. An empty answer
/// ([kBooksSearchNothingClose]) means the words were not found; a failed
/// search says the connection or the service is the problem and never
/// suggests the book is silent on the question. Nothing is stored between
/// searches: no history, no cache, no last answer on the device.
class SakinaBooksSearchScreen extends StatefulWidget {
  const SakinaBooksSearchScreen({super.key, required this.onSearch});

  /// Runs one search. The app wires this to [BooksSearchClient.search], so
  /// the screen itself knows nothing about HTTP, and a test can answer with
  /// a fixture without a network.
  final Future<BookSearchOutcome> Function(String query) onSearch;

  @override
  State<SakinaBooksSearchScreen> createState() =>
      _SakinaBooksSearchScreenState();
}

class _SakinaBooksSearchScreenState extends State<SakinaBooksSearchScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  /// The last answer or failure. Null before the first search, which is a
  /// state of its own: the screen shows the box and nothing else.
  BookSearchOutcome? _outcome;
  bool _busy = false;

  /// Counts searches so an answer that arrives after a newer one (a slow
  /// first request, a quick second) cannot overwrite the screen.
  int _request = 0;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (_busy) return;
    final query = _controller.text.trim();
    if (query.isEmpty) {
      setState(
        () => _outcome = const BookSearchFailure(BookSearchProblem.emptyQuery),
      );
      return;
    }
    final request = ++_request;
    setState(() {
      _busy = true;
      _outcome = null;
    });
    _focus.unfocus();
    final outcome = await widget.onSearch(query);
    if (!mounted || request != _request) return;
    setState(() {
      _busy = false;
      _outcome = outcome;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final outcome = _outcome;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              SakinaSpacing.page,
              SakinaSpacing.lg,
              SakinaSpacing.page,
              SakinaSpacing.xl,
            ),
            children: [
              Text(kBooksSearchTitle, style: SakinaType.title),
              const SizedBox(height: SakinaSpacing.sm),
              Text(
                kBooksSearchDisclaimer,
                style: SakinaType.caption.copyWith(color: palette.muted),
              ),
              const SizedBox(height: SakinaSpacing.md),
              TextField(
                controller: _controller,
                focusNode: _focus,
                textInputAction: TextInputAction.search,
                textDirection: TextDirection.rtl,
                minLines: 1,
                maxLines: 3,
                onSubmitted: (_) => _run(),
                decoration: InputDecoration(
                  hintText: 'اكتب سؤالك بكلماتك…',
                  filled: true,
                  fillColor: palette.card,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(SakinaRadius.md),
                    borderSide: BorderSide(color: palette.line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(SakinaRadius.md),
                    borderSide: BorderSide(color: palette.line),
                  ),
                ),
              ),
              const SizedBox(height: SakinaSpacing.sm),
              FilledButton(
                onPressed: _busy ? null : _run,
                child: const Text('دوّر'),
              ),
              const SizedBox(height: SakinaSpacing.md),
              if (_busy) const _Searching(),
              if (!_busy && outcome != null) ...[
                switch (outcome) {
                  BookSearchSuccess(:final answer) => _AnswerView(
                    answer: answer,
                  ),
                  BookSearchFailure(:final problem) => _ProblemView(
                    problem: problem,
                    onRetry: _run,
                  ),
                },
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Searching extends StatelessWidget {
  const _Searching();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const LinearProgressIndicator(minHeight: 3),
        const SizedBox(height: SakinaSpacing.sm),
        Text(
          'بندوّر في الكتب…',
          style: SakinaType.caption.copyWith(color: palette.muted),
        ),
      ],
    );
  }
}

/// One answer: the passages, or the honest "nothing close".
class _AnswerView extends StatelessWidget {
  const _AnswerView({required this.answer});

  final BookSearchAnswer answer;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final attribution = answer.attribution.trim().isEmpty
        ? kBooksAttribution
        : answer.attribution.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (answer.isEmpty) ...[
          Text(kBooksSearchNothingClose, style: SakinaType.section),
          const SizedBox(height: SakinaSpacing.xs),
          Text(
            'جرّب كلمات تانية، أو كلمة واحدة من الموضوع.',
            style: SakinaType.caption.copyWith(color: palette.muted),
          ),
          if (answer.notice.trim().isNotEmpty) ...[
            const SizedBox(height: SakinaSpacing.sm),
            Text(
              answer.notice.trim(),
              style: SakinaType.caption.copyWith(color: palette.muted),
            ),
          ],
        ] else ...[
          const SectionTitle('النتايج'),
          for (final hit in answer.results)
            Padding(
              padding: const EdgeInsets.only(bottom: SakinaSpacing.sm),
              child: _HitCard(hit: hit),
            ),
        ],
        const SizedBox(height: SakinaSpacing.md),
        Text(
          attribution,
          style: SakinaType.caption.copyWith(color: palette.muted),
        ),
      ],
    );
  }
}

class _HitCard extends StatelessWidget {
  const _HitCard({required this.hit});

  final BookHit hit;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final category = hit.category.trim();
    return SakinaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  hit.book,
                  style: SakinaType.section.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (category.isNotEmpty) ...[
                const SizedBox(width: SakinaSpacing.sm),
                Text(
                  category,
                  style: SakinaType.caption.copyWith(color: palette.green),
                ),
              ],
            ],
          ),
          const SizedBox(height: SakinaSpacing.xs),
          Text(
            [
              if (hit.author.trim().isNotEmpty) hit.author.trim(),
              // An edition with no page numbers is cited by its chapter
              // heading; «صفحة 0» would be a broken citation.
              if (placeLabel(hit.page, hit.section).isNotEmpty)
                placeLabel(hit.page, hit.section),
            ].join(' · '),
            style: SakinaType.caption.copyWith(color: palette.muted),
          ),
          const SizedBox(height: SakinaSpacing.sm),
          // The passage as the edition has it, with the matched words
          // marked. Nothing here is rewritten.
          Text.rich(
            TextSpan(
              children: highlightedSpans(
                hit.snippet,
                hit.matchedTerms,
                style: SakinaType.body.copyWith(color: palette.ink),
                highlight: SakinaType.body.copyWith(
                  color: palette.deepGreen,
                  fontWeight: FontWeight.w800,
                  backgroundColor: palette.mintSurface,
                ),
              ),
            ),
          ),
          if (hit.sourceNote.trim().isNotEmpty) ...[
            const SizedBox(height: SakinaSpacing.sm),
            Text(
              hit.sourceNote.trim(),
              style: SakinaType.caption.copyWith(color: palette.muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// A search that did not happen or did not finish. The message says which,
/// and never "مفيش نتايج".
class _ProblemView extends StatelessWidget {
  const _ProblemView({required this.problem, required this.onRetry});

  final BookSearchProblem problem;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SakinaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(problem.messageAr, style: SakinaType.body),
          if (problem.retryable) ...[
            const SizedBox(height: SakinaSpacing.sm),
            OutlinedButton(
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(
                foregroundColor: palette.deepGreen,
                side: BorderSide(color: palette.line),
                minimumSize: const Size.fromHeight(SakinaSpacing.minTouch),
              ),
              child: const Text('حاول تاني'),
            ),
          ],
        ],
      ),
    );
  }
}
