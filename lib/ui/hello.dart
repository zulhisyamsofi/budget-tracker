import 'dart:async';

import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../data/money_replies.dart';
import 'chat_motion.dart';
import 'home.dart';
import 'motion.dart';

/// Something a person tells Chat, and what it answers.
typedef Chat = ({String title, String? value, String answer});

/// Shows what Chat can do, one after another. With budgets of RM 500, 300 and
/// 200 for Eating out, Transport and Fun, a goal of RM 5,000 and RM 1,078 in
/// the bank, the real Chat answers just this. A test checks that.
List<Chat> get helloChats => [
  (
    title: tr('Lunch'),
    value: amount(1800),
    answer:
        '${tr('Done. {name} still has {money} left.', {'name': tr('Eating out'), 'money': rm(48200)})} 🍜',
  ),
  (
    title: tr('Petrol'),
    value: amount(6000),
    answer:
        '${tr('Noted! That leaves {money} for {name}.', {'name': tr('Transport'), 'money': rm(24000)})} 🚗',
  ),
  (
    title: tr('How much is left for food?'),
    value: null,
    answer: tr('{name} has {money} left of {plan}, {days}. 👌', {
      'name': tr('Eating out'),
      'money': rm(48200),
      'plan': rm(50000),
      'days': tr('with {count} days to go', {'count': 8}),
    }),
  ),
  (
    title: tr('Salary'),
    value: '+${amount(500000)}',
    answer: tr('Nice! {name} now has {money}. 🎉', {
      'name': tr('Bank'),
      'money': rm(600000),
    }),
  ),
  (
    title: tr('Save 200 for Japan'),
    value: null,
    answer: tr('Nice! {money} into {name}. {left} to go. 💪', {
      'name': 'Japan',
      'money': rm(20000),
      'left': rm(480000),
    }),
  ),
  (
    title: tr('Can I afford a movie for 40?'),
    value: null,
    answer: tr('Yes! {name} would still have {money} left. 😋', {
      'name': tr('Fun'),
      'money': rm(16000),
    }),
  ),
  (
    title: moneyTitle(Kind.lend, person: 'Ali'),
    value: amount(5000),
    answer: tr('Noted! {who} owes you {money}. I’ll remember it. 👌', {
      'who': 'Ali',
      'money': rm(5000),
    }),
  ),
];

/// A talk that goes on and on through [helloChats]. It takes the space it is
/// given: new messages push the old ones out at the top.
class HelloTalk extends StatefulWidget {
  const HelloTalk({super.key});
  @override
  State<HelloTalk> createState() => _HelloTalkState();
}

class _HelloTalkState extends State<HelloTalk> {
  /// More than fit on any phone, so none is seen to go.
  static const _kept = 8;

  /// Someone writes, the app types, and it answers. Counts on for ever.
  var _beat = -1;
  Timer? _next;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _next?.cancel();
    if (isStill(context)) return;
    _wait();
  }

  void _wait() {
    _next = Timer(
      Duration(
        milliseconds: _beat < 0
            ? 300
            : switch (_beat % 3) {
                0 => 800,
                1 => 900,
                // Time to read it.
                _ => 2100,
              },
      ),
      () {
        setState(() => _beat++);
        _wait();
      },
    );
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  Widget _mine(Chat chat) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Bubble(mine: true, title: chat.title, value: chat.value),
  );

  Widget _answer(Chat chat) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Bubble(mine: false, text: chat.answer),
  );

  @override
  Widget build(BuildContext context) {
    final chats = helloChats;
    final still = isStill(context);
    final now = _beat < 0 ? -1 : _beat ~/ 3;
    // Without motion, the first two stand there as an example.
    final lines = still
        ? [
            for (final chat in chats.take(2)) ...[_mine(chat), _answer(chat)],
          ]
        : [
            for (var i = now < _kept ? 0 : now - _kept + 1; i <= now; i++) ...[
              SpringUp(
                'mine',
                key: ValueKey('mine $i'),
                child: _mine(chats[i % chats.length]),
              ),
              if (_beat > i * 3)
                SpringUp(
                  _beat == i * 3 + 1 ? 'types' : 'answers',
                  key: ValueKey('answer $i'),
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topLeft,
                    clipBehavior: Clip.none,
                    child: _beat == i * 3 + 1
                        ? const Padding(
                            padding: EdgeInsets.only(top: 10),
                            child: TypingDots(),
                          )
                        : _answer(chats[i % chats.length]),
                  ),
                ),
            ],
          ];
    final first = chats.first;
    return Semantics(
      // Read once, as an example. The rest would never stop talking.
      label: '${first.title} ${first.value}. ${first.answer}',
      child: ExcludeSemantics(
        child: IgnorePointer(
          child: ShaderMask(
            // Old messages fade away below the top edge.
            blendMode: BlendMode.dstIn,
            shaderCallback: (box) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x00000000), Color(0xFF000000)],
            ).createShader(Rect.fromLTWH(0, 0, box.width, 48)),
            child: Stack(
              children: [
                // What a small phone keeps free for it.
                const SizedBox(height: 148, width: double.infinity),
                Positioned(
                  left: 0,
                  right: 0,
                  // Room to spring up from.
                  bottom: 28,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: lines,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
