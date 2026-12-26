import 'package:flutter/material.dart';

import '../data/controller.dart';
import '../data/language.dart';
import '../data/tour.dart';
import 'home.dart';
import 'motion.dart';
import 'notice.dart';
import 'scope.dart';
import 'widgets.dart';
import 'win.dart';

/// How far along someone is, as dots.
class StepDots extends StatelessWidget {
  const StepDots(this.step, {super.key, this.of = 3});

  /// From 1.
  final int step;
  final int of;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return Semantics(
      label: tr('Step {step} of {of}', {'step': step, 'of': of}),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          for (var i = 1; i <= of; i++)
            Container(
              width: i == step ? 24 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i <= step ? p.link : p.quiet.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}

/// Fills the screen when there is room, and scrolls when there is not.
class Roomy extends StatelessWidget {
  const Roomy({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverFillRemaining(
        hasScrollBody: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ],
  );
}

/// The app is set up. From here to the first spend, or straight in.
class ReadyScreen extends StatelessWidget {
  const ReadyScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final data = scope.data;
    return Roomy(
      children: [
        Expanded(
          child: Win(
            tr('You’re all set! 🎉'),
            data.shared
                ? tr(
                    'Your family budget is ready. Let’s write down your first spend together. It takes a few seconds.',
                  )
                : tr(
                    'Your budget is ready. Let’s write down your first spend together. It takes a few seconds.',
                  ),
            // A panel, such as the one with the recovery code, may still be
            // over it.
            wait: !(ModalRoute.isCurrentOf(context) ?? true),
          ),
        ),
        const SizedBox(height: 24),
        BigButton(
          tr('Add my first spend'),
          colour: p.mine,
          ink: p.onMine,
          onTap: () {
            // The guide is in the chat.
            data.startTour();
          },
        ),
        const SizedBox(height: 4),
        Center(
          child: LinkButton(
            tr('Skip, I’ll look around myself'),
            onTap: data.endTour,
          ),
        ),
      ],
    );
  }
}

/// Opens the guide again, with pretend money.
void showAround(BuildContext context) {
  final scope = Scope.of(context);
  scope.notice.clear();
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _Practice(scope.data),
    ),
  );
}

class _Practice extends StatefulWidget {
  const _Practice(this.real);
  final Controller real;
  @override
  State<_Practice> createState() => _PracticeState();
}

class _PracticeState extends State<_Practice> {
  late final _data = widget.real.practice();
  final _notice = Notice();
  final _draft = TextEditingController();
  final _pages = GlobalKey<NavigatorState>();

  @override
  void dispose() {
    _draft.dispose();
    _notice.dispose();
    _data.dispose();
    super.dispose();
  }

  void _leave() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final real = Scope.of(context);
    // Its panels open inside it, so that they use the pretend money too.
    return NavigatorPopHandler(
      onPopWithResult: (_) => _pages.currentState!.maybePop(),
      child: ListenableBuilder(
        listenable: Listenable.merge([_data, _notice]),
        builder: (context, page) => Scope(
          data: _data,
          palette: real.palette,
          dark: real.dark,
          notice: _notice,
          files: real.files,
          openLink: real.openLink,
          leavePractice: _leave,
          child: page!,
        ),
        child: Navigator(
          key: _pages,
          onGenerateRoute: (_) =>
              MaterialPageRoute<void>(builder: (_) => _PracticePage(_draft)),
        ),
      ),
    );
  }
}

class _PracticePage extends StatelessWidget {
  const _PracticePage(this.draft);
  final TextEditingController draft;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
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
                    padding: const EdgeInsets.fromLTRB(22, 8, 10, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(tr('Just practice'), style: big(22)),
                              Quiet(tr('Pretend money. Nothing is saved.')),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: tr('Close'),
                          onPressed: scope.leavePractice,
                          icon: Icon(Icons.close_rounded, color: p.ink),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: HomeScreen(
                      draft: draft,
                      onHistory: () {},
                      onCategory: (_, _, _) {},
                      onIdea: (_) {},
                      // The rest of the app is not in here.
                      onPlace: null,
                    ),
                  ),
                  const NoticeBar(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What the guide says at the end of the talk in the chat, with a way out.
class TourView extends StatelessWidget {
  const TourView(this.step, {super.key, required this.onTry});
  final TourStep step;

  /// Sends the example. Only with pretend money, so that nobody's own records
  /// begin with a made-up one.
  final ValueChanged<String> onTry;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final data = scope.data;
    final practice = scope.leavePractice;
    void end() => practice == null ? data.endTour() : practice();
    Widget button(String text, VoidCallback onTap) => Align(
      alignment: Alignment.centerLeft,
      child: Tap(
        onTap: onTap,
        colour: p.mine,
        ink: p.onMine,
        radius: 22,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(
          text,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
    final example = tr('Lunch 18');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          ...switch (step) {
            TourStep.spend => [
              Rise(
                child: Bubble(
                  mine: false,
                  text: tr(
                    'Hi! Tell me what you spend, like texting a friend.',
                  ),
                ),
              ),
              Rise(
                delay: const Duration(milliseconds: 500),
                child: Bubble(
                  mine: false,
                  text: practice != null
                      ? tr('Try it. What it was, then the price.')
                      : tr(
                          'What was your last one? Type what it was, then the price, like “Lunch 18”.',
                        ),
                ),
              ),
              if (practice != null)
                button(
                  tr('Send “{text}”', {'text': example}),
                  () => onTry(example),
                ),
            ],
            TourStep.budget => const <Widget>[],
            TourStep.end => [
              Rise(
                child: Bubble(
                  mine: false,
                  text: data.book.planned.isEmpty
                      ? tr(
                          'That’s all there is to it! Set a budget whenever you like, and I’ll tell you what’s left.',
                        )
                      : tr(
                          'That’s all there is to it! Every time you spend, I’ll tell you what’s left.',
                        ),
                ),
              ),
              button(practice == null ? tr('Got it') : tr('Done'), end),
            ],
          },
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Row(
              children: [
                StepDots(step.index + 1),
                const Spacer(),
                if (step != TourStep.end)
                  LinkButton(tr('Skip'), onTap: end)
                else
                  const SizedBox(height: 44),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
