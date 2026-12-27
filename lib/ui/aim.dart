import 'package:flutter/material.dart';

import '../data/tour.dart';
import 'app.dart' show Tabs;

/// Finds the buttons on the screen for the walkthrough, and moves the app for
/// it. The app's own parts fill it in while they are there.
class Pointer {
  final _places = <Aim, BuildContext>{};

  /// Opens a page.
  ValueChanged<Tabs>? go;

  /// Sends an example in the chat.
  ValueChanged<String>? send;

  /// Null while it is not there.
  BuildContext? placeOf(Aim? aim) => _places[aim];

  static Pointer? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<Pointing>()?.pointer;
}

class Pointing extends InheritedWidget {
  const Pointing(this.pointer, {super.key, required super.child});
  final Pointer pointer;
  @override
  bool updateShouldNotify(Pointing old) => old.pointer != pointer;
}

/// Something the walkthrough can point at.
class Aimed extends StatefulWidget {
  const Aimed(this.aim, {super.key, required this.child});

  /// Null for one of many, where another one is pointed at.
  final Aim? aim;
  final Widget child;
  @override
  State<Aimed> createState() => _AimedState();
}

class _AimedState extends State<Aimed> {
  Pointer? _pointer;

  void _tell(Aim? aim) {
    if (aim != null) _pointer?._places[aim] = context;
  }

  void _forget(Aim? aim) {
    // Another one may have taken its place already.
    if (_pointer?._places[aim] == context) _pointer?._places.remove(aim);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = Pointer.of(context);
    if (now == _pointer) return;
    _forget(widget.aim);
    _pointer = now;
    _tell(widget.aim);
  }

  @override
  void didUpdateWidget(Aimed old) {
    super.didUpdateWidget(old);
    if (old.aim == widget.aim) return;
    _forget(old.aim);
    _tell(widget.aim);
  }

  @override
  void dispose() {
    _forget(widget.aim);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
