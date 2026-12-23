import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/controller.dart';
import '../data/family/family.dart';
import '../data/family/service.dart';
import 'backup_files.dart';
import 'emoji_picker.dart';
import 'family.dart';
import 'home.dart';
import 'iphone_field.dart';
import 'owed.dart';
import 'palette.dart';
import 'savings.dart';
import 'scope.dart';
import 'settings.dart';
import 'start.dart';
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
  Timer? _timer;
  var _ticks = 0;
  var _away = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.data.family.addListener(_watch);
    _watch();
    unawaited(widget.data.family.sync(people: true));
    unawaited(widget.data.lookForUpdate());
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
        unawaited(widget.data.lookForUpdate());
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.data.family.removeListener(_watch);
    _timer?.cancel();
    _notice.dispose();
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => setState(() {});

  /// The day may have changed while the app was in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final back = state == AppLifecycleState.resumed;
    if (back) setState(() {});
    if (back && _away) unawaited(widget.data.family.sync(people: true));
    _away =
        state == AppLifecycleState.paused || state == AppLifecycleState.hidden;
    _watch();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.data, _notice]),
    builder: (context, _) {
      final data = widget.data;
      final settings = data.book.settings;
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
          theme: ThemeData(
            brightness: brightness,
            fontFamily: 'Onest',
            fontFamilyFallback: const ['Emoji', allEmojis],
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
          builder: (_, child) => IphoneKeyboardRoom(child: child!),
          home: AnnotatedRegion(
            value:
                (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
                    .copyWith(
                      statusBarColor: Colors.transparent,
                      systemNavigationBarColor: p.back,
                    ),
            child: Scaffold(
              body: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(fontSize: 16, color: p.ink),
                      child: data.ready ? const Shell() : const StartScreen(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

enum Tabs { home, wallets, owed, savings, people, settings }

/// Why the family side may be behind, in words. Null when it is up to date.
String? _status(Family family) => switch (family.trouble) {
  null => null,
  Trouble.busy =>
    'Sharing is paused until tomorrow. Everything you add is kept.',
  _ when family.unsent => 'Not sent yet. It goes when you are online.',
  Trouble.offline => 'Offline. You may not see the latest.',
  _ => 'Sharing is not working right now.',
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
    final behind = scope.data.family.behind;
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
                      ? 'New version available'
                      : 'Your family added something this version can’t show, '
                            'so amounts may be off. ${apk != null
                                ? ''
                                : kIsWeb
                                ? 'Close the app and open it again to update.'
                                : 'It will show after the next update.'}',
                ),
              ),
            ),
            if (apk != null)
              LinkButton(
                'Download',
                onTap: () async {
                  final notice = scope.notice;
                  var opened = false;
                  try {
                    opened = await scope.openLink(apk);
                  } catch (_) {}
                  notice.show(
                    opened
                        ? 'Open the downloaded file to update. Your records '
                              'stay.'
                        : 'The download could not be opened.',
                  );
                },
              ),
            if (!behind)
              IconButton(
                tooltip: 'Not now',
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
      child: Row(
        children: [
          for (final (key, name, on) in [
            ('mine', 'Personal', !family),
            ('family', 'Family', family),
          ])
            Expanded(
              child: Tap(
                onTap: () => onPick(key),
                selected: on,
                colour: on ? p.mine : null,
                ink: on ? p.onMine : p.ink,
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
        ],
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

  /// The savings jar picked from the list, by id.
  String? _jar;

  void _space(String space) {
    final data = Scope.of(context).data;
    if (data.settings['space'] == space) return;
    data.set('space', space);
    _go(Tabs.home);
    unawaited(data.family.sync());
  }

  void _go(Tabs tab) {
    Scope.of(context).notice.clear();
    setState(() {
      _tab = tab;
      _jar = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final grid = scope.data.book.settings['layout'] == 'grid';
    final family = scope.data.family;
    final shared = scope.data.shared;
    // Until there is a family, that side is one page.
    final intro = scope.data.familySpace && !shared;
    final showTab =
        shared && (_tab == Tabs.wallets || _tab == Tabs.owed) ||
            !shared && _tab == Tabs.people
        ? Tabs.home
        : _tab;
    final notice = scope.data.problem ?? scope.notice.text;
    Widget tab(Tabs tab, Widget child, {String? label}) {
      final on = tab == showTab;
      return Tap(
        onTap: () => _go(tab),
        selected: on,
        label: label,
        colour: on ? p.ink : null,
        ink: on ? p.back : p.ink,
        radius: 22,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: child,
        ),
      );
    }

    return PopScope(
      canPop: showTab == Tabs.home,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        final jars = scope.data.book.openJars;
        final inJar = jars.length > 1 && jars.any((j) => j.id == _jar);
        _go(inJar ? Tabs.savings : Tabs.home);
      },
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
              child: Row(
                children: [
                  for (final (t, name) in [
                    (Tabs.home, grid ? 'Budgets' : 'Chat'),
                    if (!shared) (Tabs.wallets, 'Wallets'),
                    if (!shared) (Tabs.owed, 'Owed'),
                    (Tabs.savings, 'Savings'),
                    if (shared)
                      (
                        Tabs.people,
                        family.asking.isEmpty
                            ? 'People'
                            : 'People (${family.asking.length})',
                      ),
                  ])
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
                    width: 44,
                    child: tab(
                      Tabs.settings,
                      const Icon(Icons.tune_rounded),
                      label: 'Settings',
                    ),
                  ),
                ],
              ),
            ),
          if (shared && _status(family) != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
              child: Quiet(_status(family)!, align: TextAlign.center),
            ),
          if (shared) const _NewVersion(),
          Expanded(
            child: intro
                ? const FamilyIntro()
                : switch (showTab) {
                    Tabs.home => const HomeScreen(),
                    Tabs.wallets => const WalletsScreen(),
                    Tabs.owed => const OwedScreen(),
                    Tabs.savings => SavingsScreen(
                      open: _jar,
                      onOpen: (id) => setState(() => _jar = id),
                    ),
                    Tabs.people => const PeopleScreen(),
                    Tabs.settings => SettingsScreen(
                      onDone: () => _go(Tabs.home),
                    ),
                  },
          ),
          if (notice != null)
            Semantics(
              liveRegion: true,
              child: Container(
                margin: const EdgeInsets.fromLTRB(18, 0, 18, 14),
                padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
                constraints: const BoxConstraints(minHeight: 52),
                decoration: BoxDecoration(
                  color: p.ink,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(notice, style: TextStyle(color: p.back)),
                    ),
                    if (scope.data.problem != null)
                      TextButton(
                        onPressed: scope.data.dismissProblem,
                        child: Text('OK', style: TextStyle(color: p.back)),
                      )
                    else if (scope.notice.undo case final undo?)
                      TextButton(
                        onPressed: () {
                          scope.notice.clear();
                          undo();
                        },
                        child: Text(
                          'Undo',
                          style: TextStyle(
                            color: p.back,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
