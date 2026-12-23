import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/controller.dart';
import 'backup_files.dart';
import 'home.dart';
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
  });
  final Controller data;
  final BackupFiles files;
  @override
  State<BudgetApp> createState() => _BudgetAppState();
}

class _BudgetAppState extends State<BudgetApp> with WidgetsBindingObserver {
  final _notice = Notice();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notice.dispose();
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => setState(() {});

  /// The day may have changed while the app was in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) setState(() {});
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
        child: MaterialApp(
          title: 'Budget Tracker',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            brightness: brightness,
            fontFamily: 'Onest',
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

enum Tabs { home, wallets, owed, savings, settings }

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  var _tab = Tabs.home;

  /// The savings jar picked from the list, by id.
  String? _jar;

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
    final notice = scope.data.problem ?? scope.notice.text;
    Widget tab(Tabs tab, Widget child, {String? label}) {
      final on = tab == _tab;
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
      canPop: _tab == Tabs.home,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        final jars = scope.data.book.openJars;
        final inJar = jars.length > 1 && jars.any((j) => j.id == _jar);
        _go(inJar ? Tabs.savings : Tabs.home);
      },
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 0),
            child: Row(
              children: [
                for (final (t, name) in [
                  (Tabs.home, grid ? 'Budgets' : 'Chat'),
                  (Tabs.wallets, 'Wallets'),
                  (Tabs.owed, 'Owed'),
                  (Tabs.savings, 'Savings'),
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
          Expanded(
            child: switch (_tab) {
              Tabs.home => const HomeScreen(),
              Tabs.wallets => const WalletsScreen(),
              Tabs.owed => const OwedScreen(),
              Tabs.savings => SavingsScreen(
                open: _jar,
                onOpen: (id) => setState(() => _jar = id),
              ),
              Tabs.settings => SettingsScreen(onDone: () => _go(Tabs.home)),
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
                        onPressed: () {
                          scope.data.problem = null;
                          scope.notice.show('Please check your last change.');
                        },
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
