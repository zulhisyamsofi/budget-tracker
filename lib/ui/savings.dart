import 'dart:math';

import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/money.dart';
import 'money_sheet.dart';
import 'scope.dart';
import 'widgets.dart';
import 'win.dart';

class SavingsScreen extends StatefulWidget {
  const SavingsScreen({super.key});
  @override
  State<SavingsScreen> createState() => _SavingsScreenState();
}

class _SavingsScreenState extends State<SavingsScreen>
    with TickerProviderStateMixin {
  late final _wave = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );
  late final _pour = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
    value: 1,
  );
  double _from = 0;
  var _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _wave.stop();
    } else if (!_wave.isAnimating) {
      _wave.repeat();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    _pour.dispose();
    super.dispose();
  }

  double _level(Jar jar, int saved) =>
      jar.target == 0 ? 0 : (saved / jar.target).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final data = scope.data;
    final jar = data.book.jar;
    if (jar == null) {
      return Screen(
        bottom: BigButton(
          'Start a savings jar',
          colour: p.theirs,
          ink: p.onTheirs,
          onTap: () => openSheet(context, const JarSheet()),
        ),
        children: [
          Text('What are you saving for?', style: big(34)),
          const SizedBox(height: 10),
          const Quiet(
            'Pick a goal and pour money in when you can. Money in the jar is '
            'set aside, not spent.',
            size: 17,
          ),
          SizedBox(
            height: 380,
            child: CustomPaint(painter: _JarPainter(p.card, p.mine, p.ink)),
          ),
        ],
      );
    }
    final saved = data.book.saved(jar);
    final left = jar.target - saved;

    void pour() => openSheet(
      context,
      MoneySheet(
        title: 'Pour money in',
        walletLabel: 'From which wallet?',
        button: 'Pour',
        fromWallet: true,
        note:
            'It is set aside for your goal, so it does not count as spending.',
        onSave: (sen, wallet) {
          _from = _level(jar, saved);
          final undo = data.pour(jar, sen, wallet);
          final filled = saved < jar.target && saved + sen >= jar.target;
          void done() {
            if (!mounted) return;
            if (filled) showGoal(this.context, jar.name);
          }

          if (_still) {
            WidgetsBinding.instance.addPostFrameCallback((_) => done());
          } else {
            _pour.forward(from: 0).then((_) => done());
          }
          return (text: '${rm(sen)} poured in', undo: undo);
        },
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  jar.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: big(34),
                ),
              ),
              LinkButton(
                'Edit goal',
                onTap: () => openSheet(context, const JarSheet()),
              ),
            ],
          ),
          Quiet(
            left > 0 ? '${rm(left)} to go' : 'You reached your goal!',
            size: 18,
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: Listenable.merge([_wave, _pour]),
              builder: (context, _) {
                final to = _level(jar, saved);
                final t = Curves.easeInOut.transform(_pour.value);
                return CustomPaint(
                  painter: _JarPainter(
                    p.card,
                    p.mine,
                    p.ink,
                    level: _pour.isAnimating ? _from + (to - _from) * t : to,
                    phase: _still ? 0 : _wave.value,
                    pouring: _pour.isAnimating && _pour.value < 0.9,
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
                          Text(rm(saved), style: big(32)),
                          Text('of ${amount(jar.target)}'),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          if (left > 0)
            BigButton(
              'Pour money in',
              colour: p.theirs,
              ink: p.onTheirs,
              onTap: pour,
            )
          else
            BigButton(
              'Start a new goal',
              colour: p.theirs,
              ink: p.onTheirs,
              onTap: saved > 0
                  ? () => _takeOut(context, jar, saved, finish: true)
                  : () => data.finishJar(jar),
            ),
          if (saved > 0 && left > 0)
            Center(
              child: LinkButton(
                'Take money out',
                onTap: () => _takeOut(context, jar, saved),
              ),
            ),
        ],
      ),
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
        title: finish ? 'Empty the jar' : 'Take money out',
        walletLabel: 'Into which wallet?',
        button: finish ? 'Move it and finish' : 'Take out',
        start: finish ? saved : null,
        max: saved,
        note: finish
            ? 'The money goes back to your wallet, ready for ${jar.name}.'
            : 'It goes back to your wallet.',
        onSave: (sen, wallet) {
          final undo = data.takeOut(jar, sen, wallet);
          if (finish && sen == saved) {
            final reopen = data.finishJar(jar);
            return (
              text: '${jar.name} is done',
              undo: () {
                reopen();
                undo();
              },
            );
          }
          return (text: '${rm(sen)} taken out', undo: undo);
        },
      ),
    );
  }
}

class JarSheet extends StatefulWidget {
  const JarSheet({super.key});
  @override
  State<JarSheet> createState() => _JarSheetState();
}

class _JarSheetState extends State<JarSheet> {
  final _name = TextEditingController();
  final _target = TextEditingController();

  @override
  void initState() {
    super.initState();
    final jar = context.getInheritedWidgetOfExactType<Scope>()!.data.book.jar;
    if (jar != null) {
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
    return SheetFrame(
      title: 'Your goal',
      children: [
        Field(
          'What are you saving for?',
          _name,
          hint: 'Langkawi trip',
          autofocus: true,
        ),
        Field('How much do you need? (RM)', _target, hint: '0', money: true),
        BigButton(
          'Save goal',
          colour: p.mine,
          ink: p.onMine,
          onTap: sen == 0 || _name.text.trim().isEmpty
              ? null
              : () {
                  final undo = scope.data.saveJar(_name.text, sen);
                  Navigator.pop(context);
                  scope.notice.show('Goal saved', undo);
                },
        ),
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
  });
  final Color glass, water, line;
  final double level, phase;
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
      for (var x = 0.0; x <= 354; x += 4) {
        surface.lineTo(x, top + 7 * sin((x / 130 + phase) * 2 * pi));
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
        ..strokeWidth = 7,
    );
  }

  @override
  bool shouldRepaint(_JarPainter old) =>
      old.level != level ||
      old.phase != phase ||
      old.pouring != pouring ||
      old.glass != glass ||
      old.water != water ||
      old.line != line;
}
