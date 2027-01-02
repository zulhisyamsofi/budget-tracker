import 'dart:async';

import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/models.dart';
import '../data/tips.dart';
import 'motion.dart';
import 'scope.dart';
import 'widgets.dart';

/// How long a tip stays.
const tipTime = Duration(seconds: 5);

/// Something handy about the chat, in a small tab on top of the bar. It hides
/// by itself, with its cross, or with the next message.
class TipPopup extends StatefulWidget {
  const TipPopup(
    this.tip,
    this.entry, {
    super.key,
    required this.onTry,
    required this.onHistory,
    required this.wait,
  });

  /// Null when there is nothing to tell.
  final Tip? tip;

  /// The record it is told for.
  final Entry? entry;

  /// Sends an example.
  final ValueChanged<String> onTry;
  final VoidCallback onHistory;

  /// The reply to the record is still being typed.
  final bool wait;
  @override
  State<TipPopup> createState() => _TipPopupState();
}

class _TipPopupState extends State<TipPopup>
    with SingleTickerProviderStateMixin {
  late final _open = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );
  Timer? _next;

  /// What is on the screen. It stays there while it closes.
  ({Tip tip, String text})? _shown;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void didUpdateWidget(TipPopup old) {
    super.didUpdateWidget(old);
    if (old.tip == widget.tip && old.entry?.id == widget.entry?.id) return;
    _next?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _start() {
    if (!mounted) return;
    _next?.cancel();
    if (widget.tip == null) {
      _move(false);
      return;
    }
    if (widget.wait && !isStill(context)) {
      _next = Timer(const Duration(milliseconds: 1900), _show);
    } else {
      _show();
    }
  }

  void _show() {
    final tip = widget.tip, entry = widget.entry;
    if (!mounted || tip == null || entry == null) return;
    final data = Scope.of(context).data;
    setState(() => _shown = (tip: tip, text: data.tipText(tip)));
    _move(true);
    data.noteTip(tip, entry);
    // With a screen reader there is no telling how long it takes.
    if (!MediaQuery.accessibleNavigationOf(context)) {
      _next = Timer(tipTime, _hide);
    }
  }

  void _move(bool open) {
    if (isStill(context)) {
      _open.value = open ? 1 : 0;
    } else {
      open ? _open.forward() : _open.reverse();
    }
  }

  void _hide() {
    _next?.cancel();
    if (!mounted) return;
    if (widget.tip case final tip?) Scope.of(context).data.hideTip(tip);
  }

  @override
  void dispose() {
    _next?.cancel();
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _open,
    builder: (context, _) {
      final shown = _shown;
      if (shown == null || _open.isDismissed) return const SizedBox.shrink();
      final t = Curves.easeOutCubic.transform(_open.value);
      return ClipRect(
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: t,
          child: Opacity(
            opacity: t,
            // On its way out it can't be tapped.
            child: IgnorePointer(
              ignoring: widget.tip != shown.tip,
              // With very large letters it would cover the whole talk.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: _tab(context, shown.tip, shown.text),
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _tab(BuildContext context, Tip tip, String text) {
    final p = Scope.of(context).palette;
    final example = tr('How much is left?');
    final (String, VoidCallback)? link = switch (tip) {
      Tip.history => (tr('Show me'), widget.onHistory),
      Tip.ask => (example, () => widget.onTry(example)),
      _ => null,
    };
    return Padding(
      // Inside the round ends of the bar, so the two look like one piece.
      padding: const EdgeInsets.symmetric(horizontal: 18 + 22),
      child: Container(
        key: const ValueKey('tip'),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        ),
        padding: const EdgeInsets.only(left: 14),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(liveRegion: true, child: Quiet(text, size: 12)),
                    if (link case (final name, final onTap))
                      Tap(
                        onTap: onTap,
                        radius: 8,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          name,
                          style: linkStyle(p).copyWith(fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Tap(
              onTap: _hide,
              label: tr('Hide'),
              radius: 20,
              child: SizedBox.square(
                dimension: 40,
                child: Icon(Icons.close_rounded, size: 16, color: p.quiet),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
