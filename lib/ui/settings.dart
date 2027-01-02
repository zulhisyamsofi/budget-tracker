import 'package:flutter/material.dart';

import '../data/language.dart';
import '../data/backup.dart';
import '../data/models.dart';
import 'about.dart';
import 'auto_backup.dart';
import 'colour_picker.dart';
import 'import.dart';
import 'motion.dart';
import 'palette.dart';
import 'report_bug.dart';
import 'scope.dart';
import 'tour.dart';
import 'usage.dart';
import 'widgets.dart';

const modes = {'light': 'Light', 'dark': 'Dark', 'auto': 'Auto'};

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.onDone,
    required this.onFamily,
    required this.onQuestions,
  });
  final VoidCallback onDone;

  /// Opens the people in the family, or how to start one.
  final VoidCallback onFamily;

  /// Opens every question with its answer.
  final VoidCallback onQuestions;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  var _appearance = false;

  @override
  Widget build(BuildContext context) {
    if (_appearance) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (_, _) => setState(() => _appearance = false),
        child: Appearance(
          onBack: () => setState(() => _appearance = false),
          onDone: widget.onDone,
        ),
      );
    }
    final data = Scope.of(context).data;
    final s = data.settings;
    return Screen(
      children: [
        Text(tr('Settings'), style: big(34)),
        const SizedBox(height: 16),
        RowCard(
          tr('Appearance'),
          sub: [
            ownColours(s) ? tr('Your own colours') : tr('The usual colours'),
            tr(modes[s['mode']] ?? tr('Auto')).toLowerCase(),
          ].join(', '),
          icon: Icons.chevron_right_rounded,
          onTap: () => setState(() => _appearance = true),
        ),
        const SizedBox(height: 8),
        RowCard(
          tr('Language'),
          sub: language.title,
          icon: Icons.translate_rounded,
          onTap: () => openSheet(context, const LanguageSheet()),
        ),
        if (data.family.available) ...[
          const SizedBox(height: 8),
          RowCard(
            data.family.inside
                ? tr('Your family')
                : tr('Share with your family'),
            sub: data.family.inside
                ? tr('Who is in it, and invites')
                : data.family.waiting
                ? tr('Waiting to be let in')
                : tr('Choose which categories you share'),
            icon: Icons.chevron_right_rounded,
            onTap: widget.onFamily,
          ),
        ],
        _Heading(tr('Backup')),
        RowCard(
          tr('Automatic backup'),
          sub: backupStatus(data),
          icon: Icons.chevron_right_rounded,
          onTap: () => openBackup(context),
        ),
        const SizedBox(height: 8),
        RowCard(
          tr('Restore a backup'),
          sub: tr('With your backup code or a file'),
          icon: Icons.chevron_right_rounded,
          onTap: () => openSheet(context, const RestoreSheet()),
        ),
        const SizedBox(height: 8),
        RowCard(
          tr('Import from another app (Beta)'),
          sub: tr('Spendee or Money Manager'),
          icon: Icons.chevron_right_rounded,
          onTap: () => openSheet(context, const ImportSheet()),
        ),
        _Heading(tr('Help')),
        RowCard(
          tr('Questions and answers'),
          sub: tr('How everything works'),
          icon: Icons.chevron_right_rounded,
          onTap: widget.onQuestions,
        ),
        const SizedBox(height: 8),
        RowCard(
          tr('Show me around'),
          sub: tr('A quick look, with pretend money'),
          icon: Icons.chevron_right_rounded,
          onTap: () => showAround(context),
        ),
        const SizedBox(height: 8),
        RowCard(
          tr('Report a bug'),
          sub: tr('Say what went wrong'),
          icon: Icons.chevron_right_rounded,
          onTap: () => openSheet(context, const BugSheet()),
        ),
        _Heading(tr('About')),
        RowCard(
          tr('About this app'),
          sub: tr('Privacy, disclaimer and copyright'),
          icon: Icons.chevron_right_rounded,
          onTap: () => openSheet(context, const AboutSheet()),
        ),
        if (data.usage.available) ...[
          const SizedBox(height: 8),
          RowCard(
            tr('Analytics'),
            sub: data.usage.on
                ? tr('On, without your name or records')
                : tr('Off'),
            icon: Icons.chevron_right_rounded,
            onTap: () => openSheet(context, const UsageSheet()),
          ),
        ],
        const SizedBox(height: 16),
        Center(
          child: LinkButton(
            tr('Erase everything'),
            onTap: () => confirm(
              context,
              title: tr('Erase everything?'),
              text: [
                tr(
                  'All wallets, spending, debts and savings on this device will be gone.',
                ),
                data.backup.on
                    ? tr(
                        'Your online copy stays, and your backup code can bring it back.',
                      )
                    : tr('This cannot be undone.'),
                if (data.family.inside)
                  data.family.owner
                      ? tr(
                          'To come back to your family, you will need your recovery code or another owner.',
                        )
                      : tr(
                          'To come back to your family, you will need an owner.',
                        ),
              ].join(' '),
              button: tr('Erase'),
              onYes: () async {
                await data.eraseAll();
                return null;
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Picks the language. It belongs to this phone, also in a family.
class LanguageSheet extends StatelessWidget {
  const LanguageSheet({super.key});
  @override
  Widget build(BuildContext context) {
    final data = Scope.of(context).data;
    return SheetFrame(
      title: tr('Language'),
      children: [
        for (final l in Language.values)
          Semantics(
            selected: l == language,
            child: RowCard(
              l.title,
              icon: l == language ? Icons.check_rounded : null,
              onTap: () {
                data.set('language', l.name);
                Navigator.pop(context);
              },
            ),
          ),
        if (data.family.inside)
          Quiet(tr('Only for you. Your family can pick their own.')),
      ],
    );
  }
}

/// Saves the person's own records as a file.
Future<void> saveBackup(BuildContext context) async {
  final scope = Scope.of(context);
  final data = scope.data;
  try {
    final saved = await scope.files.write(
      'budget-backup-${data.today}.json',
      encodeBackup(data.personal.items, data.now),
    );
    if (!saved) return;
    data.set('backup', data.today);
    scope.notice.show(tr('Backup saved'));
  } catch (_) {
    scope.notice.show(tr('The backup could not be saved.'));
  }
}

/// Reads and checks a backup, then asks before replacing anything.
Future<void> restoreBackup(BuildContext context) async {
  final scope = Scope.of(context);
  final data = scope.data;
  final List<Item> items;
  try {
    final text = await scope.files.read();
    if (text == null) return;
    items = decodeBackup(text);
  } catch (e) {
    if (context.mounted) {
      await openSheet(
        context,
        SheetFrame(
          title: tr('Nothing was changed'),
          children: [
            Quiet(
              e is FormatException && e.source == null && e.message.length > 20
                  ? e.message
                  : tr('This file could not be read.'),
              size: 17,
            ),
          ],
        ),
      );
    }
    return;
  }
  if (!context.mounted) return;
  Future<String?> replace() async {
    await data.replaceAll(items);
    return tr('Backup restored');
  }

  if (!data.ready) {
    try {
      await replace();
    } catch (_) {
      scope.notice.show(tr('That did not work. Please try again.'));
    }
    return;
  }
  final entries = items.whereType<Entry>().length;
  await confirm(
    context,
    title: tr('Restore this backup?'),
    text: entries == 1
        ? tr(
            'It has 1 record. Everything on this device now will be replaced. This cannot be undone.',
          )
        : tr(
            'It has {count} records. Everything on this device now will be replaced. This cannot be undone.',
            {'count': entries},
          ),
    button: tr('Replace'),
    onYes: replace,
  );
}

Future<void> confirm(
  BuildContext context, {
  required String title,
  required String text,
  required String button,
  required Future<String?> Function() onYes,
}) {
  final notice = Scope.of(context).notice;
  return openSheet(
    context,
    Builder(
      builder: (sheet) {
        final p = Scope.of(sheet).palette;
        return SheetFrame(
          title: title,
          children: [
            Quiet(text, size: 17),
            BigButton(
              button,
              onTap: () async {
                Navigator.pop(sheet);
                try {
                  final done = await onYes();
                  if (done != null) notice.show(done);
                } catch (_) {
                  notice.show(tr('That did not work. Nothing was changed.'));
                }
              },
            ),
            BigButton(
              tr('Keep what I have'),
              colour: p.card,
              ink: p.ink,
              onTap: () => Navigator.pop(sheet),
            ),
          ],
        );
      },
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
    child: Quiet(text, size: 16),
  );
}

class Appearance extends StatelessWidget {
  const Appearance({super.key, required this.onBack, required this.onDone});
  final VoidCallback onBack, onDone;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final s = scope.data.settings;

    Widget row(
      String title,
      String key,
      Color colour,
      Palette Function(Color) look,
    ) => Tap(
      key: ValueKey(key),
      onTap: () => openSheet(
        context,
        ColourSheet(
          title: title,
          start: colour,
          look: look,
          common: key == mineKey || key == theirsKey
              ? chatColours
              : scope.dark
              ? darkBacks
              : lightBacks,
          onPick: (picked) => Spread.show(
            context,
            () => scope.data.set(key, writeColour(picked)),
          ),
        ),
      ),
      colour: p.card,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 42),
        child: Row(
          spacing: 14,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: colour,
                shape: BoxShape.circle,
                border: Border.all(color: p.quiet.withValues(alpha: 0.5)),
              ),
            ),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: p.quiet),
          ],
        ),
      ),
    );

    return Screen(
      bottom: BigButton(
        tr('See my budget'),
        colour: p.mine,
        ink: p.onMine,
        onTap: onDone,
      ),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: tr('Back to Settings'),
              onPressed: onBack,
              icon: Icon(Icons.chevron_left_rounded, color: p.ink, size: 32),
            ),
            Expanded(child: Text(tr('Appearance'), style: big(32))),
          ],
        ),
        const SizedBox(height: 16),
        ChatSample(p),
        _Heading(tr('Light or dark')),
        Choice(
          {for (final MapEntry(:key, :value) in modes.entries) key: tr(value)},
          s['mode'] ?? 'auto',
          (mode) {
            if (mode == (s['mode'] ?? 'auto')) return;
            Spread.show(context, () => scope.data.set('mode', mode));
          },
        ),
        _Heading(tr('Colours')),
        row(
          tr('Your messages'),
          mineKey,
          p.mine,
          (c) => Palette(mine: c, theirs: p.theirs, back: p.back),
        ),
        const SizedBox(height: 8),
        row(
          tr('Replies'),
          theirsKey,
          p.theirs,
          (c) => Palette(mine: p.mine, theirs: c, back: p.back),
        ),
        const SizedBox(height: 8),
        row(
          scope.dark ? tr('Background in dark') : tr('Background in light'),
          backKey(dark: scope.dark),
          p.back,
          (c) => Palette(mine: p.mine, theirs: p.theirs, back: c),
        ),
        if (ownColours(s))
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: LinkButton(
                tr('Back to the usual colours'),
                onTap: () {
                  final before = {for (final k in colourKeys) k: s[k] ?? ''};
                  void put(Map<String, String> all) =>
                      all.forEach(scope.data.set);
                  Spread.show(
                    context,
                    () => put({for (final k in colourKeys) k: ''}),
                  );
                  scope.notice.show(
                    tr('The usual colours are back'),
                    () => put(before),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}
