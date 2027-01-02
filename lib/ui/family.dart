import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/language.dart';
import '../data/cloud_backup.dart';
import '../data/family/family.dart';
import '../data/family/vault.dart';
import 'home.dart';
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
    this.typed,
  });
  final String text;

  /// Null while something is still missing.
  final Future<void> Function()? action;
  final VoidCallback? onDone;
  final bool quiet;

  /// What is typed so far. An old problem goes away when it changes.
  final String? typed;
  @override
  State<WebButton> createState() => _WebButtonState();
}

class _WebButtonState extends State<WebButton> {
  var _busy = false;
  String? _problem;

  @override
  void didUpdateWidget(WebButton old) {
    super.didUpdateWidget(old);
    if (old.typed != widget.typed) _problem = null;
  }

  Future<void> _run() async {
    // The keyboard would cover the answer.
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _problem = null;
    });
    String? problem;
    try {
      await widget.action!();
    } on FamilyProblem catch (e) {
      problem = e.message;
    } on BackupProblem catch (e) {
      problem = e.message;
    } catch (_) {
      problem = tr('That did not work. Please try again.');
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
        if (_problem case final problem?) ProblemCard(problem),
        BigButton(
          _busy ? tr('One moment') : widget.text,
          colour: widget.quiet ? p.card : p.mine,
          ink: widget.quiet ? p.ink : p.onMine,
          onTap: _busy || widget.action == null ? null : _run,
        ),
      ],
    );
  }
}

/// Says what went wrong, hard to miss.
class ProblemCard extends StatelessWidget {
  const ProblemCard(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.theirs,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          spacing: 12,
          children: [
            Icon(Icons.error_outline_rounded, color: p.onTheirs),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: p.onTheirs,
                ),
              ),
            ),
          ],
        ),
      ),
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

/// How to start a family or join one.
class FamilyIntro extends StatelessWidget {
  const FamilyIntro({super.key, required this.onBack});

  /// Goes back to where the person came from.
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final family = scope.data.family;
    final back = BackArrow(onTap: onBack);
    if (family.waiting) {
      return _Watch(
        child: Screen(
          bottom: WebButton(
            tr('Stop waiting'),
            quiet: true,
            action: family.stopWaiting,
          ),
          children: [
            back,
            Text(tr('Almost in'), style: big(38)),
            const SizedBox(height: 12),
            Quiet(
              tr(
                'An owner of the family now has to let you in. Tell them this number, so they know that it is you.',
              ),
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
            Quiet(
              tr('You can close the app and come back later.'),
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
              tr('Start a family'),
              colour: p.mine,
              ink: p.onMine,
              onTap: () => openSheet(context, const _StartSheet()),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: BigButton(
              tr('I have an invite'),
              colour: p.theirs,
              ink: p.onTheirs,
              onTap: () => openSheet(context, const _JoinSheet()),
            ),
          ),
          LinkButton(
            tr('I have a recovery code'),
            onTap: () => openSheet(context, const _RecoverSheet()),
          ),
        ],
      ),
      children: [
        back,
        Text(tr('One budget for all of you'), style: big(38)),
        const SizedBox(height: 14),
        Quiet(
          tr(
            'You choose which categories and savings to share. Your family sees what is spent in those, and who paid.',
          ),
          size: 18,
        ),
        const SizedBox(height: 22),
        for (final (icon, text) in [
          (
            Icons.lock_outline_rounded,
            tr(
              'Everything else stays private. Nobody sees your wallets and balances.',
            ),
          ),
          (
            Icons.cloud_outlined,
            tr(
              'Family records go online, locked so that only your family can read them.',
            ),
          ),
          (Icons.badge_outlined, tr('No account, email or password.')),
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
mixin Typing<T extends StatefulWidget> on State<T> {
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

class _StartSheetState extends State<_StartSheet> with Typing {
  late final _name = typed();
  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context).data;
    if (data.family.inside) return const RecoverySheet(first: true);
    return SheetFrame(
      title: tr('Start a family'),
      edits: _name.text,
      children: [
        Field(
          tr('Your name'),
          _name,
          hint: tr('What they call you'),
          autofocus: true,
        ),
        Quiet(tr('Your family sees this name next to what you add.')),
        WebButton(
          tr('Start'),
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

class _JoinSheetState extends State<_JoinSheet> with Typing {
  late final _name = typed(), _code = typed();
  @override
  Widget build(BuildContext context) {
    final family = Scope.of(context).data.family;
    return SheetFrame(
      title: tr('Join your family'),
      edits: (_code.text, _name.text),
      children: [
        CodeField(tr('Invite'), _code, type: CodeType.invite),
        Field(tr('Your name'), _name, hint: tr('What they call you')),
        WebButton(
          tr('Ask to join'),
          typed: '${_code.text} ${_name.text}',
          action: () async {
            if (_code.text.trim().isEmpty) {
              throw FamilyProblem(tr('Please paste your invite first.'));
            }
            await family.ask(_code.text, _name.text);
          },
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

class _RecoverSheetState extends State<_RecoverSheet> with Typing {
  late final _code = typed();
  @override
  Widget build(BuildContext context) {
    final family = Scope.of(context).data.family;
    return SheetFrame(
      title: tr('Come back as an owner'),
      edits: _code.text,
      children: [
        CodeField(tr('Recovery code'), _code, type: CodeType.recovery),
        Quiet(
          tr(
            'Your name and family records come back. Your old phone is taken out of the family. Your own wallets and records come back only from your backup file.',
          ),
        ),
        WebButton(
          tr('Come back'),
          typed: _code.text,
          action: () async {
            if (_code.text.trim().isEmpty) {
              throw FamilyProblem(tr('Please add your recovery code first.'));
            }
            await family.recover(_code.text);
          },
          onDone: () => Navigator.pop(context),
        ),
      ],
    );
  }
}

/// A code to type or paste. The whole message around it works too.
class CodeField extends StatefulWidget {
  const CodeField(this.label, this.controller, {super.key, required this.type});
  final String label;
  final TextEditingController controller;
  final CodeType type;
  @override
  State<CodeField> createState() => _CodeFieldState();
}

class _CodeFieldState extends State<CodeField> {
  String? _problem;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (_problem != null) setState(() => _problem = null);
  }

  Future<void> _paste() async {
    FocusManager.instance.primaryFocus?.unfocus();
    String? text;
    try {
      // A browser may ask first. Nothing may come before this line, because
      // Safari only allows it as a direct answer to a tap.
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } catch (_) {
      if (mounted) {
        setState(
          () => _problem = tr(
            'Pasting was not allowed. Tap Paste again and allow it, or type the code.',
          ),
        );
      }
      return;
    }
    final secret = await Code.read(widget.type, text ?? '');
    final code = secret == null ? null : await Code.write(widget.type, secret);
    if (!mounted) return;
    if (code != null) widget.controller.text = code;
    setState(
      () => _problem = code != null
          ? null
          : (text ?? '').trim().isEmpty
          ? tr('There is nothing to paste. Copy the code first.')
          : widget.type == CodeType.invite
          ? tr(
              'What you copied is not an invite. Copy the whole message you were sent, then tap Paste.',
            )
          : widget.type == CodeType.backup
          ? tr(
              'What you copied is not a backup code. Copy it again, then tap Paste.',
            )
          : tr(
              'What you copied is not a recovery code. Copy it again, then tap Paste.',
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 8,
          children: [
            Expanded(
              child: Field(
                widget.label,
                widget.controller,
                hint: 'ABCD-EFGH-…',
                code: true,
              ),
            ),
            BigButton(
              tr('Paste'),
              colour: p.mine,
              ink: p.onMine,
              onTap: _paste,
            ),
          ],
        ),
        if (_problem case final problem?) ProblemCard(problem),
      ],
    );
  }
}

/// A code in large letters, with a button to copy [message].
class CodeCard extends StatelessWidget {
  const CodeCard(this.code, {super.key});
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

Future<void> copyCode(BuildContext context, String text, String done) async {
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
        title: widget.first
            ? tr('Keep this code safe')
            : tr('Your recovery code'),
        children: [
          Quiet(
            tr(
              'There is no account, so this code is your way back if you lose this phone. Keep it somewhere private, such as a password manager. Anyone who has it can open the family budget as you.',
            ),
            size: 17,
          ),
          CodeCard(code.data ?? '····-····-····-····-····-····-····'),
          BigButton(
            tr('Copy the code'),
            colour: p.mine,
            ink: p.onMine,
            onTap: code.data == null
                ? null
                : () =>
                      copyCode(context, code.data!, tr('Copied. Save it now.')),
          ),
          if (widget.first)
            BigButton(
              tr('I have written it down'),
              colour: p.card,
              ink: p.ink,
              onTap: () => Navigator.pop(context),
            ),
        ],
      ),
    );
  }
}

class _InviteSheet extends StatefulWidget {
  const _InviteSheet(this.invite, {this.name});
  final Invite invite;
  final String? name;
  @override
  State<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<_InviteSheet> {
  late var _invite = widget.invite;
  var _another = false;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final name = widget.name;
    final expires = _invite.expires.toLocal();
    final words = MaterialLocalizations.of(context);
    final time = words.formatTimeOfDay(TimeOfDay.fromDateTime(expires));
    final day = expires.day == DateTime.now().day
        ? tr('today')
        : tr('tomorrow');
    final until = '$time $day';
    return SheetFrame(
      title: name == null
          ? tr('Your invite')
          : tr('Invite {name} back', {'name': name}),
      children: [
        Quiet(
          name == null
              ? tr(
                  'It works for one person, once, until {when}. After they use it, you check their number and let them in.',
                  {'when': until},
                )
              : tr(
                  'It is only for {name}, once, until {when}. After they use it, you check their number and let them in.',
                  {'name': name, 'when': until},
                ),
          size: 17,
        ),
        if (_another)
          Quiet(
            tr('This is a new invite. The one before still works too.'),
            size: 17,
          ),
        CodeCard(_invite.code),
        BigButton(
          tr('Copy the invite'),
          colour: p.mine,
          ink: p.onMine,
          onTap: () => copyCode(
            context,
            tr(
              'Join our family budget. Open Budget Tracker, go to Settings, then “Share with your family”, choose “I have an invite”, and paste this message.\n\n{code}\n\nIt works once, until {time} on {date}.',
              {
                'code': _invite.code,
                'time': time,
                'date': words.formatMediumDate(expires),
              },
            ),
            tr('Copied. Paste it in a message to them.'),
          ),
        ),
        if (name == null)
          WebButton(
            tr('Invite another person'),
            quiet: true,
            action: () async {
              final next = await scope.data.family.invite(another: true);
              if (!mounted) return;
              setState(() {
                _invite = next;
                _another = true;
              });
            },
          ),
      ],
    );
  }
}

class PeopleScreen extends StatelessWidget {
  const PeopleScreen({super.key, required this.onBack});
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final data = scope.data;
    final family = data.family;
    final p = scope.palette;
    return _Watch(
      child: Screen(
        bottom: WebButton(
          tr('Invite someone'),
          action: () async {
            final invite = await family.invite();
            if (context.mounted) {
              unawaited(openSheet(context, _InviteSheet(invite)));
            }
          },
        ),
        children: [
          BackArrow(onTap: onBack),
          Text(tr('Your family'), style: big(34)),
          Heading(tr('Sharing')),
          RowCard(
            tr('What you share'),
            sub: switch ([
              for (final b in data.book.budgets)
                if (b.shared) b.plainName,
              for (final j in data.book.openJars)
                if (data.isShared(j)) j.name,
            ]) {
              [] => tr('Nothing yet. Tap a category and set it to Shared.'),
              final names => names.join(', '),
            },
            icon: Icons.chevron_right_rounded,
            onTap: () => openSheet(context, const EveryBudgetSheet()),
          ),
          if (family.asking.isNotEmpty) Heading(tr('Asking to join')),
          for (final who in family.asking) ...[
            _AskingCard(who, key: ValueKey(who.invite)),
            const SizedBox(height: 12),
          ],
          Heading(tr('Members')),
          if (family.places.isEmpty)
            Quiet(
              family.trouble == null
                  ? tr('Looking up who is here.')
                  : tr('The list shows when you are online.'),
            ),
          for (final place in family.places)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: RowCard(
                family.nameOf(place.member),
                sub: [
                  if (place.member == family.me) tr('You'),
                  if (place.owner) tr('Owner'),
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
          if (family.owner &&
              family.places.length > 1 &&
              family.places.where((p) => p.owner).length == 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              child: Text(
                tr(
                  'You are the only owner. Tap someone to make them an owner too, so they can help you back in.',
                ),
                style: TextStyle(color: p.quiet),
              ),
            ),
          if (family.owner) ...[
            Heading(tr('Recovery')),
            RowCard(
              tr('Your recovery code'),
              sub: tr('Your way back if you lose this phone'),
              icon: Icons.key_rounded,
              onTap: () => openSheet(context, const RecoverySheet()),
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
                  ? tr('{name} wants to join', {'name': who.name})
                  : tr('{back} wants to come back', {'back': back}),
              style: big(25),
            ),
            Text(
              tr(
                'Ask them for the number on their phone. Let them in only if it is this one.',
              ),
            ),
            Text(who.number, style: big(44).copyWith(letterSpacing: 3)),
            if (back != null && back.toLowerCase() != who.name.toLowerCase())
              Text(tr('They wrote their name as {name}.', {'name': who.name})),
            WebButton(tr('Let them in'), action: () => family.approve(who)),
            WebButton(tr('No'), quiet: true, action: () => family.decline(who)),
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
        children: [Quiet(tr('They are no longer in the family.'), size: 17)],
      );
    }
    if (_removing) {
      return SheetFrame(
        title: tr('Remove {name}?', {'name': name}),
        children: [
          Quiet(
            tr(
              'They get nothing new from now on. What {name} added stays in the family budget. The app cannot erase what they already saw.',
              {'name': name},
            ),
            size: 17,
          ),
          WebButton(
            tr('Remove {name}', {'name': name}),
            action: () => family.remove(place),
            onDone: () {
              Navigator.pop(context);
              scope.notice.show(tr('{name} was removed', {'name': name}));
            },
          ),
          WebButton(
            tr('Keep {name}', {'name': name}),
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
          tr('Invite back'),
          action: () async {
            final invite = await family.invite(back: widget.member);
            if (!context.mounted) return;
            Navigator.pop(context);
            unawaited(openSheet(context, _InviteSheet(invite, name: name)));
          },
        ),
        Quiet(
          tr(
            'For when {name} has a new phone or installed the app again. They keep their name and what they added. The old phone is taken out.',
            {'name': name},
          ),
        ),
        if (!place.owner) ...[
          WebButton(
            tr('Make {name} an owner', {'name': name}),
            quiet: true,
            action: () => family.makeOwner(place),
            onDone: () {
              Navigator.pop(context);
              scope.notice.show(tr('{name} is an owner now', {'name': name}));
            },
          ),
          Quiet(
            tr(
              'Owners let people in and remove them. They can also remove you.',
            ),
          ),
        ],
        Center(
          child: LinkButton(
            tr('Remove from the family'),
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

class _MeSheetState extends State<_MeSheet> with Typing {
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
        title: tr('Leave the family?'),
        children: [
          Quiet(
            last
                ? tr(
                    'You are the only one here, so sharing ends and is erased online. What you added stays on this phone, as private.',
                  )
                : tr(
                    'What the others added goes away on this phone. What you added stays with them, and with you as private.',
                  ),
            size: 17,
          ),
          WebButton(
            last ? tr('Leave and erase it') : tr('Leave'),
            action: _family.leave,
            onDone: () {
              Navigator.pop(context);
              scope.notice.show(tr('You left the family'));
            },
          ),
          WebButton(
            tr('Stay'),
            quiet: true,
            action: () async => setState(() => _leaving = false),
          ),
        ],
      );
    }
    return SheetFrame(
      title: tr('You'),
      edits: _name.text,
      children: [
        Field(tr('Your name'), _name, saved: true),
        WebButton(
          tr('Save name'),
          action: _name.text.trim().isEmpty
              ? null
              : () async {
                  await _family.rename(_name.text);
                  unawaited(_family.sync());
                },
          onDone: () {
            Navigator.pop(context);
            scope.notice.show(tr('Name saved'));
          },
        ),
        Center(
          child: LinkButton(
            tr('Leave the family'),
            onTap: () => setState(() => _leaving = true),
          ),
        ),
      ],
    );
  }
}
