import 'package:flutter/material.dart';

import '../data/cloud_backup.dart';
import '../data/controller.dart';
import '../data/family/service.dart';
import '../data/family/vault.dart';
import '../data/models.dart';
import '../data/nudges.dart';
import 'family.dart';
import 'scope.dart';
import 'settings.dart';
import 'widgets.dart';

/// Such as "today, 1:58 PM".
String _moment(DateTime at, DateTime now) {
  final day = dayName(dayKey(at), now);
  final hour = (at.hour + 11) % 12 + 1;
  final minute = '${at.minute}'.padLeft(2, '0');
  final named = day == 'Today' || day == 'Yesterday' ? day.toLowerCase() : day;
  return '$named, $hour:$minute ${at.hour < 12 ? 'AM' : 'PM'}';
}

String _lastCopy(Controller data) => switch (data.backup.last) {
  null => 'No copy yet',
  final at => 'Last copy: ${_moment(at, data.now)}',
};

/// How the automatic backup is doing, in a few words.
String backupStatus(Controller data) {
  final backup = data.backup;
  if (!backup.on) return 'Off. Your own records are only on this phone';
  if (!backup.codeKept) return 'One more step: keep your code';
  if (!backup.behind || backup.trouble == null) {
    return 'On. ${_lastCopy(data)}';
  }
  return switch (backup.trouble!) {
    Trouble.offline => 'Waiting for the internet. ${_lastCopy(data)}',
    Trouble.busy => 'Paused until tomorrow. ${_lastCopy(data)}',
    _ => 'Not working right now. ${_lastCopy(data)}',
  };
}

/// Opens the step that comes next.
Future<void> openBackup(BuildContext context) {
  final backup = Scope.of(context).data.backup;
  return openSheet(
    context,
    !backup.on
        ? const TurnOnSheet()
        : backup.codeKept
        ? const BackupOnSheet()
        : const BackupCodeSheet(first: true),
  );
}

/// Closes the panel first, or it would cover the answer.
void _saveFile(BuildContext context) {
  final host = Navigator.of(context).context;
  Navigator.pop(context);
  saveBackup(host);
}

/// The answers to the offer in the chat.
class BackupNudge extends StatelessWidget {
  const BackupNudge({super.key});
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    Widget answer(String text, Color colour, Color ink, VoidCallback onTap) =>
        Tap(
          onTap: onTap,
          colour: colour,
          ink: ink,
          radius: 22,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Text(
            text,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        );
    final on = scope.data.backup.on;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        answer(
          on ? 'Show my code' : 'Yes, keep them safe',
          p.mine,
          p.onMine,
          () => openBackup(context),
        ),
        if (!on) answer('Not now', p.card, p.ink, scope.data.dontAskForBackup),
      ],
    );
  }
}

class _Point extends StatelessWidget {
  const _Point(this.icon, this.title, this.text);
  final IconData icon;
  final String title, text;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: p.theirs,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(icon, color: p.onTheirs, size: 25),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: p.ink,
                ),
              ),
              Quiet(text, size: 16),
            ],
          ),
        ),
      ],
    );
  }
}

class TurnOnSheet extends StatelessWidget {
  const TurnOnSheet({super.key});
  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context).data;
    if (data.backup.on) return const BackupCodeSheet(first: true);
    final saved = data.settings['backup'];
    return SheetFrame(
      title: 'Automatic backup',
      children: [
        const _Point(
          Icons.autorenew_rounded,
          'It runs by itself',
          'After you add something, while the app is open and online.',
        ),
        const _Point(
          Icons.lock_outline_rounded,
          'Only you can read it',
          'Your phone locks the copy before it is sent.',
        ),
        const _Point(
          Icons.key_rounded,
          'One code brings it back',
          'You get the code next. Without it, nobody can open the copy.',
        ),
        const SizedBox(height: 4),
        WebButton('Turn on', action: data.backup.turnOn),
        Center(
          child: Wrap(
            spacing: 24,
            alignment: WrapAlignment.center,
            children: [
              if (data.asksForBackup)
                LinkButton(
                  'Not now',
                  onTap: () {
                    data.dontAskForBackup();
                    Navigator.pop(context);
                  },
                ),
              LinkButton(
                'Save a file instead',
                onTap: () => _saveFile(context),
              ),
            ],
          ),
        ),
        if (saved != null)
          Quiet(
            'Last file saved: ${dayName(saved, data.now)}',
            align: TextAlign.center,
          ),
      ],
    );
  }
}

class BackupCodeSheet extends StatefulWidget {
  const BackupCodeSheet({super.key, this.first = false});
  final bool first;
  @override
  State<BackupCodeSheet> createState() => _BackupCodeSheetState();
}

class _BackupCodeSheetState extends State<BackupCodeSheet> {
  late final Future<String?> _code = context
      .getInheritedWidgetOfExactType<Scope>()!
      .data
      .backup
      .code();
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    return FutureBuilder(
      future: _code,
      builder: (context, code) => SheetFrame(
        title: widget.first ? 'Keep this code safe' : 'Your backup code',
        children: [
          const Quiet(
            'You need it to get your records back on a new phone. Keep it '
            'outside this phone too, such as in a password manager. Anyone '
            'who has it can read your records.',
            size: 17,
          ),
          CodeCard(code.data ?? '····-····-····-····-····-····-····'),
          BigButton(
            'Copy the code',
            colour: p.mine,
            ink: p.onMine,
            onTap: code.data == null
                ? null
                : () async {
                    // First, because Safari only allows it right after a tap.
                    await copyCode(
                      context,
                      'Budget Tracker backup code: ${code.data!}',
                      'Copied. Save it now.',
                    );
                    await scope.data.backup.keptCode();
                  },
          ),
          if (widget.first)
            BigButton(
              'I have written it down',
              colour: p.card,
              ink: p.ink,
              onTap: code.data == null
                  ? null
                  : () {
                      Navigator.pop(context);
                      scope.data.backup.keptCode();
                      scope.notice.show('Your records are safe now');
                    },
            ),
        ],
      ),
    );
  }
}

/// Opened from Settings while it is on.
class BackupOnSheet extends StatelessWidget {
  const BackupOnSheet({super.key});
  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context).data;
    final fine = !data.backup.behind || data.backup.trouble == null;
    return SheetFrame(
      title: fine ? 'Your records are safe' : 'Automatic backup',
      children: [
        Quiet(
          '${fine ? _lastCopy(data) : backupStatus(data)}. There is one for '
          'each of the last seven days you used the app.',
          size: 17,
        ),
        RowCard(
          'Show my backup code',
          icon: Icons.chevron_right_rounded,
          onTap: () => openSheet(context, const BackupCodeSheet()),
        ),
        RowCard(
          'Save a file as well',
          sub: 'The file is not locked',
          icon: Icons.file_download_outlined,
          onTap: () => _saveFile(context),
        ),
        Center(
          child: LinkButton(
            'Turn off and delete the online copy',
            onTap: () {
              final host = Navigator.of(context).context;
              Navigator.pop(context);
              confirm(
                host,
                title: 'Turn off the backup?',
                text:
                    'Every online copy will be deleted, and your backup code '
                    'will stop working. The records on this phone stay.',
                button: 'Turn off and delete',
                onYes: () async {
                  await data.backup.turnOff();
                  data.dontAskForBackup();
                  return 'Automatic backup is off';
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class RestoreSheet extends StatefulWidget {
  const RestoreSheet({super.key});
  @override
  State<RestoreSheet> createState() => _RestoreSheetState();
}

class _RestoreSheetState extends State<RestoreSheet> with Typing {
  late final _code = typed();
  FoundBackup? _backup;
  FoundCopy? _copy;

  Future<void> _open(CopyInfo info) async {
    final copy = await Scope.of(context).data.backup.open(_backup!, info);
    if (mounted) setState(() => _copy = copy);
  }

  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context).data;
    if (_copy case final copy?) {
      return _Found(
        _backup!,
        copy,
        onOlder: () => setState(() => _copy = null),
      );
    }
    if (_backup case final backup?) {
      return SheetFrame(
        title: 'Choose a day',
        children: [
          for (final info in backup.copies)
            WebButton(
              key: ValueKey(info.slot),
              _moment(info.at, data.now),
              quiet: true,
              action: () => _open(info),
            ),
        ],
      );
    }
    return SheetFrame(
      title: 'Restore a backup',
      children: [
        CodeField('Backup code', _code, type: CodeType.backup),
        WebButton(
          'Find my records',
          typed: _code.text,
          action: _code.text.trim().isEmpty
              ? null
              : () async {
                  final backup = await data.backup.find(_code.text);
                  // Kept even if the newest can't be opened: an older may.
                  if (mounted) setState(() => _backup = backup);
                  try {
                    await _open(backup.copies.first);
                  } on BackupProblem {
                    if (backup.copies.length == 1) {
                      if (mounted) setState(() => _backup = null);
                      rethrow;
                    }
                  }
                },
        ),
        Center(
          child: LinkButton(
            'Use a backup file instead',
            onTap: () {
              final host = Navigator.of(context).context;
              Navigator.pop(context);
              restoreBackup(host);
            },
          ),
        ),
      ],
    );
  }
}

String _count(int n, String one) => '$n $one${n == 1 ? '' : 's'}';

class _Found extends StatelessWidget {
  const _Found(this.backup, this.copy, {required this.onOlder});
  final FoundBackup backup;
  final FoundCopy copy;
  final VoidCallback onOlder;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final data = scope.data;
    final inside = data.family.inside;
    final entries = copy.items.whereType<Entry>();
    final jars = copy.items.whereType<Jar>().where((j) => !j.done).length;
    final things = [
      _count(copy.items.whereType<Wallet>().length, 'wallet'),
      if (jars > 0) _count(jars, 'savings jar'),
    ];
    return SheetFrame(
      title: 'Found them 🎉',
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: p.theirs,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                _count(entries.length, 'record'),
                style: big(36).copyWith(color: p.onTheirs),
              ),
              Text(
                things.join(' and '),
                style: TextStyle(fontSize: 17, color: p.onTheirs),
              ),
            ],
          ),
        ),
        Quiet(
          [
            'This copy is from ${_moment(copy.info.at, data.now)}.',
            if (!inside && copy.family != null)
              'Your family budget comes back too.',
            if (!inside &&
                copy.family == null &&
                entries.any((e) => e.kind.ofFamily))
              'To come back to your family, ask an owner to invite you back.',
            if (data.ready)
              'Everything of your own on this phone now will be replaced.',
          ].join(' '),
          size: 17,
        ),
        WebButton(
          'Bring everything back',
          action: () async {
            final notice = scope.notice;
            final navigator = Navigator.of(context);
            final known = await data.restore(backup, copy);
            navigator.pop();
            notice.show(
              known
                  ? 'Welcome back. Your records are here'
                  : 'Your records are here. Ask an owner to invite you back '
                        'to your family.',
            );
          },
        ),
        if (backup.copies.length > 1)
          Center(child: LinkButton('Choose another day', onTap: onOlder)),
      ],
    );
  }
}
