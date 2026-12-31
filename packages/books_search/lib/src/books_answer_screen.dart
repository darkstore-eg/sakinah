import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';

import 'answer_models.dart';
import 'citation.dart';
import 'books_ask.dart';
import 'models.dart';

/// The line under the title, on every state of the screen.
const String kAnswerDisclaimer =
    'ده بحث في كتب، مش فتوى. للأحكام الشرعية اسأل أهل العلم.';

/// «دوّر في الكتب»: a question, and an answer written from the passages the
/// books actually contain, with the books named under it.
///
/// The screen keeps three outcomes apart on purpose. "مالقيتش نص في الكتب"
/// means the books at hand had nothing close; "الأحكام الشرعية اسأل أهلها"
/// means the question asked for a personal ruling and this is not the place
/// for one; a connection or service failure says so and never suggests the
/// books were silent. Nothing is stored between questions.
class SakinaBooksAnswerScreen extends StatefulWidget {
  const SakinaBooksAnswerScreen({
    super.key,
    required this.onAsk,
    this.onVerifyQuote,
  });

  /// Opens «مدقق الاقتباس»: paste a text, see where it is in the sources.
  /// Null in a build without the verifier, and then no button is drawn.
  final void Function()? onVerifyQuote;

  /// Runs one question: the local search, then the answer service. A test
  /// answers with a fixture and no network.
  final Future<BooksAskOutcome> Function(String question) onAsk;

  @override
  State<SakinaBooksAnswerScreen> createState() =>
      _SakinaBooksAnswerScreenState();
}

class _SakinaBooksAnswerScreenState extends State<SakinaBooksAnswerScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  BooksAskOutcome? _outcome;
  bool _busy = false;
  int _request = 0;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (_busy) return;
    final question = _controller.text.trim();
    if (question.isEmpty) {
      setState(() {
        _outcome = const BooksAskOutcome(
          result: AnswerResult.error('اكتب سؤالك الأول، وبعدها دوّر.'),
        );
      });
      return;
    }
    final request = ++_request;
    setState(() {
      _busy = true;
      _outcome = null;
    });
    _focus.unfocus();
    final outcome = await widget.onAsk(question);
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
              Text(kBooksTabLabel, style: SakinaType.title),
              const SizedBox(height: SakinaSpacing.sm),
              Text(
                kAnswerDisclaimer,
                style: SakinaType.caption.copyWith(color: palette.muted),
              ),
              if (widget.onVerifyQuote != null) ...[
                const SizedBox(height: SakinaSpacing.sm),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    onPressed: widget.onVerifyQuote,
                    icon: const Icon(Icons.fact_check_outlined),
                    label: const Text('تحقق من اقتباس'),
                  ),
                ),
              ],
              const SizedBox(height: SakinaSpacing.md),
              TextField(
                controller: _controller,
                focusNode: _focus,
                textDirection: TextDirection.rtl,
                textInputAction: TextInputAction.search,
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
              if (_busy) ...[
                const LinearProgressIndicator(minHeight: 3),
                const SizedBox(height: SakinaSpacing.sm),
                Text(
                  'بندوّر في الكتب…',
                  style: SakinaType.caption.copyWith(color: palette.muted),
                ),
              ],
              if (!_busy && outcome != null) _ResultView(outcome: outcome),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultView extends StatelessWidget {
  const _ResultView({required this.outcome});

  final BooksAskOutcome outcome;

  AnswerResult get result => outcome.result;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disclaimer = result.disclaimer.trim().isEmpty
        ? kAnswerDisclaimer
        : result.disclaimer.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        switch (result.kind) {
          AnswerKind.answered => SakinaCard(
            child: Text(
              result.answer,
              style: SakinaType.body.copyWith(color: palette.ink),
            ),
          ),
          AnswerKind.insufficient => _Note(
            icon: Icons.menu_book_outlined,
            text: result.message.trim().isEmpty
                ? 'مالقيتش نص في الكتب'
                : result.message.trim(),
          ),
          AnswerKind.personal => _Note(
            icon: Icons.support_agent_outlined,
            text: result.message.trim().isEmpty
                ? 'الأحكام الشرعية اسأل أهلها: دار الإفتاء المصرية 107.'
                : result.message.trim(),
          ),
          AnswerKind.error => _Note(
            icon: Icons.wifi_off_outlined,
            text: result.message.trim().isEmpty
                ? 'الخدمة مش متاحة دلوقتي، جرّب تاني'
                : result.message.trim(),
          ),
        },
        if (outcome.answerUnavailable && outcome.passages.isNotEmpty) ...[
          const SizedBox(height: SakinaSpacing.md),
          const SectionTitle('مقاطع من الكتب'),
          Text(
            'الجواب محتاج نت. دي المقاطع اللي لقيناها في كتبك.',
            style: SakinaType.caption.copyWith(color: palette.muted),
          ),
          const SizedBox(height: SakinaSpacing.sm),
          for (final hit in outcome.passages) _PassageCard(hit: hit),
        ],
        if (result.sources.isNotEmpty) ...[
          const SizedBox(height: SakinaSpacing.md),
          const SectionTitle('المصادر'),
          for (final source in result.sources)
            Padding(
              padding: const EdgeInsets.only(bottom: SakinaSpacing.xs),
              child: Text(
                [
                  source.book,
                  if (source.author.trim().isNotEmpty) source.author.trim(),
                  if (citedPage(source.page).isNotEmpty)
                    'صفحة ${citedPage(source.page)}',
                  if (source.categoryLabel.trim().isNotEmpty)
                    source.categoryLabel.trim(),
                ].join(' · '),
                style: SakinaType.caption.copyWith(color: palette.muted),
              ),
            ),
        ],
        const SizedBox(height: SakinaSpacing.md),
        Text(
          disclaimer,
          style: SakinaType.caption.copyWith(color: palette.muted),
        ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SakinaCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: palette.green, size: 20),
          const SizedBox(width: SakinaSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: SakinaType.body.copyWith(color: palette.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// One passage from the on-device index, shown when the answer could not be
/// fetched. The text is the book's, as the index has it.
class _PassageCard extends StatelessWidget {
  const _PassageCard({required this.hit});

  final BookHit hit;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: SakinaSpacing.sm),
      child: SakinaCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              hit.book,
              style: SakinaType.section.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: SakinaSpacing.xs),
            Text(
              [
                if (hit.author.trim().isNotEmpty) hit.author.trim(),
                if (placeLabel(hit.page, hit.section).isNotEmpty)
                  placeLabel(hit.page, hit.section),
                if (hit.category.trim().isNotEmpty) hit.category.trim(),
              ].join(' · '),
              style: SakinaType.caption.copyWith(color: palette.muted),
            ),
            const SizedBox(height: SakinaSpacing.sm),
            Text(
              hit.snippet,
              style: SakinaType.body.copyWith(color: palette.ink),
            ),
          ],
        ),
      ),
    );
  }
}
