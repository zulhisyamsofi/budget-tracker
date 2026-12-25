import 'dart:async';

import 'package:flutter/material.dart';

import '../data/days.dart';
import 'scope.dart';
import 'widgets.dart';

/// Where a new day begins in the talk.
class DayLine extends StatelessWidget {
  const DayLine(this.day, {super.key});
  final String day;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final line = Expanded(
      child: Container(
        height: 1,
        color: scope.palette.quiet.withValues(alpha: 0.3),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        spacing: 12,
        children: [
          line,
          Semantics(
            header: true,
            child: _DayName(dayName(day, scope.data.now)),
          ),
          line,
        ],
      ),
    );
  }
}

class _DayName extends StatelessWidget {
  const _DayName(this.name);
  final String name;
  @override
  Widget build(BuildContext context) => Text(
    name,
    style: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: Scope.of(context).palette.quiet,
    ),
  );
}

/// Tells [DayFloat] which day this part of the talk is from.
class OfDay extends StatelessWidget {
  const OfDay(this.day, {super.key, required this.child});
  final String day;
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

/// While older messages scroll by, names the day of those at the top.
class DayFloat extends StatefulWidget {
  const DayFloat({super.key, required this.child});
  final Widget child;
  @override
  State<DayFloat> createState() => _DayFloatState();
}

class _DayFloatState extends State<DayFloat> {
  static const _top = 4.0, _height = 30.0;
  static const _stays = Duration(milliseconds: 1500);

  final _day = ValueNotifier<String?>(null);
  final _shows = ValueNotifier(false);
  Timer? _hide;
  var _looks = false, _away = false;

  /// The day of the first message that is not above the label.
  String? _find() {
    final top = (context.findRenderObject()! as RenderBox)
        .localToGlobal(const Offset(0, _top + _height))
        .dy;
    String? day;
    var first = double.infinity;
    void look(Element e) {
      if (e.widget case OfDay(day: final its)) {
        final box = e.findRenderObject();
        if (box is! RenderBox || !box.hasSize || !box.attached) return;
        final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
        if (bottom > top && bottom < first) {
          first = bottom;
          day = its;
        }
      } else {
        e.visitChildElements(look);
      }
    }

    context.visitChildElements(look);
    return day;
  }

  bool _scrolled(ScrollNotification n) {
    // The suggestions in the talk scroll too, sideways.
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollUpdateNotification) {
      _hide?.cancel();
      // At the newest message there is nothing to find, and at the oldest the
      // line with its day is right there.
      _away = n.metrics.pixels > 1 && n.metrics.extentAfter > _height;
      if (!_away) {
        _shows.value = false;
      } else if (!_looks) {
        // The messages only move after this.
        _looks = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _looks = false;
          if (!mounted || !_away) return;
          _day.value = _find() ?? _day.value;
          _shows.value = _day.value != null;
        });
      }
    } else if (n is ScrollEndNotification) {
      _hide?.cancel();
      _hide = Timer(_stays, () => _shows.value = false);
    }
    return false;
  }

  @override
  void dispose() {
    _hide?.cancel();
    _day.dispose();
    _shows.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    return NotificationListener<ScrollNotification>(
      onNotification: _scrolled,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          Positioned(
            top: _top,
            left: 0,
            right: 0,
            // The line where the day begins says the same to a screen reader.
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: ListenableBuilder(
                  listenable: Listenable.merge([_day, _shows]),
                  builder: (context, _) => AnimatedOpacity(
                    opacity: _shows.value ? 1 : 0,
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : Durations.short4,
                    child: switch (_day.value) {
                      null => const SizedBox.shrink(),
                      final day => Center(
                        child: Container(
                          constraints: const BoxConstraints(minHeight: _height),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: p.card,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: p.back, width: 2),
                          ),
                          child: _DayName(dayName(day, scope.data.now)),
                        ),
                      ),
                    },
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
