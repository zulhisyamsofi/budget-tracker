import 'package:flutter/material.dart';

import '../data/clean.dart';
import '../data/ideas.dart';
import '../data/language.dart';
import '../data/models.dart';
import '../data/money.dart';
import 'chat_motion.dart';
import 'home.dart';
import 'motion.dart';
import 'nudges.dart';
import 'scope.dart';
import 'widgets.dart';

/// A question under the newest record that leads to another part of the app.
class IdeaView extends StatefulWidget {
  const IdeaView(
    this.idea,
    this.entry, {
    super.key,
    required this.onGo,
    required this.wait,
  });
  final Idea idea;
  final Entry entry;

  /// Opens the page it is about.
  final ValueChanged<Idea> onGo;

  /// The reply to the record is still being typed.
  final bool wait;
  @override
  State<IdeaView> createState() => _IdeaViewState();
}

class _IdeaViewState extends State<IdeaView> {
  late final _delay = Duration(milliseconds: widget.wait ? 1900 : 0);

  /// Its room opens when it shows, so the messages above don't jump early.
  late final _arrival = widget.wait
      ? Arrival(Fresh.message, delay: _delay)
      : null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scope.of(context).data.noteIdea(widget.idea, widget.entry);
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context).data;
    final entry = widget.entry;
    final (question, yes, no) = switch (widget.idea) {
      Idea.split => (
        tr('That’s a big one! Did you pay for someone else too?'),
        tr('Yes, they owe me'),
        tr('No, all mine'),
      ),
      Idea.savings when entry.kind == Kind.income => (
        tr(
          'Want to put a little of it aside, for something you’ve been wanting?',
        ),
        tr('Show me savings'),
        tr('Not now'),
      ),
      Idea.savings => (
        tr(
          'You’re keeping this up so well! 👏 Is there something you’re saving for?',
        ),
        tr('Show me savings'),
        tr('Not now'),
      ),
      Idea.family => (
        tr(
          'Do you share this with someone at home? You can keep one budget together, and your own wallets stay private.',
        ),
        tr('Show me how'),
        tr('No, just me'),
      ),
      Idea.wallets => (
        tr(
          'Want me to keep count of your wallets too? Just tell me roughly what you have now.',
        ),
        tr('Okay, let’s do it'),
        tr('Not now'),
      ),
      Idea.history => (
        tr('Curious where it all goes? 👀 I’ve kept everything by month.'),
        tr('Show me'),
        tr('Not now'),
      ),
    };
    return Grow(
      arrival: _arrival,
      child: Rise(
        delay: _delay,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Bubble(mine: false, text: question),
              Answers(
                yes: yes,
                onYes: () => switch (widget.idea) {
                  Idea.split => openSheet(context, SplitSheet(entry)),
                  Idea.wallets => openSheet(context, const FirstAmountsSheet()),
                  final idea => widget.onGo(idea),
                },
                no: no,
                onNo: () => data.noToIdea(widget.idea),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Who owes a part of [spend], and how much.
class SplitSheet extends StatefulWidget {
  const SplitSheet(this.spend, {super.key});
  final Entry spend;
  @override
  State<SplitSheet> createState() => _SplitSheetState();
}

class _SplitSheetState extends State<SplitSheet> {
  late final _person = TextEditingController()
    ..addListener(() => setState(() {}));
  late final _amount = TextEditingController()
    ..addListener(() => setState(() {}));

  @override
  void dispose() {
    _person.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final spend = widget.spend;
    final person = cleanText(_person.text).trim();
    final sen = parseSen(_amount.text) ?? 0;
    final fits = sen > 0 && sen < spend.sen;
    return SheetFrame(
      title: tr('Who owes you?'),
      edits: (_person.text, _amount.text),
      children: [
        Field(tr('Who?'), _person, hint: tr('Name'), autofocus: true),
        Field(tr('Their part (RM)'), _amount, hint: '0', money: true),
        Quiet(
          sen >= spend.sen
              ? tr('It has to be less than the {money} you paid.', {
                  'money': rm(spend.sen),
                })
              : fits
              ? tr(
                  '{label} becomes {money} in your budget. The rest waits under Owed until they pay you back.',
                  {'label': spend.label, 'money': rm(spend.sen - sen)},
                )
              : tr(
                  'It comes off your budget, and waits under Owed until they pay you back.',
                ),
        ),
        BigButton(
          tr('Save'),
          colour: p.mine,
          ink: p.onMine,
          onTap: !fits || person.isEmpty
              ? null
              : () {
                  final undo = scope.data.splitSpend(spend, person, sen);
                  Navigator.pop(context);
                  scope.notice.show(tr('Debt saved'), undo);
                },
        ),
      ],
    );
  }
}
