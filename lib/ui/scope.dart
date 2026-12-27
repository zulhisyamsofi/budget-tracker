import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/controller.dart';
import 'backup_files.dart';
import 'palette.dart';

/// A short message at the bottom, with Undo when there is something to undo.
class Notice extends ChangeNotifier {
  String? text;
  Undo? undo;
  Timer? _timer;

  void show(String text, [Undo? undo]) {
    this.text = text;
    this.undo = undo;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 6), clear);
    notifyListeners();
  }

  void clear() {
    _timer?.cancel();
    if (text == null) return;
    text = undo = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// What every screen needs. `Scope.of(context)` rebuilds on each change.
class Scope extends InheritedWidget {
  const Scope({
    super.key,
    required this.data,
    required this.palette,
    required this.dark,
    required this.notice,
    required this.files,
    required this.openLink,
    this.walk,
    required super.child,
  });
  final Controller data;
  final Palette palette;
  final bool dark;
  final Notice notice;
  final BackupFiles files;

  /// Opens a link in the browser. False when that did not work.
  final Future<bool> Function(Uri) openLink;

  /// Set in the walkthrough, where the app has pretend money and is only looked
  /// at. [family] is whether the real one can share a budget.
  final ({bool family})? walk;

  static Scope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Scope>()!;

  @override
  bool updateShouldNotify(Scope old) => true;
}
