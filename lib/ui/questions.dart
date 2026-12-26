import 'package:flutter/material.dart';

import '../data/guide.dart';
import '../data/language.dart';
import 'motion.dart';
import 'scope.dart';
import 'widgets.dart';

/// Opens every question with its answer. Gives back where to go next, when an
/// answer leads somewhere.
Future<Spot?> openQuestions(BuildContext context) {
  Scope.of(context).notice.clear();
  FocusManager.instance.primaryFocus?.unfocus();
  return Navigator.of(
    context,
  ).push<Spot>(MaterialPageRoute(builder: (_) => const QuestionsScreen()));
}

/// What people ask about the app, by topic. A tap on one opens its answer.
class QuestionsScreen extends StatefulWidget {
  const QuestionsScreen({super.key});
  @override
  State<QuestionsScreen> createState() => _QuestionsScreenState();
}

class _QuestionsScreenState extends State<QuestionsScreen> {
  final _search = TextEditingController();
  Guide? _open;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final family = scope.data.family;
    final searching = _search.text.trim().isNotEmpty;
    final found = searching
        ? findGuides(_search.text, inFamily: family.inside)
        : const <Guide>{};

    Widget question(Guide g) => Padding(
      key: ValueKey(g),
      padding: const EdgeInsets.only(bottom: 8),
      child: _Question(
        g,
        open: _open == g,
        onTap: () => setState(() => _open = _open == g ? null : g),
        onGo: switch (g.go) {
          null => null,
          Spot.family when !family.available => null,
          final to => () => Navigator.pop(context, to),
        },
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: DefaultTextStyle.merge(
              style: TextStyle(fontSize: 16, color: p.ink),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 10, 18, 0),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: tr('Back'),
                          onPressed: () => Navigator.pop(context),
                          icon: Icon(Icons.arrow_back_rounded, color: p.ink),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            tr('Questions and answers'),
                            style: big(24),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                    // Next to the field and not over it, as in the history.
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: p.card,
                        borderRadius: BorderRadius.circular(32),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Field(
                              tr('Search the questions'),
                              _search,
                              hint: tr('Search the questions'),
                              search: true,
                            ),
                          ),
                          SizedBox(
                            width: 60,
                            child: searching
                                ? IconButton(
                                    tooltip: tr('Clear'),
                                    onPressed: _search.clear,
                                    icon: Icon(
                                      Icons.close_rounded,
                                      color: p.ink,
                                    ),
                                  )
                                : Icon(Icons.search_rounded, color: p.quiet),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      key: ValueKey(searching),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
                      children: [
                        if (!searching) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Quiet(
                              scope.data.settings['layout'] == 'grid'
                                  ? tr(
                                      'To type something like “Lunch 18”, pick Chat in Settings, under Appearance.',
                                    )
                                  : tr(
                                      'You can also ask in the chat, in your own words.',
                                    ),
                            ),
                          ),
                          for (final topic in guideTopics) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
                              child: Semantics(
                                header: true,
                                child: Quiet(topic.title, size: 16),
                              ),
                            ),
                            ...topic.guides.map(question),
                          ],
                        ] else if (found.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 10,
                            ),
                            child: Quiet(
                              tr('Nothing found. Try a shorter word.'),
                              size: 17,
                            ),
                          )
                        else
                          ...found.map(question),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Question extends StatelessWidget {
  const _Question(
    this.guide, {
    required this.open,
    required this.onTap,
    this.onGo,
  });
  final Guide guide;
  final bool open;
  final VoidCallback onTap;

  /// Leads to the page it is about.
  final VoidCallback? onGo;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final time = isStill(context)
        ? Duration.zero
        : const Duration(milliseconds: 260);
    Widget size(Widget child) => isStill(context)
        ? child
        : AnimatedSize(
            duration: time,
            curve: Curves.easeInOutCubic,
            alignment: Alignment.topCenter,
            child: child,
          );
    return Material(
      color: scope.palette.card,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: size(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              expanded: open,
              child: Tap(
                onTap: onTap,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 56),
                  padding: const EdgeInsets.fromLTRB(20, 12, 14, 12),
                  child: Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: Text(
                          guide.question,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      AnimatedRotation(
                        turns: open ? 0.5 : 0,
                        duration: time,
                        child: const Icon(Icons.expand_more_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (open)
              Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, onGo == null ? 16 : 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      guide.answer(inFamily: scope.data.family.inside),
                      style: const TextStyle(fontSize: 16, height: 1.4),
                    ),
                    if (onGo case final go?)
                      Transform.translate(
                        offset: const Offset(-4, 0),
                        child: LinkButton(tr('Take me there'), onTap: go),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
