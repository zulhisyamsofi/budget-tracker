import 'package:flutter/material.dart';

import '../data/legal.dart';
import '../data/version.dart';
import 'scope.dart';
import 'widgets.dart';

/// The version, and the notes that protect the person and the developer.
class AboutSheet extends StatelessWidget {
  const AboutSheet({super.key});
  @override
  Widget build(BuildContext context) {
    void open(String title, List<Note> notes) =>
        openSheet(context, NotesSheet(title, notes));
    return SheetFrame(
      title: 'About',
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Quiet('Budget Tracker $appVersion', size: 17),
        ),
        RowCard(
          'Disclaimer',
          sub: 'Free, with no guarantees',
          icon: Icons.chevron_right_rounded,
          onTap: () => open('Disclaimer', disclaimer),
        ),
        RowCard(
          'Privacy',
          sub: 'What stays here and what goes online',
          icon: Icons.chevron_right_rounded,
          onTap: () => open('Privacy', privacy),
        ),
        RowCard(
          'Copyright',
          sub: 'All rights reserved',
          icon: Icons.chevron_right_rounded,
          onTap: () => open('Copyright', rights),
        ),
        RowCard(
          'Open-source licences',
          sub: 'Fonts, emojis and parts made by others',
          icon: Icons.chevron_right_rounded,
          onTap: () => showLicensePage(
            context: context,
            applicationName: 'Budget Tracker',
            applicationVersion: appVersion,
            applicationLegalese: copyright,
          ),
        ),
      ],
    );
  }
}

class NotesSheet extends StatelessWidget {
  const NotesSheet(this.title, this.notes, {super.key});
  final String title;
  final List<Note> notes;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return SheetFrame(
      title: title,
      children: [
        for (final note in notes)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  note.title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: p.ink,
                  ),
                ),
                Quiet(note.text, size: 16),
              ],
            ),
          ),
      ],
    );
  }
}
