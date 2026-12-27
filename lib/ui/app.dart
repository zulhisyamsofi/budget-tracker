import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/language.dart';
import '../data/controller.dart';
import '../data/family/family.dart';
import '../data/family/service.dart';
import '../data/guide.dart';
import '../data/ideas.dart';
import '../data/models.dart';
import '../data/recap.dart';
import '../data/tips.dart';
import '../data/tour.dart';
import 'about.dart';
import 'aim.dart';
import 'auto_backup.dart';
import 'backup_files.dart';
import 'budget_sheets.dart';
import 'emoji_text.dart';
import 'family.dart';
import 'history.dart';
import 'home.dart';
import 'import.dart';
import 'iphone_field.dart';
import 'motion.dart';
import 'notice.dart';
import 'owed.dart';
import 'palette.dart';
import 'questions.dart';
import 'report_bug.dart';
import 'savings.dart';
import 'scope.dart';
import 'settings.dart';
import 'start.dart';
import 'tour.dart';
import 'wallets.dart';
import 'widgets.dart';

class BudgetApp extends StatefulWidget {
  const BudgetApp({
    super.key,
    required this.data,
    this.files = const BackupFiles(),
    this.openLink = _browser,
  });
  final Controller data;
  final BackupFiles files;
  final Future<bool> Function(Uri) openLink;

  static Future<bool> _browser(Uri link) =>
      launchUrl(link, mode: LaunchMode.externalApplication);
  @override
  State<BudgetApp> createState() => _BudgetAppState();
}

class _BudgetAppState extends State<BudgetApp> with WidgetsBindingObserver {
  final _notice = Notice();

  /// Shows where the walkthrough is, once it was skipped.
  final _pointer = Pointer();
  Timer? _timer, _midnight;
  var _ticks = 0;
  var _away = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.data.family.addListener(_watch);
    _watch();
    _waitForMidnight();
    widget.data.keepPlan();
    unawaited(widget.data.family.sync(people: true));
    unawaited(widget.data.backup.send());
    unawaited(widget.data.updates.check());
    unawaited(widget.data.usage.check());
  }

  /// Looks for family changes while the app is open, less often when the
  /// family isn't on screen.
  void _watch() {
    final family = widget.data.family;
    final needed =
        !_away && family.available && (family.inside || family.waiting);
    if (!needed) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(const Duration(seconds: 15), (_) {
        if (widget.data.familySpace || _ticks++ % 4 == 0) {
          unawaited(family.sync());
        }
        unawaited(widget.data.updates.check());
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.data.family.removeListener(_watch);
    _timer?.cancel();
    _midnight?.cancel();
    _notice.dispose();
    super.dispose();
  }

  /// "Today" is another day from midnight on, also while the app is open.
  void _waitForMidnight() {
    final now = widget.data.now;
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight?.cancel();
    _midnight = Timer(
      next.difference(now) + const Duration(milliseconds: 100),
      () {
        setState(() {});
        widget.data.keepPlan();
        _waitForMidnight();
      },
    );
  }

  @override
  void didChangePlatformBrightness() => setState(() {});

  /// The day may have changed while the app was in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final back = state == AppLifecycleState.resumed;
    if (back) {
      setState(() {});
      _waitForMidnight();
      widget.data.keepPlan();
      unawaited(widget.data.updates.check());
      unawaited(widget.data.usage.check());
    }
    if (back && _away) unawaited(widget.data.family.sync(people: true));
    final away =
        state == AppLifecycleState.paused || state == AppLifecycleState.hidden;
    // On leaving it may still get through. If not, it goes on coming back.
    if (back || away && !_away) unawaited(widget.data.backup.send());
    _away = away;
    _watch();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.data, _notice]),
    builder: (context, _) {
      final data = widget.data;
      language = data.speaks;
      final settings = data.settings;
      final dark = switch (settings['mode']) {
        'light' => false,
        'dark' => true,
        _ =>
          WidgetsBinding.instance.platformDispatcher.platformBrightness ==
              Brightness.dark,
      };
      final look = looks[settings['colour']] ?? looks[defaultLook]!;
      final p = dark ? look.dark : look.light;
      final brightness = dark ? Brightness.dark : Brightness.light;
      return Scope(
        data: data,
        palette: p,
        dark: dark,
        notice: _notice,
        files: widget.files,
        openLink: widget.openLink,
        child: MaterialApp(
          title: 'Budget Tracker',
          debugShowCheckedModeBanner: false,
          // For the calendar, and for a screen reader's voice.
          locale: Locale(language.name),
          supportedLocales: [for (final l in Language.values) Locale(l.name)],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ThemeData(
            brightness: brightness,
            fontFamily: 'Onest',
            fontFamilyFallback: emojiFonts,
            scaffoldBackgroundColor: p.back,
            colorScheme: ColorScheme.fromSeed(
              seedColor: p.mine,
              brightness: brightness,
              surface: p.back,
              onSurface: p.ink,
              primary: p.mine,
              onPrimary: p.onMine,
            ),
          ),
          builder: (_, child) =>
              Spread(child: IphoneKeyboardRoom(child: child!)),
          home: AnnotatedRegion(
            value:
                (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
                    .copyWith(
                      statusBarColor: Colors.transparent,
                      systemNavigationBarColor: p.back,
                    ),
            child: AppPage(
              over: data.ready && data.tourHint ? TourHint(_pointer) : null,
              child: !data.ready
                  ? const StartScreen()
                  : data.justSetUp
                  ? const ReadyScreen()
                  : Pointing(_pointer, child: const Shell()),
            ),
          ),
        ),
      );
    },
  );
}

/// The frame around every page. [over] covers the whole screen.
class AppPage extends StatelessWidget {
  const AppPage({super.key, required this.child, this.over});
  final Widget child;
  final Widget? over;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        // Out of reach under what is over it.
        ExcludeSemantics(
          excluding: over != null,
          child: ExcludeFocus(
            excluding: over != null,
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: DefaultTextStyle.merge(
                    style: TextStyle(
                      fontSize: 16,
                      color: Scope.of(context).palette.ink,
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (over case final over?) Positioned.fill(child: over),
      ],
    ),
  );
}

enum Tabs { home, wallets, owed, savings, people, settings }

/// Why the family side may be behind, in words. Null when it is up to date.
String? _status(Family family) => switch (family.trouble) {
  null => null,
  Trouble.busy => tr(
    'Sharing is paused until tomorrow. Everything you add is kept.',
  ),
  _ when family.unsent => tr('Not sent yet. It goes when you are online.'),
  Trouble.offline => tr('Offline. You may not see the latest.'),
  _ => tr('Sharing is not working right now.'),
};

/// Says that this app is older than the family's, or that a newer one is out.
class _NewVersion extends StatefulWidget {
  const _NewVersion();
  @override
  State<_NewVersion> createState() => _NewVersionState();
}

class _NewVersionState extends State<_NewVersion> {
  /// The download that was put away, until the app is opened again.
  Uri? _later;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final behind = scope.data.shared && scope.data.family.behind;
    final apk = scope.data.updates.found;
    if (!behind && (apk == null || apk == _later)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
        constraints: const BoxConstraints(minHeight: 52),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  !behind
                      ? tr('New version available')
                      : [
                          tr(
                            'Your family added something this version can’t show, so amounts may be off.',
                          ),
                          if (apk == null)
                            kIsWeb
                                ? tr(
                                    'Close the app and open it again to update.',
                                  )
                                : tr('It will show after the next update.'),
                        ].join(' '),
                ),
              ),
            ),
            if (apk != null)
              LinkButton(
                tr('Download'),
                onTap: () async {
                  final notice = scope.notice;
                  var opened = false;
                  try {
                    opened = await scope.openLink(apk);
                  } catch (_) {}
                  notice.show(
                    opened
                        ? tr(
                            'Open the downloaded file to update. Your records stay.',
                          )
                        : tr('The download could not be opened.'),
                  );
                },
              ),
            if (!behind)
              IconButton(
                tooltip: tr('Not now'),
                onPressed: () => setState(() => _later = apk),
                icon: Icon(Icons.close_rounded, color: p.ink),
              ),
          ],
        ),
      ),
    );
  }
}

class _SpaceSwitch extends StatelessWidget {
  const _SpaceSwitch({required this.family, required this.onPick});
  final bool family;
  final ValueChanged<String> onPick;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(24),
      ),
      child: LayoutBuilder(
        builder: (context, box) => SlidingMark(
          left: family ? box.maxWidth / 2 : 0,
          width: box.maxWidth / 2,
          colour: p.mine,
          radius: 20,
          child: Row(
            children: [
              for (final (key, name, on) in [
                ('mine', tr('Personal'), !family),
                ('family', tr('Family'), family),
              ])
                Expanded(
                  child: TurningColour(
                    on ? p.onMine : p.ink,
                    builder: (ink) => Tap(
                      onTap: () => onPick(key),
                      selected: on,
                      ink: ink,
                      radius: 20,
                      child: Container(
                        height: 40,
                        alignment: Alignment.center,
                        child: Text(
                          name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  var _tab = Tabs.home;
  final _page = GlobalKey<PageSlideState>();

  /// What is typed in the chat and not sent. It stays while other pages are
  /// open.
  final _draft = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Pointer.of(context)?.go = _go;
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  /// The savings jar picked from the list, by id.
  String? _jar;

  /// The history lies over the home page.
  var _history = false;

  /// What the history opens with: a category or '', and how many months back.
  var _about = '', _monthsBack = 0;

  /// How far the talk was scrolled up when a reply in it opened the history.
  var _talkAt = 0.0;

  /// Where the big number was tapped. The history goes back into it.
  var _number = Offset.zero;

  /// Where the way back from the family page goes, until there is a family.
  var _before = Tabs.home;

  void _space(String space, {Tabs tab = Tabs.home}) {
    final data = Scope.of(context).data;
    if (data.settings['space'] == space) return;
    data
      ..set('space', space)
      ..keepPlan();
    _before = _tab;
    _go(tab, way: space == 'family' ? 1 : -1);
    unawaited(data.family.sync());
  }

  /// Goes where an answer in the chat leads.
  void _visit(Spot place, VoidCallback openHistory) {
    final data = Scope.of(context).data;
    Scope.of(context).notice.clear();
    FocusScope.of(context).unfocus();
    // These are only on one's own side.
    void own(Tabs tab) => data.shared ? _space('mine', tab: tab) : _go(tab);
    void sheet(Widget sheet) => openSheet(context, sheet);
    switch (place) {
      case Spot.history:
        if (_tab == Tabs.home) return openHistory();
        // It lies over the home page, so that is where it opens.
        _about = '';
        _monthsBack = 0;
        _talkAt = 0;
        _number = lastTouch;
        _go(Tabs.home);
        setState(() => _history = true);
      case Spot.wallets:
        own(Tabs.wallets);
      case Spot.owed:
        own(Tabs.owed);
      case Spot.savings:
        _go(Tabs.savings);
      case Spot.family:
        final to = data.family.inside ? Tabs.people : Tabs.home;
        data.shared ? _go(to) : _space('family', tab: to);
      case Spot.categories:
        sheet(const EveryBudgetSheet());
      case Spot.budgets:
        sheet(const AllBudgetsSheet());
      case Spot.backup:
        openBackup(context);
      case Spot.restore:
        sheet(const RestoreSheet());
      case Spot.import:
        sheet(const ImportSheet());
      case Spot.language:
        sheet(const LanguageSheet());
      case Spot.settings:
        _go(Tabs.settings);
      case Spot.tour:
        showAround(context);
      case Spot.about:
        sheet(const AboutSheet());
      case Spot.bug:
        sheet(const BugSheet());
      case Spot.questions:
        unawaited(_questions(openHistory));
    }
  }

  /// Every question with its answer, and from there on to where one leads.
  Future<void> _questions(VoidCallback openHistory) async {
    final to = await openQuestions(context);
    if (to != null && mounted) _visit(to, openHistory);
  }

  /// The next page comes from the side its tab is on, or from [way].
  void _go(Tabs tab, {int? way}) {
    Scope.of(context).notice.clear();
    if (way == null && tab == _tab && _history) {
      _page.currentState?.open(
        _number,
        () => setState(() => _history = false),
        closing: true,
      );
      return;
    }
    _page.currentState?.turn(
      way ?? (tab == _tab && _jar != null ? -1 : tab.index - _tab.index),
    );
    setState(() {
      _tab = tab;
      _jar = null;
      _history = false;
      _talkAt = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final grid = scope.data.settings['layout'] == 'grid';
    final family = scope.data.family;
    final shared = scope.data.shared;
    // Until there is a family, that side is one page.
    final intro = scope.data.familySpace && !shared;
    final showTab =
        shared && (_tab == Tabs.wallets || _tab == Tabs.owed) ||
            !shared && _tab == Tabs.people
        ? Tabs.home
        : _tab;
    Widget tab(Tabs tab, Widget child, {String? label}) {
      final on = tab == showTab;
      return TurningColour(
        on ? p.back : p.ink,
        builder: (ink) => Aimed(
          switch (tab) {
            Tabs.wallets => Aim.wallets,
            Tabs.owed => Aim.owed,
            Tabs.savings => Aim.savings,
            Tabs.settings => Aim.settings,
            _ => null,
          },
          child: Tap(
            onTap: () => _go(tab),
            selected: on,
            label: label,
            ink: ink,
            radius: 22,
            child: Container(
              height: tapSize,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: child,
            ),
          ),
        ),
      );
    }

    final tabs = [
      (Tabs.home, grid ? tr('Budgets') : tr('Chat')),
      if (!shared) (Tabs.wallets, tr('Wallets')),
      if (!shared) (Tabs.owed, tr('Owed')),
      (Tabs.savings, tr('Savings')),
      if (shared)
        (
          Tabs.people,
          family.asking.isEmpty
              ? tr('People')
              : tr('People ({count})', {'count': family.asking.length}),
        ),
    ];
    const last = tapSize;
    void openHistory({String about = '', int back = 0, double talkAt = 0}) {
      scope.data.knows(Tip.history);
      scope.notice.clear();
      _about = about;
      _monthsBack = back;
      _talkAt = talkAt;
      _number = lastTouch;
      _page.currentState?.open(_number, () => setState(() => _history = true));
    }

    void leaveIntro() => _space('mine', tab: _before);

    // Back closes the app from here, and an unsent message with it.
    final home = showTab == Tabs.home && !_history && !intro;
    return ListenableBuilder(
      listenable: _draft,
      builder: (context, page) => PopScope(
        canPop: home && (grid || _draft.text.trim().isEmpty),
        onPopInvokedWithResult: (popped, _) {
          if (popped) return;
          if (intro) return leaveIntro();
          if (home) {
            leaveApp(context);
            return;
          }
          final jars = scope.data.book.openJars;
          final inJar = jars.length > 1 && jars.any((j) => j.id == _jar);
          _go(inJar ? Tabs.savings : Tabs.home);
        },
        child: page!,
      ),
      child: Column(
        children: [
          if (scope.data.familySpace || family.inside || family.waiting)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
              child: _SpaceSwitch(
                family: scope.data.familySpace,
                onPick: _space,
              ),
            ),
          if (!intro)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 0),
              child: LayoutBuilder(
                builder: (context, box) {
                  final wide = (box.maxWidth - last) / tabs.length;
                  final at = tabs.indexWhere((t) => t.$1 == showTab);
                  return SlidingMark(
                    left: wide * (at < 0 ? tabs.length : at),
                    width: at < 0 ? last : wide,
                    colour: p.ink,
                    radius: 22,
                    child: Row(
                      children: [
                        for (final (t, name) in tabs)
                          Expanded(
                            child: tab(
                              t,
                              FittedBox(
                                child: Text(
                                  name,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        SizedBox(
                          width: last,
                          child: tab(
                            Tabs.settings,
                            const Icon(Icons.tune_rounded),
                            label: tr('Settings'),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          if (shared && _status(family) != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
              child: Quiet(_status(family)!, align: TextAlign.center),
            ),
          const _NewVersion(),
          Expanded(
            child: PageSlide(
              key: _page,
              child: intro
                  ? FamilyIntro(onBack: leaveIntro)
                  : switch (showTab) {
                      Tabs.home when _history => HistoryScreen(
                        onBack: () => _go(Tabs.home),
                        budget: _about,
                        back: _monthsBack,
                      ),
                      Tabs.home => HomeScreen(
                        draft: _draft,
                        talkAt: _talkAt,
                        onHistory: openHistory,
                        onCategory: (budget, month, talkAt) {
                          final day = parseDay('$month-01');
                          final now = scope.data.now;
                          final back =
                              (now.year - day.year) * 12 +
                              now.month -
                              day.month;
                          openHistory(
                            about: budget,
                            back: max(0, back),
                            talkAt: talkAt,
                          );
                        },
                        onPlace: (place) => _visit(place, openHistory),
                        onIdea: (idea) => switch (idea) {
                          Idea.savings => _go(Tabs.savings),
                          _ => _space('family'),
                        },
                      ),
                      Tabs.wallets => const WalletsScreen(),
                      Tabs.owed => const OwedScreen(),
                      Tabs.savings => SavingsScreen(
                        open: _jar,
                        onOpen: (id) {
                          _page.currentState?.turn(id == null ? -1 : 1);
                          setState(() => _jar = id);
                        },
                      ),
                      Tabs.people => const PeopleScreen(),
                      Tabs.settings => SettingsScreen(
                        onDone: () => _go(Tabs.home),
                        onFamily: () => _space('family'),
                        onQuestions: () => _questions(openHistory),
                      ),
                    },
            ),
          ),
          const NoticeBar(),
        ],
      ),
    );
  }
}
