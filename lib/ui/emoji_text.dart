/// Emojis the way the phone or browser itself draws them.
///
/// On a phone, Flutter's own text does that. In a browser it can't reach the
/// device's fonts, so there the browser draws each emoji as a picture. An
/// emoji the device doesn't have comes from a font of the app.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'phone_emoji_native.dart'
    if (dart.library.js_interop) 'phone_emoji_web.dart';

/// The font with every emoji. It is large, so it loads when first needed.
const _allEmojis = 'AllEmoji';

/// Tests have no phone, so they show the app's own emojis.
@visibleForTesting
bool phoneEmojis = true;

/// The fonts for emojis in any text. On a phone there are none, since they
/// would take the place of the phone's own.
List<String>? get emojiFonts =>
    phoneEmojis && !emojisArePictures ? null : const ['Emoji', _allEmojis];

Future<void>? _font;

Future<void> _loadFont() async {
  try {
    await (_font ??= (FontLoader(
      _allEmojis,
    )..addFont(rootBundle.load('assets/emoji/all.ttf'))).load());
  } on Object {
    _font = null; // Offline in a browser, so the next time may work.
  }
}

/// One emoji.
class EmojiText extends StatelessWidget {
  const EmojiText(this.emoji, {super.key, required this.size});
  final String emoji;
  final double size;
  @override
  Widget build(BuildContext context) {
    final has = phoneEmojis && phoneHas(emoji);
    if (has && emojisArePictures) return PhoneEmoji(emoji, size: size);
    if (!has) unawaited(_loadFont());
    return Text(
      emoji,
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontSize: size,
        height: 1.2,
        fontFamily: has ? null : _allEmojis,
      ),
    );
  }
}

final _emoji = RegExp(r'\p{Emoji_Presentation}|\ufe0f', unicode: true);

/// Text that may have emojis in it, such as a name someone wrote.
class Words extends StatelessWidget {
  const Words(
    this.text, {
    super.key,
    this.style,
    this.align,
    this.lines,
    this.inks = const {},
  });
  final String text;
  final TextStyle? style;
  final TextAlign? align;

  /// The most lines, after which it is cut off.
  final int? lines;

  /// Words to write in a colour of their own.
  final Map<String, Color> inks;

  /// Where [inks] are in the text, as whole words. The longest name goes first.
  Iterable<RegExpMatch> _named(String text) {
    if (inks.isEmpty) return const [];
    final names = inks.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    return RegExp(
      '(?<![\\p{L}\\p{N}])(?:${names.map(RegExp.escape).join('|')})(?![\\p{L}\\p{N}])',
      unicode: true,
    ).allMatches(text);
  }

  @override
  Widget build(BuildContext context) {
    final cut = lines == null ? null : TextOverflow.ellipsis;
    final parts = <InlineSpan>[];
    final plain = StringBuffer();
    Color? ink;
    void close() {
      if (plain.isNotEmpty) {
        parts.add(
          TextSpan(
            text: '$plain',
            style: ink == null
                ? null
                : TextStyle(color: ink, fontWeight: FontWeight.w800),
          ),
        );
      }
      plain.clear();
    }

    final size = style?.fontSize ?? DefaultTextStyle.of(context).style.fontSize;
    void write(String text) {
      if (!phoneEmojis || !_emoji.hasMatch(text)) {
        plain.write(text);
        return;
      }
      for (final c in text.characters) {
        if (!_emoji.hasMatch(c) || !emojisArePictures && phoneHas(c)) {
          plain.write(c);
          continue;
        }
        close();
        parts.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: EmojiText(c, size: size ?? 16),
          ),
        );
      }
    }

    var done = 0;
    for (final m in _named(text)) {
      write(text.substring(done, m.start));
      close();
      ink = inks[m[0]];
      write(m[0]!);
      close();
      ink = null;
      done = m.end;
    }
    write(text.substring(done));
    if (parts.isEmpty) {
      return Text(
        text,
        style: style,
        textAlign: align,
        maxLines: lines,
        overflow: cut,
      );
    }
    close();
    return Text.rich(
      TextSpan(children: parts),
      semanticsLabel: text,
      style: style,
      textAlign: align,
      maxLines: lines,
      overflow: cut,
    );
  }
}
