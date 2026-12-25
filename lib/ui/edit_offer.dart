import 'package:flutter/material.dart';

import '../data/language.dart';
import 'scope.dart';
import 'widgets.dart';

/// How long the pencil stays next to a message that was just sent.
const editTime = Duration(seconds: 5);

/// A new message that can still be put right with one tap. It is offered once.
class EditOffer {
  EditOffer(this.delay);

  /// Until the message has landed.
  final Duration delay;
  var _made = false;
}

/// The pencil next to a message. The app may have guessed the wallet, so it
/// shows that the message can be changed. It fades evenly until it is gone.
/// The message itself can still be tapped after that.
class EditPencil extends StatefulWidget {
  const EditPencil(this.offer, {super.key, required this.onTap});

  /// Its place is kept free without one too, so that the message never moves.
  static const double width = 44;

  final EditOffer? offer;
  final VoidCallback onTap;
  @override
  State<EditPencil> createState() => _EditPencilState();
}

class _EditPencilState extends State<EditPencil>
    with SingleTickerProviderStateMixin {
  late final _left = AnimationController(
    vsync: this,
    duration: editTime,
    // It is a clock, so it takes its time with reduced motion as well.
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(EditPencil old) {
    super.didUpdateWidget(old);
    if (old.offer != widget.offer) _start();
  }

  void _start() {
    final offer = widget.offer;
    _left.value = 0;
    if (offer == null || offer._made) return;
    offer._made = true;
    final all = offer.delay + editTime;
    _left
      ..value = 1
      ..animateBack(
        0,
        duration: all,
        // Full until the message is there, then the same step all the way.
        curve: Interval(offer.delay.inMilliseconds / all.inMilliseconds, 1),
      );
  }

  @override
  void dispose() {
    _left.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return SizedBox(
      width: EditPencil.width,
      child: AnimatedBuilder(
        animation: _left,
        builder: (context, child) => _left.value == 0
            ? const SizedBox.shrink()
            : Opacity(opacity: _left.value, child: child),
        child: Tap(
          key: const ValueKey('pencil'),
          label: tr('Change this'),
          radius: 22,
          onTap: widget.onTap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: p.card,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.edit_rounded, size: 18, color: p.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
