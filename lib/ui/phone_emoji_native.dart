import 'package:flutter/widgets.dart';

const emojisArePictures = false;

final _known = <String, bool>{};

/// In the app's font, which has a few arrows and signs of its own.
double _width(String text) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(fontSize: 100, fontFamily: 'Onest'),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// A smiley that every phone has.
final _usual = _width('\u{1f600}');

/// Whether the phone has [emoji]. One newer than the phone shows as a box,
/// which is about half as wide, or as several emojis.
bool phoneHas(String emoji) => _known[emoji] ??=
    _width(emoji) > _usual * 0.7 && _width(emoji) < _usual * 1.4;

/// Only for the web app.
class PhoneEmoji extends StatelessWidget {
  const PhoneEmoji(this.emoji, {super.key, required this.size});
  final String emoji;
  final double size;
  @override
  Widget build(BuildContext context) => throw UnsupportedError('Web only');
}
