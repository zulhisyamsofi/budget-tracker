import 'package:flutter/material.dart';

import '../data/colours.dart';
import '../data/language.dart';
import '../data/backup.dart';
import '../data/models.dart';
import '../data/tour.dart';
import 'aim.dart';
import 'about.dart';
import 'auto_backup.dart';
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

  /// Opens the family side.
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
    final scope = Scope.of(context);
    final data = scope.data;
    final s = data.settings;
    return Screen(
      children: [
        Text(tr('Settings'), style: big(34)),
        const SizedBox(height: 16),
        Aimed(
          Aim.appearance,
          child: RowCard(
            tr('Appearance'),
            sub: [
              tr((looks[s['colour']] ?? looks[defaultLook]!).name),
              tr(modes[s['mode']] ?? tr('Auto')).toLowerCase(),
              s['layout'] == 'grid' ? tr('Grid') : tr('Chat'),
            ].join(', '),
            icon: Icons.chevron_right_rounded,
            onTap: () => setState(() => _appearance = true),
          ),
        ),
        const SizedBox(height: 8),
        Aimed(
          Aim.language,
          child: RowCard(
            tr('Language'),
            sub: language.title,
            icon: Icons.translate_rounded,
            onTap: () => openSheet(context, const LanguageSheet()),
          ),
        ),
        if (scope.walk?.family ??
            data.family.available && !data.familySpace) ...[
          const SizedBox(height: 8),
          Aimed(
            Aim.family,
            child: RowCard(
              data.family.inside
                  ? tr('Family budget')
                  : tr('Share with your family'),
              sub: data.family.inside
                  ? tr('Open the family side')
                  : tr('One budget for all of you'),
              icon: Icons.chevron_right_rounded,
              onTap: widget.onFamily,
            ),
          ),
        ],
        _Heading(tr('Backup')),
        Aimed(
          Aim.backup,
          child: RowCard(
            tr('Automatic backup'),
            sub: backupStatus(data),
            icon: Icons.chevron_right_rounded,
            onTap: () => openBackup(context),
          ),
        ),
        const SizedBox(height: 8),
        Aimed(
          Aim.restore,
          child: RowCard(
            tr('Restore a backup'),
            sub: tr('With your backup code or a file'),
            icon: Icons.chevron_right_rounded,
            onTap: () => openSheet(context, const RestoreSheet()),
          ),
        ),
        const SizedBox(height: 8),
        Aimed(
          Aim.import,
          child: RowCard(
            tr('Import from another app (Beta)'),
            sub: data.shared
                ? tr('Into your personal side')
                : tr('Spendee or Money Manager'),
            icon: Icons.chevron_right_rounded,
            onTap: () => openSheet(context, const ImportSheet()),
          ),
        ),
        _Heading(tr('Help')),
        Aimed(
          Aim.questions,
          child: RowCard(
            tr('Questions and answers'),
            sub: tr('How everything works'),
            icon: Icons.chevron_right_rounded,
            onTap: widget.onQuestions,
          ),
        ),
        const SizedBox(height: 8),
        Aimed(
          Aim.again,
          child: RowCard(
            tr('Show me around'),
            sub: tr('Every button, with pretend money'),
            icon: Icons.chevron_right_rounded,
            onTap: () => showAround(context),
          ),
        ),
        const SizedBox(height: 8),
        Aimed(
          Aim.bug,
          child: RowCard(
            tr('Report a bug'),
            sub: tr('Say what went wrong'),
            icon: Icons.chevron_right_rounded,
            onTap: () => openSheet(context, const BugSheet()),
          ),
        ),
        _Heading(tr('About')),
        Aimed(
          Aim.about,
          child: RowCard(
            tr('About this app'),
            sub: tr('Privacy, disclaimer and copyright'),
            icon: Icons.chevron_right_rounded,
            onTap: () => openSheet(context, const AboutSheet()),
          ),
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
          child: Aimed(
            Aim.erase,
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
    final grid = s['layout'] == 'grid';
    final colour = looks.containsKey(s['colour']) ? s['colour'] : defaultLook;

    Widget layout(String key, String name, bool on, List<Widget> preview) =>
        Expanded(
          child: Tap(
            onTap: () => scope.data.set('layout', key),
            selected: on,
            colour: on ? p.ink : p.card,
            ink: on ? p.back : p.ink,
            radius: 26,
            padding: const EdgeInsets.all(12),
            child: Column(
              spacing: 10,
              children: [
                Container(
                  height: 84,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: p.back,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 5,
                    children: preview,
                  ),
                ),
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
    Widget bar(Color c, double width, Alignment side) => Align(
      alignment: side,
      child: FractionallySizedBox(
        widthFactor: width,
        child: Container(
          height: 17,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(9),
          ),
        ),
      ),
    );

    Widget swatch(String key, Look look) {
      final on = key == colour;
      final q = scope.dark ? look.dark : look.light;
      final edge = on ? p.back : p.card;
      Widget dot(Color c) => Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: c == Colors.white ? const Color(0xFFFFB9A3) : c,
          shape: BoxShape.circle,
          border: Border.all(color: edge, width: 2),
        ),
      );
      return Tap(
        onTap: () {
          if (on) return;
          Spread.show(context, () => scope.data.set('colour', key));
        },
        selected: on,
        colour: on ? p.ink : p.card,
        ink: on ? p.back : p.ink,
        radius: 27,
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
          child: Row(
            spacing: 8,
            children: [
              SizedBox(
                width: 46,
                child: Stack(
                  children: [
                    dot(q.mine),
                    Padding(
                      padding: const EdgeInsets.only(left: 18),
                      child: dot(q.theirs),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Text(
                  tr(look.name),
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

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
        _Heading(tr('Layout')),
        Row(
          spacing: 8,
          children: [
            layout('chat', tr('Chat'), !grid, [
              bar(p.theirs, 0.6, Alignment.centerLeft),
              bar(p.mine, 0.48, Alignment.centerRight),
              bar(p.mine, 0.66, Alignment.centerRight),
            ]),
            layout('grid', tr('Grid'), grid, [
              for (final id in ['groceries', 'eating', 'transport'])
                bar(solid(usualColours[id]!), 1, Alignment.center),
            ]),
          ],
        ),
        _Heading(tr('Light or dark')),
        Choice(
          {for (final MapEntry(:key, :value) in modes.entries) key: tr(value)},
          s['mode'] ?? 'auto',
          (mode) {
            if (mode == (s['mode'] ?? 'auto')) return;
            Spread.show(context, () => scope.data.set('mode', mode));
          },
        ),
        _Heading(tr('Colour')),
        LayoutBuilder(
          builder: (context, box) => Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final MapEntry(:key, :value) in looks.entries)
                SizedBox(
                  width: (box.maxWidth - 6.01) / 2,
                  child: swatch(key, value),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
