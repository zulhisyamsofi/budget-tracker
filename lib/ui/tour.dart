import 'package:flutter/material.dart';

import '../data/controller.dart';
import '../data/language.dart';
import '../data/tour.dart';
import 'aim.dart';
import 'app.dart';
import 'home.dart';
import 'scope.dart';
import 'spend_sheet.dart';
import 'spotlight.dart';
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

/// The app is set up. From here to the walkthrough, or straight in.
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
                    'Your family budget is ready. Want a quick look at every button first?',
                  )
                : tr(
                    'Your budget is ready. Want a quick look at every button first?',
                  ),
            // A panel, such as the one with the recovery code, may still be
            // over it.
            wait: !(ModalRoute.isCurrentOf(context) ?? true),
          ),
        ),
        const SizedBox(height: 24),
        BigButton(
          tr('Show me around'),
          colour: p.mine,
          ink: p.onMine,
          onTap: () => showAround(context),
        ),
        const SizedBox(height: 4),
        Center(
          child: LinkButton(
            tr('Skip, I’ll look around myself'),
            onTap: data.skipTour,
          ),
        ),
      ],
    );
  }
}

/// Walks through the whole app, with pretend money.
void showAround(BuildContext context) {
  final scope = Scope.of(context);
  scope.notice.clear();
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _Walk(scope.data),
    ),
  );
}

class _Walk extends StatefulWidget {
  const _Walk(this.real);
  final Controller real;
  @override
  State<_Walk> createState() => _WalkState();
}

class _WalkState extends State<_Walk> {
  late final _data = widget.real.practice();
  final _notice = Notice();
  final _pointer = Pointer();
  final _pages = GlobalKey<NavigatorState>();
  late final _steps = walkSteps(
    family: widget.real.family.available && !widget.real.familySpace,
  );

  /// Beyond the last step is the end.
  var _at = 0;

  /// The last way it went, to pass a place that is not there.
  var _way = 1;

  /// Asking what to skip.
  var _skipping = false;

  /// The examples that are in the chat already.
  final _sent = <String>{};
  Panel? _panel;

  /// The first time, right after setting up.
  late final bool _first = widget.real.tour == Tour.ready;

  WalkStep? get _step => _at < _steps.length ? _steps[_at] : null;

  @override
  void dispose() {
    _notice.dispose();
    _data.dispose();
    super.dispose();
  }

  void _leave() {
    Navigator.of(context).pop();
    if (_first) widget.real.endTour();
  }

  void _go(int to) {
    if (to < 0) return;
    final before = _step;
    setState(() {
      _way = to < _at ? -1 : 1;
      _at = to;
      _skipping = false;
    });
    final now = _step;
    if (now?.panel != _panel) {
      if (_panel != null) _pages.currentState!.popUntil((r) => r.isFirst);
      _panel = now?.panel;
      final inside = _pages.currentState!.overlay!.context;
      switch (_panel) {
        case Panel.spend:
          openSheet<void>(inside, SpendSheet(edit: _data.book.entries.last));
        case Panel.categories:
          openSheet<void>(inside, const EveryBudgetSheet());
        case null:
      }
    }
    final part = now?.part ?? Part.chat;
    if (part != (before?.part ?? Part.chat)) {
      _pointer.go!(switch (part) {
        Part.chat => Tabs.home,
        Part.wallets => Tabs.wallets,
        Part.owed => Tabs.owed,
        Part.savings => Tabs.savings,
        Part.settings => Tabs.settings,
      });
    }
  }

  void _next() {
    final step = _step;
    if (step == null) return _leave();
    if (step.send case final text? when _sent.add(text)) _pointer.send!(text);
    _go(_at + 1);
  }

  void _back() {
    if (_skipping) return setState(() => _skipping = false);
    if (_at == 0) return setState(() => _skipping = true);
    _go(_at - 1);
  }

  @override
  Widget build(BuildContext context) {
    final real = Scope.of(context);
    final step = _step;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: Stack(
        children: [
          // It is only looked at. The card says what there is to know.
          ExcludeSemantics(
            child: ExcludeFocus(
              child: Pointing(
                _pointer,
                child: ListenableBuilder(
                  listenable: Listenable.merge([_data, _notice]),
                  builder: (context, page) => Scope(
                    data: _data,
                    palette: real.palette,
                    dark: real.dark,
                    notice: _notice,
                    files: real.files,
                    openLink: real.openLink,
                    walk: (family: widget.real.family.available),
                    child: page!,
                  ),
                  child: Navigator(
                    key: _pages,
                    onGenerateRoute: (_) => MaterialPageRoute<void>(
                      builder: (_) => const AppPage(child: Shell()),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: Spotlight(
                pointer: _pointer,
                step: (_at, _skipping),
                aim: _skipping ? null : step?.aim,
                onTap: _next,
                onMissing: () => _go(_at + _way),
                card: _skipping ? _skipCard() : _card(step),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(WalkStep? step) {
    if (step == null) {
      return WalkCard(
        title: tr('That’s everything!'),
        text: _first
            ? tr('Now it’s your turn. What was the last thing you bought?')
            : tr('Your own records are just as you left them.'),
        button: _first ? tr('Let’s go') : tr('Done'),
        onNext: _next,
        onBack: _back,
      );
    }
    final part = [
      for (final s in _steps)
        if (s.part == step.part) s,
    ];
    final send = step.send;
    return WalkCard(
      part: step.part,
      step: part.indexOf(step) + 1,
      of: part.length,
      title: step.title,
      text: step.text,
      button: send != null && !_sent.contains(send)
          ? tr('Send “{text}”', {'text': send})
          : step.button ?? tr('Next'),
      onNext: _next,
      onBack: _at == 0 ? null : _back,
      onSkip: () => setState(() => _skipping = true),
    );
  }

  /// Skips a page or everything, and says how to see it again.
  Widget _skipCard() {
    final part = _step!.part;
    final next = _steps.indexWhere((s) => s.part.index > part.index);
    return WalkCard(
      title: tr('Skip the rest?'),
      text: tr(
        'You can play this again any time. It’s in Settings, under “Show me around”.',
      ),
      button: tr('Skip everything'),
      onNext: _leave,
      more: [
        if (next >= 0)
          (
            text: tr('Go on with {name}', {'name': _steps[next].part.title}),
            onTap: () => _go(next),
          ),
        (
          text: tr('Keep going'),
          onTap: () => setState(() => _skipping = false),
        ),
      ],
    );
  }
}

/// Over the real app, once the walkthrough was skipped: where it is.
class TourHint extends StatelessWidget {
  const TourHint(this.pointer, {super.key});
  final Pointer pointer;
  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context).data;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) data.endTour();
      },
      child: Spotlight(
        pointer: pointer,
        step: 'hint',
        aim: Aim.settings,
        onTap: data.endTour,
        onMissing: data.endTour,
        card: WalkCard(
          title: tr('Whenever you want it'),
          text: tr(
            'You can play the walkthrough any time. It’s in Settings, under “Show me around”. Or just type that in Chat.',
          ),
          button: tr('Got it'),
          onNext: data.endTour,
        ),
      ),
    );
  }
}

/// What is said about the lit place, and the ways on.
class WalkCard extends StatelessWidget {
  const WalkCard({
    super.key,
    this.part,
    this.step = 0,
    this.of = 0,
    required this.title,
    required this.text,
    required this.button,
    required this.onNext,
    this.onBack,
    this.onSkip,
    this.more = const [],
  });

  /// The page, and how far along on it. Null when it is no step.
  final Part? part;
  final int step, of;
  final String title, text, button;
  final VoidCallback onNext;
  final VoidCallback? onBack, onSkip;
  final List<({String text, VoidCallback onTap})> more;

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    final part = this.part;
    // A short screen has no room for a row of its own under the button, nor
    // for very large words beside what they point at.
    final short = MediaQuery.sizeOf(context).height < 640;
    final links = [
      if (onBack case final back?) LinkButton(tr('Back'), onTap: back),
      if (onSkip case final skip?) LinkButton(tr('Skip'), onTap: skip),
    ];
    final where = part == null
        ? null
        : Quiet(
            short
                ? '$step/$of'
                : tr('{name}, {step} of {of}', {
                    'name': part.title,
                    'step': step,
                    'of': of,
                  }),
            size: 14,
          );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: short ? 1.15 : double.infinity,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        child: Material(
          color: p.back,
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          child: DefaultTextStyle.merge(
            style: TextStyle(fontSize: 16, color: p.ink),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                short && where != null ? 6 : 16,
                20,
                short ? 6 : 10,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (short && where != null)
                    Row(
                      spacing: 20,
                      children: [
                        Expanded(child: where),
                        ...links,
                      ],
                    ),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Semantics(
                        liveRegion: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 6,
                          children: [
                            if (!short) ?where,
                            Text(title, style: big(24)),
                            Text(
                              text,
                              style: const TextStyle(
                                fontSize: 16,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  BigButton(
                    button,
                    colour: p.mine,
                    ink: p.onMine,
                    onTap: onNext,
                  ),
                  for (final m in more)
                    Center(child: LinkButton(m.text, onTap: m.onTap)),
                  if (links.isNotEmpty && !(short && where != null))
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (onBack == null) const SizedBox.shrink(),
                        ...links,
                      ],
                    )
                  else
                    SizedBox(height: short ? 6 : 10),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
