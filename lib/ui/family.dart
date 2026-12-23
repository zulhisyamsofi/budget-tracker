import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/family/family.dart';
import 'scope.dart';
import 'widgets.dart';

/// Runs something that needs the internet. It shows that it is busy, and says
/// in words what went wrong.
class WebButton extends StatefulWidget {
  const WebButton(
    this.text, {
    super.key,
    required this.action,
    this.onDone,
    this.quiet = false,
  });
  final String text;

  /// Null while something is still missing.
  final Future<void> Function()? action;
  final VoidCallback? onDone;
  final bool quiet;
  @override
  State<WebButton> createState() => _WebButtonState();
}

class _WebButtonState extends State<WebButton> {
  var _busy = false;
  String? _problem;

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    String? problem;
    try {
      await widget.action!();
    } on FamilyProblem catch (e) {
      problem = e.message;
    } catch (_) {
      problem = 'That did not work. Please try again.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem;
    });
    if (problem == null) widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (_problem case final problem?)
          Semantics(
            liveRegion: true,
            child: Text(
              problem,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: p.ink,
              ),
            ),
          ),
        BigButton(
          _busy ? 'One moment' : widget.text,
          colour: widget.quiet ? p.card : p.mine,
          ink: widget.quiet ? p.ink : p.onMine,
          onTap: _busy || widget.action == null ? null : _run,
        ),
      ],
    );
  }
}

/// Keeps the list of people, or an answer to a request, fresh while it is on
/// screen.
class _Watch extends StatefulWidget {
  const _Watch({required this.child});
  final Widget child;
  @override
  State<_Watch> createState() => _WatchState();
}

class _WatchState extends State<_Watch> {
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_timer != null) return;
    final family = Scope.of(context).data.family;
    void look() => unawaited(family.sync(people: true));
    look();
    _timer = Timer.periodic(const Duration(seconds: 8), (_) => look());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The family side before there is a family on this phone.
class FamilyIntro extends StatelessWidget {
  const FamilyIntro({super.key});
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final family = scope.data.family;
    if (family.waiting) {
      return _Watch(
        child: Screen(
          bottom: WebButton(
            'Stop waiting',
            quiet: true,
            action: family.stopWaiting,
          ),
          children: [
            Text('Almost in', style: big(38)),
            const SizedBox(height: 12),
            const Quiet(
              'An owner of the family now has to let you in. Tell them this '
              'number, so they know that it is you.',
              size: 18,
            ),
            const SizedBox(height: 28),
            Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 34),
              decoration: BoxDecoration(
                color: p.theirs,
                borderRadius: BorderRadius.circular(
                  36,
                ).copyWith(bottomLeft: const Radius.circular(8)),
              ),
              child: Text(
                family.waitingNumber ?? '',
                style: big(64).copyWith(color: p.onTheirs, letterSpacing: 4),
              ),
            ),
            const SizedBox(height: 20),
            const Quiet(
              'You can close the app and come back later.',
              align: TextAlign.center,
            ),
          ],
        ),
      );
    }
    return Screen(
      bottom: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: BigButton(
              'Start a family',
              colour: p.mine,
              ink: p.onMine,
              onTap: () => openSheet(context, const _StartSheet()),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: BigButton(
              'I have an invite',
              colour: p.theirs,
              ink: p.onTheirs,
              onTap: () => openSheet(context, const _JoinSheet()),
            ),
          ),
          LinkButton(
            'I have a recovery code',
            onTap: () => openSheet(context, const _RecoverSheet()),
          ),
        ],
      ),
      children: [
        Text('One budget for all of you', style: big(38)),
        const SizedBox(height: 14),
        const Quiet(
          'Everyone sees the family budgets, and who paid for what.',
          size: 18,
        ),
        const SizedBox(height: 22),
        for (final (icon, text) in [
          (
            Icons.lock_outline_rounded,
            'Your own budget, wallets and balances stay on your phone.',
          ),
          (
            Icons.cloud_outlined,
            'Family records go online, locked so that only your family can '
                'read them.',
          ),
          (Icons.badge_outlined, 'No account, email or password.'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 14,
              children: [
                Icon(icon, color: p.ink),
                Expanded(
                  child: Text(text, style: const TextStyle(fontSize: 17)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Rebuilds its sheet on every key press.
mixin _Typing<T extends StatefulWidget> on State<T> {
  final _made = <TextEditingController>[];
  TextEditingController typed([String text = '']) {
    final c = TextEditingController(text: text)
      ..addListener(() => setState(() {}));
    _made.add(c);
    return c;
  }

  @override
  void dispose() {
    for (final c in _made) {
      c.dispose();
    }
    super.dispose();
  }
}

class _StartSheet extends StatefulWidget {
  const _StartSheet();
  @override
  State<_StartSheet> createState() => _StartSheetState();
}

class _StartSheetState extends State<_StartSheet> with _Typing {
  late final _name = typed();
  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context).data;
    if (data.family.inside) return const RecoverySheet(first: true);
    return SheetFrame(
      title: 'Start a family',
      children: [
        Field('Your name', _name, hint: 'What they call you', autofocus: true),
        const Quiet('Your family sees this name next to what you add.'),
        WebButton(
          'Start',
          action: _name.text.trim().isEmpty
              ? null
              : () => data.startFamily(_name.text),
        ),
      ],
    );
  }
}

class _JoinSheet extends StatefulWidget {
  const _JoinSheet();
  @override
  State<_JoinSheet> createState() => _JoinSheetState();
}

class _JoinSheetState extends State<_JoinSheet> with _Typing {
  late final _name = typed(), _code = typed();
  @override
  Widget build(BuildContext context) {
    final family = Scope.of(context).data.family;
    return SheetFrame(
      title: 'Join your family',
      children: [
        _CodeField('Invite code', _code),
        const Quiet('You can paste the whole message you were sent.'),
        Field('Your name', _name, hint: 'What they call you'),
        WebButton(
          'Ask to join',
          action: _name.text.trim().isEmpty || _code.text.trim().isEmpty
              ? null
              : () => family.ask(_code.text, _name.text),
          onDone: () => Navigator.pop(context),
        ),
      ],
    );
  }
}

class _RecoverSheet extends StatefulWidget {
  const _RecoverSheet();
  @override
  State<_RecoverSheet> createState() => _RecoverSheetState();
}

class _RecoverSheetState extends State<_RecoverSheet> with _Typing {
  late final _code = typed();
  @override
  Widget build(BuildContext context) {
    final family = Scope.of(context).data.family;
    return SheetFrame(
      title: 'Come back as an owner',
      children: [
        _CodeField('Recovery code', _code),
        const Quiet(
          'Your name and family records come back. Your old phone is taken '
          'out of the family. Your own wallets and records come back only '
          'from your backup file.',
        ),
        WebButton(
          'Come back',
          action: _code.text.trim().isEmpty
              ? null
              : () => family.recover(_code.text),
          onDone: () => Navigator.pop(context),
        ),
      ],
    );
  }
}

/// Room for a whole pasted message.
class _CodeField extends StatelessWidget {
  const _CodeField(this.label, this.controller);
  final String label;
  final TextEditingController controller;
  @override
  Widget build(BuildContext context) =>
      Field(label, controller, hint: 'ABCD-EFGH-…', code: true);
}

/// A code in large letters, with a button to copy [message].
class _CodeCard extends StatelessWidget {
  const _CodeCard(this.code);
  final String code;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    final parts = code.split('-');
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(26),
      ),
      child: SelectableText(
        [
          parts.take(3).join('-'),
          '${parts.skip(3).take(3).join('-')}-',
          parts.last,
        ].join('\n').replaceFirst('\n', '-\n'),
        textAlign: TextAlign.center,
        semanticsLabel: code,
        style: TextStyle(
          fontSize: 23,
          height: 1.5,
          letterSpacing: 1.5,
          fontWeight: FontWeight.w700,
          color: p.ink,
        ),
      ),
    );
  }
}

Future<void> _copy(BuildContext context, String text, String done) async {
  final notice = Scope.of(context).notice;
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) Navigator.pop(context);
  notice.show(done);
}

class RecoverySheet extends StatefulWidget {
  const RecoverySheet({super.key, this.first = false});
  final bool first;
  @override
  State<RecoverySheet> createState() => _RecoverySheetState();
}

class _RecoverySheetState extends State<RecoverySheet> {
  late final Future<String?> _code = context
      .getInheritedWidgetOfExactType<Scope>()!
      .data
      .family
      .recoveryCode();
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return FutureBuilder(
      future: _code,
      builder: (context, code) => SheetFrame(
        title: widget.first ? 'Keep this code safe' : 'Your recovery code',
        children: [
          const Quiet(
            'There is no account, so this code is your way back if you lose '
            'this phone. Keep it somewhere private, such as a password '
            'manager. Anyone who has it can open the family budget as you.',
            size: 17,
          ),
          _CodeCard(code.data ?? '····-····-····-····-····-····-····'),
          BigButton(
            'Copy the code',
            colour: p.mine,
            ink: p.onMine,
            onTap: code.data == null
                ? null
                : () => _copy(context, code.data!, 'Copied. Save it now.'),
          ),
          if (widget.first)
            BigButton(
              'I have written it down',
              colour: p.card,
              ink: p.ink,
              onTap: () => Navigator.pop(context),
            ),
        ],
      ),
    );
  }
}

class _InviteSheet extends StatelessWidget {
  const _InviteSheet(this.code, {this.name});
  final String code;
  final String? name;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return SheetFrame(
      title: name == null ? 'Your invite' : 'Invite $name back',
      children: [
        Quiet(
          '${name == null ? 'It works for one person' : 'It is only for $name'}'
          ', once, within 24 hours. After they use it, you check their number '
          'and let them in.',
          size: 17,
        ),
        _CodeCard(code),
        BigButton(
          'Copy the invite',
          colour: p.mine,
          ink: p.onMine,
          onTap: () => _copy(
            context,
            'Join our family budget. Open Budget Tracker, choose Family, then '
                '“I have an invite”, and paste this message.\n\n$code\n\n'
                'It works once, within 24 hours.',
            'Copied. Paste it in a message to them.',
          ),
        ),
      ],
    );
  }
}

class PeopleScreen extends StatelessWidget {
  const PeopleScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final data = scope.data;
    final family = data.family;
    final p = scope.palette;
    return _Watch(
      child: Screen(
        bottom: WebButton(
          'Invite someone',
          action: () async {
            final code = await family.invite();
            if (context.mounted) {
              unawaited(openSheet(context, _InviteSheet(code)));
            }
          },
        ),
        children: [
          Text('Your family', style: big(34)),
          const SizedBox(height: 18),
          for (final who in family.asking) ...[
            _AskingCard(who, key: ValueKey(who.invite)),
            const SizedBox(height: 12),
          ],
          if (family.places.isEmpty)
            Quiet(
              family.trouble == null
                  ? 'Looking up who is here.'
                  : 'The list shows when you are online.',
            ),
          for (final place in family.places)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: RowCard(
                family.nameOf(place.member),
                sub: [
                  if (place.member == family.me) 'You',
                  if (place.owner) 'Owner',
                ].join(', ').nullIfEmpty,
                icon: place.member == family.me || family.owner
                    ? Icons.chevron_right_rounded
                    : null,
                onTap: place.member == family.me
                    ? () => openSheet(context, const _MeSheet())
                    : family.owner
                    ? () => openSheet(context, _MemberSheet(place.member))
                    : null,
              ),
            ),
          if (family.owner) ...[
            const SizedBox(height: 14),
            RowCard(
              'Your recovery code',
              sub: 'Your way back if you lose this phone',
              icon: Icons.key_rounded,
              onTap: () => openSheet(context, const RecoverySheet()),
            ),
            if (family.places.length > 1 &&
                family.places.where((p) => p.owner).length == 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
                child: Text(
                  'You are the only owner. Tap someone to make them an owner '
                  'too, so they can help you back in.',
                  style: TextStyle(color: p.quiet),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}

class _AskingCard extends StatelessWidget {
  const _AskingCard(this.who, {super.key});
  final Asking who;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final family = scope.data.family;
    final back = who.back == null ? null : family.nameOf(who.back);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: p.theirs,
        borderRadius: BorderRadius.circular(
          28,
        ).copyWith(bottomLeft: const Radius.circular(8)),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: p.onTheirs, fontSize: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(
              back == null
                  ? '${who.name} wants to join'
                  : '$back wants to come back',
              style: big(25),
            ),
            Text(
              'Ask them for the number on their phone. Let them in only if it '
              'is this one.',
            ),
            Text(who.number, style: big(44).copyWith(letterSpacing: 3)),
            if (back != null && back.toLowerCase() != who.name.toLowerCase())
              Text('They wrote their name as ${who.name}.'),
            WebButton('Let them in', action: () => family.approve(who)),
            WebButton('No', quiet: true, action: () => family.decline(who)),
          ],
        ),
      ),
    );
  }
}

class _MemberSheet extends StatefulWidget {
  const _MemberSheet(this.member);
  final String member;
  @override
  State<_MemberSheet> createState() => _MemberSheetState();
}

class _MemberSheetState extends State<_MemberSheet> {
  var _removing = false;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final family = scope.data.family;
    final name = family.nameOf(widget.member);
    final place = family.places
        .where((p) => p.member == widget.member)
        .firstOrNull;
    if (place == null) {
      return SheetFrame(
        title: name,
        children: const [Quiet('They are no longer in the family.', size: 17)],
      );
    }
    if (_removing) {
      return SheetFrame(
        title: 'Remove $name?',
        children: [
          Quiet(
            'They get nothing new from now on. What $name added stays in the '
            'family budget. The app cannot erase what they already saw.',
            size: 17,
          ),
          WebButton(
            'Remove $name',
            action: () => family.remove(place),
            onDone: () {
              Navigator.pop(context);
              scope.notice.show('$name was removed');
            },
          ),
          WebButton(
            'Keep $name',
            quiet: true,
            action: () async => setState(() => _removing = false),
          ),
        ],
      );
    }
    return SheetFrame(
      title: name,
      children: [
        WebButton(
          'Invite back',
          action: () async {
            final code = await family.invite(back: widget.member);
            if (!context.mounted) return;
            Navigator.pop(context);
            unawaited(openSheet(context, _InviteSheet(code, name: name)));
          },
        ),
        Quiet(
          'For when $name has a new phone or installed the app again. They '
          'keep their name and what they added. The old phone is taken out.',
        ),
        if (!place.owner) ...[
          WebButton(
            'Make $name an owner',
            quiet: true,
            action: () => family.makeOwner(place),
            onDone: () {
              Navigator.pop(context);
              scope.notice.show('$name is an owner now');
            },
          ),
          const Quiet(
            'Owners let people in and remove them. They can also remove you.',
          ),
        ],
        Center(
          child: LinkButton(
            'Remove from the family',
            onTap: () => setState(() => _removing = true),
          ),
        ),
      ],
    );
  }
}

class _MeSheet extends StatefulWidget {
  const _MeSheet();
  @override
  State<_MeSheet> createState() => _MeSheetState();
}

class _MeSheetState extends State<_MeSheet> with _Typing {
  late final _family = context
      .getInheritedWidgetOfExactType<Scope>()!
      .data
      .family;
  late final _name = typed(_family.nameOf(_family.me));
  var _leaving = false;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    if (_leaving) {
      final last = _family.places.length < 2;
      return SheetFrame(
        title: 'Leave the family?',
        children: [
          Quiet(
            last
                ? 'You are the only one here, so the family budget is erased '
                      'for good. Your own records and wallets stay.'
                : 'The family budget goes away on this phone. What you added '
                      'stays with the others. Your own records and wallets '
                      'stay with you.',
            size: 17,
          ),
          WebButton(
            last ? 'Leave and erase it' : 'Leave',
            action: _family.leave,
            onDone: () {
              Navigator.pop(context);
              scope.data.set('space', 'mine');
              scope.notice.show('You left the family');
            },
          ),
          WebButton(
            'Stay',
            quiet: true,
            action: () async => setState(() => _leaving = false),
          ),
        ],
      );
    }
    return SheetFrame(
      title: 'You',
      children: [
        Field('Your name', _name),
        WebButton(
          'Save name',
          action: _name.text.trim().isEmpty
              ? null
              : () async {
                  await _family.rename(_name.text);
                  unawaited(_family.sync());
                },
          onDone: () {
            Navigator.pop(context);
            scope.notice.show('Name saved');
          },
        ),
        Center(
          child: LinkButton(
            'Leave the family',
            onTap: () => setState(() => _leaving = true),
          ),
        ),
      ],
    );
  }
}
