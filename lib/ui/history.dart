import 'package:flutter/material.dart';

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

/// Below this height, most likely with the keyboard up, the list goes first.
const _roomy = 430.0;

const _weekdays = [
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
  const HistoryScreen({super.key, required this.onBack});
  final VoidCallback onBack;
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _search = TextEditingController();
  final _list = GlobalKey<PageSlideState>();

  /// How many months back from this one.
  var _back = 0;

  /// The category picked, or '' for all.
  var _budget = '';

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

  void _turn(int by) {
    _list.currentState?.turn(-by);
    setState(() => _back += by);
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final data = scope.data;
    final p = scope.palette;
    final book = data.book;
    final now = data.now;
    final month = Book.monthOf(DateTime(now.year, now.month - _back));
    final older = (book.firstMonth ?? month).compareTo(month) < 0;
    final searching = _search.text.trim().isNotEmpty;

    final all = searching
        ? book.find(_search.text)
        : book.spends(month).toList().reversed.toList();
    final used = {for (final e in all) e.budget};
    final budgets = book.budgets.where((b) => used.contains(b.id)).toList();
    // The one picked may have nothing in this month.
    final picked = used.contains(_budget) ? _budget : '';
    final spends = picked.isEmpty
        ? all
        : all.where((e) => e.budget == picked).toList();
    final sen = spends.fold(0, (sum, e) => sum + e.sen);
    final days = byDay(spends);
    final recap = searching || picked.isNotEmpty ? null : data.recap(month);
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

    return LayoutBuilder(
      builder: (context, box) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Back',
                  onPressed: widget.onBack,
                  icon: Icon(Icons.arrow_back_rounded, color: p.ink),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        searching
                            ? '${spends.length} found, ${rm(sen)}'
                            : '${monthName(month)}$year',
                        style: big(28).copyWith(color: p.ink),
                      ),
                    ),
                  ),
                ),
                if (searching)
                  const SizedBox(height: 48)
                else ...[
                  arrow(
                    Icons.chevron_left_rounded,
                    'Month before',
                    older ? () => _turn(1) : null,
                  ),
                  arrow(
                    Icons.chevron_right_rounded,
                    'Month after',
                    _back > 0 ? () => _turn(-1) : null,
                  ),
                ],
              ],
            ),
          ),
          if (!searching && box.maxHeight >= _roomy)
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 6, 22, 0),
              child: _Spent(sen, switch (spends.length) {
                1 => 'once',
                final n => '$n times',
              }),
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
                      'Search every month',
                      _search,
                      hint: 'Search every month',
                      search: true,
                    ),
                  ),
                  SizedBox(
                    width: 60,
                    child: searching
                        ? IconButton(
                            tooltip: 'Clear',
                            onPressed: _search.clear,
                            icon: Icon(Icons.close_rounded, color: p.ink),
                          )
                        : Icon(Icons.search_rounded, color: p.quiet),
                  ),
                ],
              ),
            ),
          ),
          if (budgets.length > 1 && box.maxHeight >= 300)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
              child: Chips<String>(
                {'': 'All', for (final b in budgets) b.id: b.name},
                picked,
                (id) => setState(() => _budget = id),
              ),
            ),
          const SizedBox(height: 10),
          Expanded(
            child: GestureDetector(
              onHorizontalDragEnd: searching
                  ? null
                  : (drag) {
                      final speed = drag.primaryVelocity ?? 0;
                      if (speed > 250 && older) _turn(1);
                      if (speed < -250 && _back > 0) _turn(-1);
                    },
              child: PageSlide(
                key: _list,
                child: ListView.builder(
                  // Another list starts at its top.
                  key: ValueKey((month, searching, picked)),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                  itemCount: days.length + 1,
                  itemBuilder: (context, i) {
                    if (i > 0) return _Day(days[i - 1], inMonth: !searching);
                    if (days.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 36),
                        child: Quiet(
                          searching
                              ? 'Nothing found. Try a shorter word.'
                              : _back == 0
                              ? 'Nothing spent this month yet.'
                              : 'Nothing spent in ${monthName(month)}.',
                          size: 17,
                          align: TextAlign.center,
                        ),
                      );
                    }
                    if (recap == null) return const SizedBox.shrink();
                    return Tap(
                      onTap: () => showRecap(context, recap),
                      colour: p.theirs,
                      ink: p.onTheirs,
                      radius: 22,
                      padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'See how ${monthName(month)} went',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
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
              tween: Tween(end: sen.toDouble()),
              duration: isStill(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (context, now, _) => Text(
                // Whole ringgit on the way, so the cents don't flicker.
                rm(now == sen ? sen : now ~/ 100 * 100),
                semanticsLabel: '${rm(sen)} spent',
                style: big(46).copyWith(color: p.ink),
              ),
            ),
          ),
        ),
        Quiet('spent\n$count', align: TextAlign.end),
      ],
    );
  }
}

/// One day's spends on one card.
class _Day extends StatelessWidget {
  const _Day(this.day, {required this.inMonth});
  final ({String day, List<Entry> spends, int sen}) day;

  /// The month is above the list already.
  final bool inMonth;
  String _name(DateTime now) {
    final name = dayName(day.day, now);
    if (!inMonth || name == 'Today' || name == 'Yesterday') return name;
    final date = parseDay(day.day);
    return '${_weekdays[date.weekday - 1]} ${date.day}';
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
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
                if (day.spends.length > 1) Quiet(amount(day.sen)),
              ],
            ),
          ),
          Material(
            color: scope.palette.card,
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [for (final e in day.spends) _Row(e)]),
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
      if (data.shared) data.family.nameOf(entry.by),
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
                  color: rowColour(budget.id, book.budgets.map((b) => b.id)),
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
            Text(amount(entry.sen), style: big(20)),
          ],
        ),
      ),
    );
  }
}
