import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/models.dart';
import '../data/tips.dart';
import 'chat_motion.dart';
import 'home.dart';
import 'motion.dart';
import 'scope.dart';
import 'widgets.dart';

/// Something handy about the chat, told under the newest record. It asks for
/// nothing, and is gone with the next message.
class TipView extends StatefulWidget {
  const TipView(
    this.tip,
    this.entry, {
    super.key,
    required this.onTry,
    required this.onHistory,
    required this.wait,
  });
  final Tip tip;
  final Entry entry;

  /// Sends an example.
  final ValueChanged<String> onTry;
  final VoidCallback onHistory;

  /// The reply to the record is still being typed.
  final bool wait;
  @override
  State<TipView> createState() => _TipViewState();
}

class _TipViewState extends State<TipView> {
  late final _delay = Duration(milliseconds: widget.wait ? 1900 : 0);

  /// Its room opens when it shows, so the messages above don't jump early.
  late final _arrival = widget.wait
      ? Arrival(Fresh.message, delay: _delay)
      : null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scope.of(context).data.noteTip(widget.tip, widget.entry);
    });
  }

  @override
  Widget build(BuildContext context) => Grow(
    arrival: _arrival,
    child: Rise(
      delay: _delay,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Bubble(
              mine: false,
              title: tr('Quick tip'),
              text: Scope.of(context).data.tipText(widget.tip),
            ),
            if (widget.tip == Tip.history)
              Chips<bool>(
                {true: tr('Show me')},
                null,
                (_) => widget.onHistory(),
              ),
            if (widget.tip == Tip.ask)
              Chips<String>(
                {tr('How much is left?'): tr('How much is left?')},
                null,
                widget.onTry,
              ),
          ],
        ),
      ),
    ),
  );
}
