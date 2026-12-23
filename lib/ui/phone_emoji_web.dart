import 'dart:async';
import 'dart:js_interop';
import 'dart:math';
import 'dart:ui' as ui;
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

const emojisArePictures = true;

final _canvas = web.HTMLCanvasElement();
final _pen =
    _canvas.getContext('2d', {'willReadFrequently': true}.jsify())!
        as web.CanvasRenderingContext2D;

void _font(double size) => _pen.font =
    '${size}px "Apple Color Emoji", "Segoe UI Emoji", "Noto Color Emoji", '
    'sans-serif';

/// Draws [emoji] in the middle of a square of [side] pixels.
void _draw(String emoji, int side, double size) {
  _canvas
    ..width =
        side // This also wipes it.
    ..height = side;
  _font(size);
  var m = _pen.measureText(emoji);
  final wide = m.actualBoundingBoxLeft + m.actualBoundingBoxRight;
  final high = m.actualBoundingBoxAscent + m.actualBoundingBoxDescent;
  final most = max(wide, high);
  if (most > side) {
    _font(size * side / most);
    m = _pen.measureText(emoji);
  }
  _pen
    ..fillStyle = '#f0f'.toJS
    ..fillText(
      emoji,
      (side + m.actualBoundingBoxLeft - m.actualBoundingBoxRight) / 2,
      (side + m.actualBoundingBoxAscent - m.actualBoundingBoxDescent) / 2,
    );
}

final _known = <String, bool>{};

/// Whether the device has [emoji]. One it doesn't have shows as a box or as
/// letters, in the colour of the pen, or as several emojis.
bool phoneHas(String emoji) => _known[emoji] ??= _has(emoji);

bool _has(String emoji) {
  _font(20);
  if (_pen.measureText(emoji).width >
      _pen.measureText('\u{1f600}').width * 1.5) {
    return false;
  }
  _draw(emoji, 24, 20);
  final dots = _pen.getImageData(0, 0, 24, 24).data.toDart;
  for (var i = 0; i < dots.length; i += 4) {
    final pen = dots[i] > 190 && dots[i + 1] < 60 && dots[i + 2] > 190;
    if (dots[i + 3] > 200 && !pen) return true;
  }
  return false;
}

/// The pictures used last, so that they are there at once the next time.
final _pictures = <(String, int), ui.Image>{};
const _most = 200;

/// One emoji, as a picture drawn by the browser.
class PhoneEmoji extends StatefulWidget {
  const PhoneEmoji(this.emoji, {super.key, required this.size});
  final String emoji;
  final double size;
  @override
  State<PhoneEmoji> createState() => _PhoneEmojiState();
}

class _PhoneEmojiState extends State<PhoneEmoji> {
  (String, int)? _shown;
  ui.Image? _picture;

  double get _side => widget.size * 1.2;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(PhoneEmoji old) {
    super.didUpdateWidget(old);
    _load();
  }

  void _load() {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final wanted = (widget.emoji, (_side * ratio).ceil());
    if (wanted == _shown) return;
    _shown = wanted;
    _picture?.dispose();
    _picture = null;
    if (_pictures.remove(wanted) case final kept?) {
      _pictures[wanted] = kept; // Last again.
      _picture = kept.clone();
    } else {
      unawaited(_make(wanted, widget.size * ratio));
    }
  }

  Future<void> _make((String, int) wanted, double size) async {
    final (emoji, side) = wanted;
    _draw(emoji, side, size);
    // Copies the canvas before it returns, so the next one can be drawn.
    final picture = await ui_web.createImageFromTextureSource(
      _canvas,
      width: side,
      height: side,
    );
    _pictures.remove(wanted)?.dispose();
    _pictures[wanted] = picture;
    if (_pictures.length > _most) {
      _pictures.remove(_pictures.keys.first)!.dispose();
    }
    if (mounted && _shown == wanted) {
      setState(() => _picture = picture.clone());
    }
  }

  @override
  void dispose() {
    _picture?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: _side,
    child: RawImage(
      image: _picture,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    ),
  );
}
