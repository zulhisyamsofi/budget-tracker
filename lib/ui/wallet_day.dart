import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/models.dart';
import '../data/money.dart';
import 'motion.dart';
import 'scope.dart';
import 'wallets.dart';
import 'widgets.dart';

/// What was in the wallets on a day picked from the calendar.
class WalletDaySheet extends StatefulWidget {
  const WalletDaySheet({super.key, required this.since});

  /// The first day that can be picked.
  final String since;
  @override
  State<WalletDaySheet> createState() => _WalletDaySheetState();
}

class _WalletDaySheetState extends State<WalletDaySheet> {
  String? _day;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final data = scope.data;
    final book = data.personal;
    final now = data.now;
    // Today is on the page behind this, so it starts a day earlier.
    final day = _day ?? dayKey(DateTime(now.year, now.month, now.day - 1));
    final sums = {for (final w in book.wallets) w: book.balanceOn(w, day)};
    // What is owed on a pay later wallet is not in any wallet.
    final all = sums.entries
        .where((e) => !e.key.later)
        .fold(0, (sum, e) => sum + (e.value ?? 0));

    /// An amount that runs to the next one.
    Widget money(int sen, double size, {bool unit = false}) => data.hidden
        ? Text(
            unit ? 'RM $covered' : covered,
            semanticsLabel: tr('Amounts are hidden'),
            style: big(size),
          )
        : TweenAnimationBuilder(
            tween: Tween(end: sen.toDouble()),
            duration: isStill(context)
                ? Duration.zero
                : const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
            builder: (context, at, _) {
              // Whole ringgit on the way, so the cents don't flicker.
              final shown = at == sen ? sen : at ~/ 100 * 100;
              return Text(
                unit ? rm(shown) : amount(shown),
                semanticsLabel: unit ? rm(sen) : amount(sen),
                style: big(
                  size,
                ).copyWith(color: unit && sen < 0 ? p.down : null),
              );
            },
          );

    return SheetFrame(
      title: tr('Your wallets on a day'),
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: BorderRadius.circular(24),
          ),
          // The days sit in small circles, which larger numbers don't fit.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: CalendarDatePicker(
              initialDate: parseDay(day),
              firstDate: parseDay(widget.since),
              lastDate: DateTime(now.year, now.month, now.day),
              currentDate: now,
              onDateChanged: (date) => setState(() => _day = dayKey(date)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: money(all, 40, unit: true),
                ),
                Quiet(
                  day == data.today
                      ? tr('so far today')
                      : tr('at the end of {day}', {
                          'day': switch (parseDay(day)) {
                            final d =>
                              '${d.day} ${tr(months[d.month - 1])}'
                                  '${d.year == now.year ? '' : ' ${d.year}'}',
                          },
                        }),
                  size: 18,
                ),
              ],
            ),
          ),
        ),
        Column(
          spacing: 8,
          children: [
            for (final MapEntry(key: w, value: sen) in sums.entries)
              Container(
                constraints: const BoxConstraints(minHeight: 60),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: p.card,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        w.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (sen == null)
                      Quiet(tr('Not added yet'))
                    else
                      money(sen, 23),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
