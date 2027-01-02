import 'dart:math';

import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/models.dart';
import '../data/money.dart';
import 'money_sheet.dart';
import 'scope.dart';
import 'sides.dart';
import 'widgets.dart';
import 'win.dart';

double _level(Jar jar, int saved) =>
    jar.target == 0 ? 0 : (saved / jar.target).clamp(0.0, 1.0);

String _toGo(Jar jar, int saved) => saved < jar.target
    ? tr('{money} to go', {'money': rm(jar.target - saved)})
    : tr('You reached your goal!');

/// One jar fills the screen. With more, they are listed and [open] is the one
/// being looked at.
class SavingsScreen extends StatelessWidget {
  const SavingsScreen({super.key, required this.open, required this.onOpen});
  final String? open;
  final ValueChanged<String?> onOpen;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final book = scope.data.book;
    final jars = book.openJars.toList();
    void add() => openSheet(context, const JarSheet());
    if (jars.isEmpty) {
      return Screen(
        bottom: BigButton(
          tr('Start a savings jar'),
          colour: p.theirs,
          ink: p.onTheirs,
          onTap: add,
        ),
        children: [
          Text(tr('What are you saving for?'), style: big(34)),
          const SizedBox(height: 10),
          Quiet(
            tr(
              'Pick a goal and pour money in when you can. Money in the jar is set aside, not spent.',
            ),
            size: 17,
          ),
          SizedBox(
            height: 380,
            child: CustomPaint(painter: _JarPainter(p.card, p.mine, p.ink)),
          ),
        ],
      );
    }
    if (jars.length == 1) {
      return _JarView(jars.single, key: ValueKey(jars.single.id), onAdd: add);
    }
    if (jars.where((j) => j.id == open).firstOrNull case final jar?) {
      return _JarView(jar, key: ValueKey(jar.id), onBack: () => onOpen(null));
    }
    return Screen(
      bottom: BigButton(
        tr('Add a jar'),
        colour: p.theirs,
        ink: p.onTheirs,
        onTap: add,
      ),
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            rm(jars.fold(0, (sum, j) => sum + book.saved(j))),
            style: big(46),
          ),
        ),
        const SizedBox(height: 6),
        Quiet(tr('set aside in your jars'), size: 18),
        const SizedBox(height: 20),
        for (final jar in jars)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _JarCard(jar, onTap: () => onOpen(jar.id)),
          ),
      ],
    );
  }
}

class _JarCard extends StatelessWidget {
  const _JarCard(this.jar, {required this.onTap});
  final Jar jar;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final saved = scope.data.book.saved(jar);
    return Tap(
      onTap: onTap,
      colour: p.card,
      padding: const EdgeInsets.fromLTRB(14, 12, 20, 12),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            height: 72,
            child: CustomPaint(
              painter: _JarPainter(
                p.back,
                p.mine,
                p.ink,
                level: _level(jar, saved),
                stroke: 16,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    text: jar.name,
                    children: [
                      if (scope.data.isShared(jar))
                        const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: SharedMark(size: 17),
                          ),
                        ),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Quiet(_toGo(jar, saved)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(amount(saved), style: big(23)),
        ],
      ),
    );
  }
}

/// One jar, with its water.
class _JarView extends StatefulWidget {
  const _JarView(this.jar, {super.key, this.onBack, this.onAdd});
  final Jar jar;
  final VoidCallback? onBack, onAdd;
  @override
  State<_JarView> createState() => _JarViewState();
}

class _JarViewState extends State<_JarView> with TickerProviderStateMixin {
  late final _wave = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );
  late final _pour = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
    value: 1,
  );
  var _still = false;

  /// What is in the jar, and what was in it before the last change.
  int? _saved;
  var _before = 0;

  /// Set when the last pour filled it, to celebrate once it is in.
  var _filled = false;

  bool get _out => _before > (_saved ?? 0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _wave.stop();
    } else if (!_wave.isAnimating) {
      _wave.repeat();
    }
    final now = Scope.of(context).data.book.saved(widget.jar);
    final last = _saved;
    _saved = now;
    if (last == null || last == now) return;
    _before = last;
    void done() {
      if (!mounted || !_filled) return;
      _filled = false;
      showGoal(context, widget.jar.name);
    }

    if (_still) {
      _pour.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) => done());
    } else {
      _pour.forward(from: 0).then((_) => done());
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    _pour.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final data = scope.data;
    final jar = widget.jar;
    final saved = data.book.saved(jar);
    final left = jar.target - saved;

    void pour() => openSheet(
      context,
      MoneySheet(
        title: tr('Pour money in'),
        walletLabel: tr('From which wallet?'),
        button: tr('Pour'),
        fromWallet: true,
        note: tr(
          'It is set aside for your goal, so it does not count as spending.',
        ),
        onSave: (sen, wallet) {
          _filled = saved < jar.target && saved + sen >= jar.target;
          final undo = data.pour(jar, sen, wallet);
          return (
            text: tr('{money} poured in', {'money': rm(sen)}),
            undo: undo,
          );
        },
      ),
    );

    final page = Padding(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (widget.onBack != null)
                IconButton(
                  tooltip: tr('All jars'),
                  onPressed: widget.onBack,
                  icon: Icon(Icons.arrow_back_rounded, color: p.ink),
                ),
              Expanded(
                child: Text(
                  jar.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: big(34),
                ),
              ),
              LinkButton(
                tr('Edit goal'),
                onTap: () => openSheet(context, JarSheet(edit: jar)),
              ),
            ],
          ),
          Quiet(
            data.isShared(jar)
                ? '${_toGo(jar, saved)} · ${tr('Shared')}'
                : _toGo(jar, saved),
            size: 18,
          ),
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 260),
              child: AnimatedBuilder(
                animation: Listenable.merge([_wave, _pour]),
                builder: (context, _) {
                  final moving = _pour.isAnimating;
                  final run = _pour.value;
                  final t = !moving
                      ? 1.0
                      : _out
                      // The panel closes first.
                      ? const Interval(
                          0.12,
                          0.6,
                          curve: Curves.easeInOut,
                        ).transform(run)
                      : Curves.easeInOut.transform(run);
                  final from = _level(jar, _before), to = _level(jar, saved);
                  // Whole ringgit on the way, so the cents don't flicker.
                  final shown = t == 1
                      ? saved
                      : (_before + (saved - _before) * t) ~/ 100 * 100;
                  return CustomPaint(
                    painter: _JarPainter(
                      p.card,
                      p.mine,
                      p.ink,
                      level: from + (to - from) * t,
                      phase: _still ? 0 : _wave.value,
                      pouring: moving && !_out && run < 0.9,
                      out: moving && _out ? run : null,
                      coin: p.theirs,
                    ),
                    child: Align(
                      alignment: const Alignment(0, 0.35),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: p.back,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              rm(shown),
                              semanticsLabel: rm(saved),
                              style: big(32),
                            ),
                            Text(
                              tr('of {money}', {'money': amount(jar.target)}),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (left > 0)
            BigButton(
              tr('Pour money in'),
              colour: p.theirs,
              ink: p.onTheirs,
              onTap: pour,
            )
          else
            BigButton(
              tr('Empty the jar'),
              colour: p.theirs,
              ink: p.onTheirs,
              onTap: saved > 0
                  ? () => _takeOut(context, jar, saved, finish: true)
                  : () => data.finishJar(jar),
            ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 20,
            children: [
              if (saved > 0 && left > 0)
                LinkButton(
                  tr('Take money out'),
                  onTap: () => _takeOut(context, jar, saved),
                ),
              if (widget.onAdd case final add?)
                LinkButton(tr('Add another jar'), onTap: add),
            ],
          ),
        ],
      ),
    );
    // With large text on a small phone, it scrolls.
    return CustomScrollView(
      slivers: [SliverFillRemaining(hasScrollBody: false, child: page)],
    );
  }

  void _takeOut(
    BuildContext context,
    Jar jar,
    int saved, {
    bool finish = false,
  }) {
    final data = Scope.of(context).data;
    openSheet(
      context,
      MoneySheet(
        title: finish ? tr('Empty the jar') : tr('Take money out'),
        walletLabel: tr('Into which wallet?'),
        button: finish ? tr('Move it and finish') : tr('Take out'),
        start: finish ? saved : null,
        max: saved,
        note: finish
            ? tr('The money goes back to your wallet, ready for {name}.', {
                'name': jar.name,
              })
            : tr('It goes back to your wallet.'),
        onSave: (sen, wallet) {
          final undo = data.takeOut(jar, sen, wallet);
          if (finish && sen == saved) {
            final reopen = data.finishJar(jar);
            return (
              text: tr('{name} is done', {'name': jar.name}),
              undo: () {
                reopen();
                undo();
              },
            );
          }
          return (
            text: tr('{money} taken out', {'money': rm(sen)}),
            undo: undo,
          );
        },
      ),
    );
  }
}

class JarSheet extends StatefulWidget {
  const JarSheet({super.key, this.edit});
  final Jar? edit;
  @override
  State<JarSheet> createState() => _JarSheetState();
}

class _JarSheetState extends State<JarSheet> {
  final _name = TextEditingController();
  final _target = TextEditingController();

  /// Private or shared, once it is changed here.
  bool? _shared;

  @override
  void initState() {
    super.initState();
    if (widget.edit case final jar?) {
      _name.text = jar.name;
      _target.text = amount(jar.target);
    }
    _name.addListener(() => setState(() {}));
    _target.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final sen = parseSen(_target.text) ?? 0;
    final edit = widget.edit;
    final now = edit != null && scope.data.isShared(edit);
    return SheetFrame(
      title: tr('Your goal'),
      edits: (_name.text, _target.text, _shared),
      children: [
        Field(
          tr('What are you saving for?'),
          _name,
          hint: tr('Langkawi trip'),
          autofocus: edit == null,
          saved: edit != null,
        ),
        Field(
          tr('How much do you need? (RM)'),
          _target,
          hint: '0',
          money: true,
          saved: edit != null,
        ),
        if (edit != null || scope.data.family.inside)
          SidePick(
            of: edit,
            shared: _shared ?? now,
            onPick: (to) => setState(() => _shared = to == now ? null : to),
          ),
        BigButton(
          tr('Save goal'),
          colour: p.mine,
          ink: p.onMine,
          onTap: sen == 0 || _name.text.trim().isEmpty
              ? null
              : () {
                  final data = scope.data;
                  final undo = data.saveJar(
                    _name.text,
                    sen,
                    edit: edit,
                    share: _shared ?? false,
                  );
                  final saved = data.book.jars
                      .where((j) => j.id == edit?.id)
                      .firstOrNull;
                  final back = saved == null
                      ? null
                      : changeSide(data, saved, share: _shared ?? now);
                  Navigator.pop(context);
                  scope.notice.show(
                    back == null
                        ? tr('Goal saved')
                        : _shared!
                        ? tr('{name} is shared now', {'name': saved!.name})
                        : tr('{name} is private now', {'name': saved!.name}),
                    () {
                      back?.call();
                      undo();
                    },
                  );
                },
        ),
        if (edit != null)
          if (scope.data.book.saved(edit) == 0)
            Center(
              child: LinkButton(
                tr('Remove this jar'),
                onTap: () {
                  final undo = scope.data.finishJar(edit);
                  Navigator.pop(context);
                  scope.notice.show(tr('Jar removed'), undo);
                },
              ),
            )
          else
            Quiet(tr('To remove this jar, take its money out first.')),
      ],
    );
  }
}

class _JarPainter extends CustomPainter {
  _JarPainter(
    this.glass,
    this.water,
    this.line, {
    this.level = 0,
    this.phase = 0,
    this.pouring = false,
    this.stroke = 7,
    this.out,
    this.coin,
  });
  final Color glass, water, line;

  /// How far taking money out is, from 0 to 1, and the colour of its coins.
  final double? out;
  final Color? coin;
  final double level, phase, stroke;
  final bool pouring;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 354 by 500 board, then fitted to the space.
    final scale = min(size.width / 354, size.height / 500);
    canvas
      ..translate(
        (size.width - 354 * scale) / 2,
        (size.height - 500 * scale) / 2,
      )
      ..scale(scale);
    Path outline() => Path()
      ..moveTo(272, 88)
      ..cubicTo(304, 98, 318, 118, 318, 148)
      ..lineTo(318, 436)
      ..quadraticBezierTo(318, 482, 272, 482)
      ..lineTo(82, 482)
      ..quadraticBezierTo(36, 482, 36, 436)
      ..lineTo(36, 148)
      ..cubicTo(36, 118, 50, 98, 82, 88);
    final fill = Paint()..color = water;
    canvas
      ..save()
      ..clipPath(outline()..close())
      ..drawRect(const Rect.fromLTWH(0, 0, 354, 500), Paint()..color = glass);
    if (level > 0 || pouring) {
      final top = 478 - 345 * level;
      if (pouring) canvas.drawRect(Rect.fromLTRB(167, 0, 187, top + 8), fill);
      final surface = Path()..moveTo(0, 500);
      // It sloshes from side to side, less and less.
      final tilt = out == null
          ? 0.0
          : 26 * min(1, out! * 5) * (1 - out!) * sin(out! * 5 * pi);
      for (var x = 0.0; x <= 354; x += 4) {
        surface.lineTo(
          x,
          top + 7 * sin((x / 130 + phase) * 2 * pi) + tilt * (x - 177) / 141,
        );
      }
      canvas.drawPath(
        surface
          ..lineTo(354, 500)
          ..close(),
        fill,
      );
    }
    canvas.restore();
    if (pouring) {
      canvas.drawRRect(
        RRect.fromLTRBR(167, 0, 187, 92, const Radius.circular(10)),
        fill,
      );
    }
    canvas.drawPath(
      outline(),
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
    if (out != null) _coins(canvas, out!);
  }

  /// One after the other they jump out of the water and over the rim.
  void _coins(Canvas canvas, double t) {
    for (var i = 0; i < 8; i++) {
      final own = ((t - 0.1 - i * 0.055) / 0.42).clamp(0.0, 1.0);
      if (own == 0 || own == 1) continue;
      final start = Offset(177 + (i % 3 - 1) * 34, 470 - 345 * level);
      final side = (i.isEven ? 1 : -1) * (26 + i * 11.0);
      // Straight up through the neck, and to the side once it is out.
      final aside = max(0, own - 0.35) / 0.65;
      final at = Offset(
        start.dx + side * aside,
        start.dy +
            (20 - start.dy) * sin(pi * min(own, 0.75) / 1.5) +
            260 * pow(max(0, own - 0.6), 2),
      );
      final face = Rect.fromCenter(
        center: at,
        width: 34 * (0.3 + 0.7 * cos(own * 8 + i).abs()),
        height: 34,
      );
      final fade = min(1.0, min(own * 8, (1 - own) * 4));
      canvas
        ..drawOval(face, Paint()..color = coin!.withValues(alpha: fade))
        ..drawOval(
          face,
          Paint()
            ..color = line.withValues(alpha: fade)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5,
        );
    }
  }

  @override
  bool shouldRepaint(_JarPainter old) =>
      old.level != level ||
      old.phase != phase ||
      old.pouring != pouring ||
      old.out != out ||
      old.glass != glass ||
      old.water != water ||
      old.line != line;
}
