/// Picking any colour, with the chat in it while choosing.
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../data/language.dart';
import 'palette.dart';
import 'widgets.dart';

/// A spend and its reply, in the colours of [look].
class ChatSample extends StatelessWidget {
  const ChatSample(this.look, {super.key});
  final Palette look;
  @override
  Widget build(BuildContext context) {
    Widget bubble(String text, Color colour, Color ink, {required bool mine}) {
      const round = Radius.circular(20), sharp = Radius.circular(6);
      final edge = look.edgeOf(colour);
      return Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: colour,
            border: edge == null ? null : Border.all(color: edge),
            borderRadius: BorderRadius.only(
              topLeft: round,
              topRight: round,
              bottomLeft: mine ? round : sharp,
              bottomRight: mine ? sharp : round,
            ),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: ink,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: look.back,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: look.quiet.withValues(alpha: 0.35)),
      ),
      child: Column(
        spacing: 8,
        children: [
          bubble(tr('Lunch 18'), look.mine, look.onMine, mine: true),
          bubble(
            tr('RM 482 left for Eating out'),
            look.theirs,
            look.onTheirs,
            mine: false,
          ),
        ],
      ),
    );
  }
}

class ColourSheet extends StatefulWidget {
  const ColourSheet({
    super.key,
    required this.title,
    required this.start,
    required this.look,
    required this.onPick,
  });
  final String title;
  final Color start;

  /// How the app looks with a colour.
  final Palette Function(Color) look;
  final ValueChanged<Color> onPick;
  @override
  State<ColourSheet> createState() => _ColourSheetState();
}

class _ColourSheetState extends State<ColourSheet> {
  // Kept apart from the colour, because black and grey have no hue.
  late var _hsv = HSVColor.fromColor(widget.start);
  late final _code = TextEditingController(text: writeColour(widget.start))
    ..addListener(_typed);

  Color get _colour => _hsv.toColor();

  void _typed() {
    final typed = readColour(_code.text);
    setState(() {
      if (typed == null || writeColour(_colour) == writeColour(solid(typed))) {
        return;
      }
      final now = HSVColor.fromColor(solid(typed));
      _hsv = now.saturation == 0 ? now.withHue(_hsv.hue) : now;
    });
  }

  HSVColor _lighter(int by) =>
      _hsv.withValue((_hsv.value + by / 20).clamp(0, 1));
  HSVColor _further(int by) => _hsv.withHue((_hsv.hue + by * 10) % 360);

  void _move(HSVColor to) {
    _hsv = to;
    _code.text = writeColour(_colour);
    setState(() {});
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final valid = readColour(_code.text) != null;
    final look = widget.look(_colour);
    return SheetFrame(
      title: widget.title,
      edits: writeColour(_colour),
      children: [
        ChatSample(look),
        _Pad(
          label: tr('Shade'),
          value: (by) =>
              '${(_hsv.saturation * 100).round()}%, '
              '${(_lighter(by).value * 100).round()}%',
          height: 170,
          at: Offset(_hsv.saturation, 1 - _hsv.value),
          colour: _colour,
          layers: [
            LinearGradient(
              colors: [
                Colors.white,
                HSVColor.fromAHSV(1, _hsv.hue, 1, 1).toColor(),
              ],
            ),
            const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x00000000), Color(0xFF000000)],
            ),
          ],
          onMove: (at) =>
              _move(_hsv.withSaturation(at.dx).withValue(1 - at.dy)),
          onStep: (by) => _move(_lighter(by)),
        ),
        _Pad(
          label: tr('Hue'),
          value: (by) => '${_further(by).hue.round()}°',
          height: 48,
          at: Offset(_hsv.hue / 360, 0.5),
          colour: HSVColor.fromAHSV(1, _hsv.hue, 1, 1).toColor(),
          layers: [
            LinearGradient(
              colors: [
                for (var h = 0; h <= 360; h += 60)
                  HSVColor.fromAHSV(1, h.toDouble(), 1, 1).toColor(),
              ],
            ),
          ],
          onMove: (at) => _move(_hsv.withHue(at.dx * 360)),
          onStep: (by) => _move(_further(by)),
        ),
        Field(tr('Colour code'), _code, saved: true),
        if (!valid) Quiet(tr('Type six letters or numbers, such as 2450E0.')),
        BigButton(
          tr('Use this colour'),
          colour: look.mine,
          ink: look.onMine,
          onTap: valid
              ? () {
                  final picked = _colour;
                  Navigator.pop(context);
                  widget.onPick(picked);
                }
              : null,
        ),
      ],
    );
  }
}

/// A surface to slide a finger over. [at] goes from 0 to 1 both ways.
class _Pad extends StatelessWidget {
  const _Pad({
    required this.label,
    required this.value,
    required this.height,
    required this.at,
    required this.colour,
    required this.layers,
    required this.onMove,
    required this.onStep,
  });
  final String label;

  /// What a screen reader says, now or after a step.
  final String Function(int by) value;
  final double height;
  final Offset at;
  final Color colour;
  final List<Gradient> layers;
  final ValueChanged<Offset> onMove;

  /// One step up or down, for a screen reader.
  final ValueChanged<int> onStep;

  static const _thumb = 30.0;

  @override
  Widget build(BuildContext context) {
    final round = BorderRadius.circular(20);
    return Semantics(
      slider: true,
      label: label,
      value: value(0),
      increasedValue: value(1),
      decreasedValue: value(-1),
      onIncrease: () => onStep(1),
      onDecrease: () => onStep(-1),
      child: LayoutBuilder(
        builder: (context, box) {
          // The thumb stays inside, also in the corners.
          const edge = _thumb / 2 + 3;
          final wide = box.maxWidth - edge * 2;
          final high = height - edge * 2;
          void move(Offset p) => onMove(
            Offset(
              ((p.dx - edge) / wide).clamp(0, 1),
              ((p.dy - edge) / high).clamp(0, 1),
            ),
          );
          return RawGestureDetector(
            // Takes the finger at once, before the sheet scrolls or closes.
            gestures: {
              EagerGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                    EagerGestureRecognizer.new,
                    (_) {},
                  ),
            },
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) {
                // The keyboard would cover what is being chosen.
                FocusManager.instance.primaryFocus?.unfocus();
                move(e.localPosition);
              },
              onPointerMove: (e) => move(e.localPosition),
              child: SizedBox(
                height: height,
                child: Stack(
                  children: [
                    for (final layer in layers)
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: layer,
                            borderRadius: round,
                          ),
                        ),
                      ),
                    Positioned(
                      left: edge + at.dx * wide - _thumb / 2,
                      top: edge + at.dy * high - _thumb / 2,
                      child: Container(
                        width: _thumb,
                        height: _thumb,
                        decoration: BoxDecoration(
                          color: colour,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: const [
                            BoxShadow(color: Color(0x66000000), blurRadius: 3),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
