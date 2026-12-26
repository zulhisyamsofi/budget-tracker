import 'package:flutter/widgets.dart';

import 'palette.dart';

bool get onIphoneWeb => false;

class IphoneField extends StatelessWidget {
  const IphoneField({
    super.key,
    required this.label,
    required this.controller,
    required this.palette,
    required this.maxLength,
    this.hint,
    this.money = false,
    this.code = false,
    this.chat = false,
    this.search = false,
    this.pencil = false,
    this.long = false,
    this.onDone,
  });
  final String label;
  final String? hint;
  final TextEditingController controller;
  final Palette palette;
  final int maxLength;
  final bool money, code, chat, search, long;

  /// Keeps room for a pencil at the end.
  final bool pencil;
  final VoidCallback? onDone;
  @override
  Widget build(BuildContext context) => throw UnsupportedError('Web only');
}

class IphoneKeyboardRoom extends StatelessWidget {
  const IphoneKeyboardRoom({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}
