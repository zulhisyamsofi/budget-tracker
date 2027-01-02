import 'dart:math';

import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/book.dart';
import '../data/history.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../data/recap.dart';
import 'budget_sheets.dart';
import 'emoji_text.dart';
import 'motion.dart';
import 'palette.dart';
import 'recap.dart';
import 'scope.dart';
import 'spend_sheet.dart';
import 'widgets.dart';
import 'win.dart';

/// Below this height, most likely with the keyboard up, the list goes first.
const _roomy = 430.0;

const weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// Past spends, one month at a time. A search goes through every month.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.onBack,
    this.budget = '',
    this.back = 0,
  });

  /// The category it opens with, or '' for all, and how many months back.
  final String budget;
  final int back;
  final VoidCallback onBack;
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _search = TextEditingController();
  late final _pages = PageController(initialPage: widget.back);

  /// How many months back from this one, and where the arrows are heading.
  late var _back = widget.back, _goal = widget.back;

  /// An arrow turns the pages now, not a finger.
  var _arrow = false;

  /// The last month came from the left.
  var _older = true;

  /// Nothing was turned yet, so the list is part of the page opening.
  var _first = true;

  /// The category picked, or '' for all.
  late var _budget = widget.budget;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _turn(int by) {
    _goal += by;
    if (isStill(context)) return _pages.jumpToPage(_goal);
    _arrow = true;
    final goal = _goal;
    _pages
        .animateToPage(
          goal,
          duration: const Duration(milliseconds: 460),
          curve: const Cubic(0.3, 0.6, 0.15, 1),
        )
        .whenComplete(() {
          // Another tap may have moved the goal, or a finger stopped it.
          if (!mounted || goal != _goal) return;
          setState(() {
            _arrow = false;
            _goal = _back;
          });
        });
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final data = scope.data;
    final p = scope.palette;
    final book = data.book;
    final now = data.now;
    String monthAt(int back) =>
        Book.monthOf(DateTime(now.year, now.month - back));
    final first = parseDay('${book.firstMonth ?? data.month}-01');
    final count = max(
      1,
      (now.year - first.year) * 12 + now.month - first.month + 1,
    );
    final month = monthAt(_back);
    final searching = _search.text.trim().isNotEmpty;

    // With what was spent in it before it was shared.
    final like = book.alike(_budget);
    List<Entry> spendsOf(String month) =>
        book.spends(month).toList().reversed.toList();
    List<Entry> narrow(List<Entry> all) {
      // The one picked may have nothing in this month.
      if (all.every((e) => !like.contains(e.budget))) return all;
      return all.where((e) => like.contains(e.budget)).toList();
    }

    final all = searching ? book.find(_search.text) : spendsOf(month);
    // What was spent in one before it was shared goes with the shared one.
    final used = {
      for (final e in all)
        if (book.budget(e.budget) case final b?)
          book.hidden.contains(b) ? book.onShow(b.id)?.id ?? b.id : b.id,
    };
    final budgets = book.everyBudget.where((b) => used.contains(b.id)).toList();
    final picked = used.contains(_budget) ? _budget : '';
    final spends = narrow(all);
    final sen = spends.fold(0, (sum, e) => sum + e.sen);
    final year = month.startsWith('${now.year}')
        ? ''
        : ' ${month.substring(0, 4)}';

    Widget arrow(IconData icon, String tip, VoidCallback? onTap) => IconButton(
      tooltip: tip,
      onPressed: onTap,
      color: p.ink,
      disabledColor: p.quiet.withValues(alpha: 0.35),
      iconSize: 30,
      icon: Icon(icon),
    );

    Widget page(int back) {
      final month = monthAt(back);
      final all = spendsOf(month);
      final spends = narrow(all);
      final every = spends.length == all.length;
      final recap = every ? data.recap(month) : null;
      // Last week is told in the month that is going on.
      final win = every && back == 0 ? book.weekWin(now) : null;
      return _SpendList(
        key: ValueKey(month),
        spends,
        rise: _first,
        inMonth: true,
        empty: back == 0
            ? tr('Nothing spent this month yet.')
            : tr('Nothing spent in {month}.', {'month': monthName(month)}),
        top: recap != null
            ? _TopLink(
                tr('See how {month} went', {'month': monthName(recap.month)}),
                onTap: () => showRecap(context, recap),
              )
            : win != null
            ? _TopLink(
                tr('See how you did'),
                over: tr('You kept to your plan last week.'),
                onTap: () => showWeek(context, win),
              )
            : null,
      );
    }

    return LayoutBuilder(
      builder: (context, box) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
            child: Row(
              children: [
                IconButton(
                  tooltip: tr('Back'),
                  onPressed: widget.onBack,
                  icon: Icon(Icons.arrow_back_rounded, color: p.ink),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: _Title(
                      searching
                          ? tr('{count} found, {money}', {
                              'count': spends.length,
                              'money': rm(sen),
                            })
                          : monthName(month) + year,
                      // What is found changes with every letter.
                      turn: searching ? null : (_older ? -1 : 1),
                    ),
                  ),
                ),
                if (searching)
                  const SizedBox(height: 48)
                else ...[
                  arrow(
                    Icons.chevron_left_rounded,
                    tr('Month before'),
                    _goal < count - 1 ? () => _turn(1) : null,
                  ),
                  arrow(
                    Icons.chevron_right_rounded,
                    tr('Month after'),
                    _goal > 0 ? () => _turn(-1) : null,
                  ),
                ],
              ],
            ),
          ),
          _Fold(
            show: !searching && box.maxHeight >= _roomy,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 6, 22, 0),
              child: _Spent(sen, switch (spends.length) {
                1 => tr('once'),
                final n => tr('{count} times', {'count': n}),
              }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
            // Next to the field and not over it: on an iPhone the field is the
            // browser's, which would take the taps.
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(32),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Field(
                      tr('Search every month'),
                      _search,
                      hint: tr('Search every month'),
                      search: true,
                    ),
                  ),
                  SizedBox(
                    width: 60,
                    child: AnimatedSwitcher(
                      duration: isStill(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 260),
                      transitionBuilder: (child, turn) => RotationTransition(
                        turns: Tween(begin: 0.75, end: 1.0).animate(turn),
                        child: ScaleTransition(scale: turn, child: child),
                      ),
                      child: searching
                          ? IconButton(
                              tooltip: tr('Clear'),
                              onPressed: _search.clear,
                              icon: Icon(Icons.close_rounded, color: p.ink),
                            )
                          : Icon(Icons.search_rounded, color: p.quiet),
                    ),
                  ),
                ],
              ),
            ),
          ),
          _Fold(
            show: budgets.length > 1 && box.maxHeight >= 300,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 0, 0),
              child: Row(
                spacing: 6,
                children: [
                  // Always in reach, however far the others are scrolled.
                  _Filter(
                    tr('All'),
                    on: picked.isEmpty,
                    onTap: () => setState(() => _budget = ''),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.only(right: 18),
                      child: Row(
                        spacing: 6,
                        children: [
                          for (final b in budgets)
                            _Filter(
                              key: ValueKey(b.id),
                              b.name,
                              on: b.id == picked,
                              // A second tap takes it off again.
                              onTap: () => setState(
                                () => _budget = b.id == picked ? '' : b.id,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                // It stays, so that a search ends in the month it began in.
                Offstage(
                  offstage: searching,
                  child: PageView.builder(
                    controller: _pages,
                    // Older months lie to the left.
                    reverse: true,
                    itemCount: count,
                    onPageChanged: (to) => setState(() {
                      _older = to > _back;
                      _back = to;
                      if (!_arrow) _goal = to;
                      _first = false;
                    }),
                    itemBuilder: (context, i) => page(i),
                  ),
                ),
                if (searching)
                  _SpendList(
                    key: const ValueKey('found'),
                    spends,
                    rise: true,
                    inMonth: false,
                    empty: tr('Nothing found. Try a shorter word.'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The month, which comes in from its side at every [turn].
class _Title extends StatelessWidget {
  const _Title(this.text, {required this.turn});
  final String text;

  /// Null for text that is just there.
  final int? turn;
  @override
  Widget build(BuildContext context) {
    final key = ValueKey(turn == null ? '' : text);
    final words = FittedBox(
      key: key,
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        style: big(28).copyWith(color: Scope.of(context).palette.ink),
      ),
    );
    if (isStill(context)) return words;
    return ClipRect(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 380),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (now, before) =>
            Stack(alignment: Alignment.centerLeft, children: [...before, ?now]),
        transitionBuilder: (child, run) => FadeTransition(
          opacity: run,
          child: SlideTransition(
            position: Tween(
              begin: Offset(
                0.35 * (turn ?? 0) * (child.key == key ? 1 : -1),
                turn == null ? 0.5 : 0,
              ),
              end: Offset.zero,
            ).animate(run),
            child: child,
          ),
        ),
        child: words,
      ),
    );
  }
}

/// One category to narrow the list down to. It fills with colour and hops when
/// it is picked, and comes into view.
class _Filter extends StatefulWidget {
  const _Filter(this.name, {super.key, required this.on, required this.onTap});
  final String name;
  final bool on;
  final VoidCallback onTap;
  @override
  State<_Filter> createState() => _FilterState();
}

class _FilterState extends State<_Filter> with SingleTickerProviderStateMixin {
  late final _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  );

  @override
  void initState() {
    super.initState();
    // The page may open with it.
    if (widget.on) _show(still: true);
  }

  @override
  void didUpdateWidget(_Filter old) {
    super.didUpdateWidget(old);
    if (!widget.on || old.on) return;
    final still = isStill(context);
    if (!still) _hop.forward(from: 0);
    _show(still: still);
  }

  void _show({required bool still}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (Scrollable.maybeOf(context) == null) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: still ? Duration.zero : const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _hop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return AnimatedBuilder(
      animation: _hop,
      builder: (context, child) => Transform.scale(
        scale: 1 + 0.12 * sin(pi * Curves.easeOut.transform(_hop.value)),
        child: child,
      ),
      child: TurningColour(
        widget.on ? p.mine : p.card,
        builder: (colour) => TurningColour(
          widget.on ? p.onMine : p.ink,
          builder: (ink) => Tap(
            onTap: widget.onTap,
            selected: widget.on,
            colour: colour,
            ink: ink,
            radius: 22,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Words(
              widget.name,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ),
    );
  }
}

/// Above the list, to look back at a whole month or week.
class _TopLink extends StatelessWidget {
  const _TopLink(this.text, {this.over, required this.onTap});
  final String text;

  /// A line above it.
  final String? over;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return Tap(
      onTap: onTap,
      colour: p.theirs,
      ink: p.onTheirs,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (over != null)
                  Text(over!, style: const TextStyle(fontSize: 14)),
                Text(
                  text,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}

/// Folds open and closed. With [fresh] it starts closed.
class _Fold extends StatelessWidget {
  const _Fold({
    super.key,
    required this.show,
    this.fresh = false,
    this.onEnd,
    required this.child,
  });
  final bool show, fresh;
  final VoidCallback? onEnd;
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: fresh || !show ? 0.0 : 1.0, end: show ? 1.0 : 0.0),
    duration: isStill(context)
        ? Duration.zero
        : const Duration(milliseconds: 340),
    curve: Curves.easeInOutCubic,
    onEnd: onEnd,
    child: child,
    builder: (context, open, child) => open == 0
        ? const SizedBox(width: double.infinity)
        : ClipRect(
            clipBehavior: open == 1 ? Clip.none : Clip.hardEdge,
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: open,
              child: Opacity(opacity: open, child: child),
            ),
          ),
  );
}

/// Spends by day. When [spends] changes, those that go fold away, those that
/// come fold open, and the rest moves up or down.
class _SpendList extends StatefulWidget {
  const _SpendList(
    this.spends, {
    super.key,
    required this.rise,
    required this.inMonth,
    required this.empty,
    this.top,
  });
  final List<Entry> spends;

  /// The days come up one after another at first.
  final bool rise;
  final bool inMonth;
  final String empty;
  final Widget? top;
  @override
  State<_SpendList> createState() => _SpendListState();
}

class _SpendListState extends State<_SpendList>
    with SingleTickerProviderStateMixin {
  /// More than this at once is another list, which is just there.
  static const _most = 60;

  late final _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: widget.rise ? 0 : 1,
  );
  final _scroll = ScrollController();

  /// Spends that just went, by id, still folding away. And ids just added.
  final _going = <String, Entry>{};
  var _fresh = <String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (isStill(context)) {
      _enter.value = 1;
    } else if (_enter.isDismissed) {
      _enter.forward();
    }
  }

  @override
  void didUpdateWidget(_SpendList old) {
    super.didUpdateWidget(old);
    final now = {for (final e in widget.spends) e.id};
    final before = {for (final e in old.spends) e.id};
    final gone = old.spends.where((e) => !now.contains(e.id)).toList();
    final came = now.difference(before);
    _going.removeWhere((id, _) => now.contains(id));
    if (gone.isEmpty && came.isEmpty) return;
    if (isStill(context) || gone.length + came.length > _most) {
      _going.clear();
      _fresh = {};
    } else {
      _going.addAll({for (final e in gone) e.id: e});
      _fresh = came;
    }
    if (_scroll.hasClients && _scroll.offset > 0 && gone.length > 1) {
      isStill(context)
          ? _scroll.jumpTo(0)
          : _scroll.animateTo(
              0,
              duration: const Duration(milliseconds: 340),
              curve: Curves.easeOutCubic,
            );
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _gone(Iterable<Entry> spends) {
    if (!mounted) return;
    setState(() {
      for (final e in spends) {
        _going.remove(e.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = [...widget.spends, ..._going.values];
    if (_going.isNotEmpty) {
      list.sort((a, b) {
        final day = b.day.compareTo(a.day);
        return day != 0 ? day : b.at.compareTo(a.at);
      });
    }
    final days = byDay(list);
    return ListView.builder(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      itemCount: days.length + 1,
      findChildIndexCallback: (key) {
        final i = days.indexWhere((d) => ValueKey(d.day) == key);
        return i < 0 ? null : i + 1;
      },
      itemBuilder: (context, i) {
        if (i == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Fold(
                show: widget.top != null,
                child: _rise(0, widget.top ?? const SizedBox.shrink()),
              ),
              _Fold(
                show: widget.spends.isEmpty,
                child: Padding(
                  padding: const EdgeInsets.only(top: 36),
                  child: Quiet(widget.empty, size: 17, align: TextAlign.center),
                ),
              ),
            ],
          );
        }
        final day = days[i - 1];
        final leaves = day.spends.every((e) => _going.containsKey(e.id));
        return _Fold(
          key: ValueKey(day.day),
          show: !leaves,
          fresh: day.spends.every((e) => _fresh.contains(e.id)),
          onEnd: leaves ? () => _gone(day.spends) : null,
          child: _rise(
            i,
            _Day(
              day.day,
              day.spends,
              inMonth: widget.inMonth,
              // A day that goes, goes in one piece.
              going: leaves ? const {} : _going.keys.toSet(),
              fresh: _fresh,
              onGone: (e) => _gone([e]),
            ),
          ),
        );
      },
    );
  }

  Widget _rise(int i, Widget child) {
    final begin = min(i, 8) * 0.07;
    return AnimatedBuilder(
      animation: _enter,
      builder: (context, child) {
        final t = Interval(begin, begin + 0.44).transform(_enter.value);
        return Opacity(
          opacity: min(1, t * 2),
          alwaysIncludeSemantics: true,
          child: Transform.translate(
            offset: Offset(0, 48 * (1 - spring.transform(t))),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// The month's total, which runs to its new amount.
class _Spent extends StatelessWidget {
  const _Spent(this.sen, this.count);
  final int sen;
  final String count;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 12,
      children: [
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.bottomLeft,
            child: TweenAnimationBuilder(
              // It counts up from nothing when the page opens.
              tween: Tween(begin: 0.0, end: sen.toDouble()),
              duration: isStill(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, now, _) => Text(
                // Whole ringgit on the way, so the cents don't flicker.
                rm(now == sen ? sen : now ~/ 100 * 100),
                semanticsLabel: tr('{money} spent', {'money': rm(sen)}),
                style: big(46).copyWith(color: p.ink),
              ),
            ),
          ),
        ),
        Quiet('${tr('spent')}\n$count', align: TextAlign.end),
      ],
    );
  }
}

/// One day's spends on one card.
class _Day extends StatelessWidget {
  const _Day(
    this.day,
    this.spends, {
    required this.inMonth,
    required this.going,
    required this.fresh,
    required this.onGone,
  });
  final String day;
  final List<Entry> spends;

  /// The month is above the list already.
  final bool inMonth;

  /// Ids of spends that fold away, and of those that fold open.
  final Set<String> going, fresh;
  final ValueChanged<Entry> onGone;

  String _name(DateTime now) {
    final name = dayName(day, now);
    if (!inMonth || name == tr('Today') || name == tr('Yesterday')) return name;
    final date = parseDay(day);
    return '${tr(weekdays[date.weekday - 1])} ${date.day}';
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final stay = spends.where((e) => !going.contains(e.id));
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(child: Quiet(_name(scope.data.now))),
                // One spend already says it.
                if (stay.length > 1)
                  Quiet(amount(stay.fold(0, (sum, e) => sum + e.sen))),
              ],
            ),
          ),
          Material(
            color: scope.palette.card,
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final e in spends)
                    _Fold(
                      key: ValueKey(e.id),
                      show: !going.contains(e.id),
                      // A new day opens in one piece.
                      fresh:
                          fresh.contains(e.id) &&
                          !spends.every((e) => fresh.contains(e.id)),
                      onEnd: going.contains(e.id) ? () => onGone(e) : null,
                      child: _Row(e),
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

class _Row extends StatelessWidget {
  const _Row(this.entry);
  final Entry entry;
  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context).data;
    final book = data.book;
    final budget = book.budget(entry.budget);
    final sub = [
      if (budget != null && budget.name != entry.label) budget.name,
      if (entry.by != null) data.family.nameOf(entry.by),
    ].join(', ');
    return Tap(
      onTap: () => openSheet(
        context,
        data.canChange(entry) ? SpendSheet(edit: entry) : EntrySheet(entry),
      ),
      radius: 0,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
        child: Row(
          children: [
            if (budget != null)
              Container(
                width: 12,
                height: 12,
                margin: const EdgeInsets.only(right: 14),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: rowColour(
                    book.onShow(budget.id) ?? budget,
                    book.budgets,
                  ),
                ),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Words(
                    entry.label,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (sub.isNotEmpty) Quiet(sub, size: 14),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SwapText(amount(entry.sen), style: big(20)),
          ],
        ),
      ),
    );
  }
}
