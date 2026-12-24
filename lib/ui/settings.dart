import 'package:flutter/material.dart';

import '../data/backup.dart';
import '../data/models.dart';
import '../data/money.dart';
import 'budget_sheets.dart';
import 'home.dart';
import 'motion.dart';
import 'palette.dart';
import 'scope.dart';
import 'widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.onDone});
  final VoidCallback onDone;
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
    final last = s['backup'];
    return Screen(
      children: [
        Text('Settings', style: big(34)),
        const SizedBox(height: 16),
        RowCard(
          'Appearance',
          sub: [
            (looks[s['colour']] ?? looks[defaultLook]!).name,
            s['mode'] ?? 'auto',
            s['layout'] == 'grid' ? 'Grid' : 'Chat',
          ].join(', '),
          icon: Icons.chevron_right_rounded,
          onTap: () => setState(() => _appearance = true),
        ),
        if (data.family.available && !data.familySpace) ...[
          const SizedBox(height: 8),
          RowCard(
            data.family.inside ? 'Family budget' : 'Share with your family',
            sub: data.family.inside
                ? 'Open the family side'
                : 'One budget for all of you',
            icon: Icons.chevron_right_rounded,
            onTap: () {
              data.set('space', 'family');
              widget.onDone();
            },
          ),
        ],
        _Heading(data.shared ? 'Family budgets each month' : 'Monthly budgets'),
        for (final b in data.book.mostUsed(shortList, data.now))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: RowCard(
              b.name,
              value: b.monthly == 0 ? 'Set' : amount(b.monthly),
              onTap: () => openSheet(context, BudgetSheet(b)),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Wrap(
              spacing: 24,
              children: [
                if (data.book.budgets.length > shortList) const SeeAll(),
                LinkButton(
                  'Add a category',
                  onTap: () => openSheet(context, const NewBudgetSheet()),
                ),
              ],
            ),
          ),
        ),
        const _Heading('Backup'),
        Quiet(
          'Your ${data.family.inside ? 'own ' : ''}records are only on this '
          'device. A browser can clear them, so save a backup now and then. '
          'The file is not locked, so keep it somewhere private.'
          '${data.family.inside ? ' Family records are not in the file. They '
                    'come back when you rejoin.' : ''}',
        ),
        const SizedBox(height: 12),
        RowCard(
          'Save a backup',
          sub: last == null
              ? 'Not saved yet'
              : 'Last saved: ${dayName(last, data.now)}',
          icon: Icons.file_download_outlined,
          onTap: () => _save(context),
        ),
        const SizedBox(height: 8),
        RowCard(
          'Restore a backup',
          sub: 'Replaces what is here now',
          icon: Icons.file_upload_outlined,
          onTap: () => restoreBackup(context),
        ),
        const SizedBox(height: 16),
        Center(
          child: LinkButton(
            'Erase everything',
            onTap: () => _confirm(
              context,
              title: 'Erase everything?',
              text:
                  'All wallets, spending, debts and savings on this device '
                  'will be gone. This cannot be undone.'
                  '${data.family.inside ? ' To come back to your family, you '
                            'will need ${data.family.owner ? 'your recovery '
                                      'code or another owner' : 'an owner'}.' : ''}',
              button: 'Erase',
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

  Future<void> _save(BuildContext context) async {
    final scope = Scope.of(context);
    final data = scope.data;
    try {
      final saved = await scope.files.write(
        'budget-backup-${data.today}.json',
        encodeBackup(data.personal.items, data.now),
      );
      if (!saved) return;
      data.set('backup', data.today);
      scope.notice.show('Backup saved');
    } catch (_) {
      scope.notice.show('The backup could not be saved.');
    }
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
          title: 'Nothing was changed',
          children: [
            Quiet(
              e is FormatException && e.source == null && e.message.length > 20
                  ? e.message
                  : 'This file could not be read.',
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
    return 'Backup restored';
  }

  if (!data.ready) {
    try {
      await replace();
    } catch (_) {
      scope.notice.show('That did not work. Please try again.');
    }
    return;
  }
  final entries = items.whereType<Entry>().length;
  await _confirm(
    context,
    title: 'Restore this backup?',
    text:
        'It has $entries ${entries == 1 ? 'record' : 'records'}. Everything '
        'on this device now will be replaced. This cannot be undone.',
    button: 'Replace',
    onYes: replace,
  );
}

Future<void> _confirm(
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
                  notice.show('That did not work. Nothing was changed.');
                }
              },
            ),
            BigButton(
              'Keep what I have',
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
                  look.name,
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
        'See my budget',
        colour: p.mine,
        ink: p.onMine,
        onTap: onDone,
      ),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Back to Settings',
              onPressed: onBack,
              icon: Icon(Icons.chevron_left_rounded, color: p.ink, size: 32),
            ),
            Expanded(child: Text('Appearance', style: big(32))),
          ],
        ),
        const _Heading('Layout'),
        Row(
          spacing: 8,
          children: [
            layout('chat', 'Chat', !grid, [
              bar(p.theirs, 0.6, Alignment.centerLeft),
              bar(p.mine, 0.48, Alignment.centerRight),
              bar(p.mine, 0.66, Alignment.centerRight),
            ]),
            layout('grid', 'Grid', grid, [
              for (final id in ['groceries', 'eating', 'transport'])
                bar(rowColours[id]!, 1, Alignment.center),
            ]),
          ],
        ),
        const _Heading('Light or dark'),
        Choice(
          const {'light': 'Light', 'dark': 'Dark', 'auto': 'Auto'},
          s['mode'] ?? 'auto',
          (mode) {
            if (mode == (s['mode'] ?? 'auto')) return;
            Spread.show(context, () => scope.data.set('mode', mode));
          },
        ),
        const _Heading('Colour'),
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
