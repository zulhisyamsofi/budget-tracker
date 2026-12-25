import 'package:flutter/material.dart';

import '../data/language.dart';
import 'motion.dart';
import 'scope.dart';

/// The message at the bottom of the screen, when there is one.
class NoticeBar extends StatelessWidget {
  const NoticeBar({super.key});
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final notice = scope.data.problem ?? scope.notice.text;
    if (notice == null) return const SizedBox.shrink();
    return SpringUp(
      notice,
      child: Semantics(
        liveRegion: true,
        child: Container(
          margin: const EdgeInsets.fromLTRB(18, 0, 18, 14),
          padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
          constraints: const BoxConstraints(minHeight: 52),
          decoration: BoxDecoration(
            color: p.ink,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(notice, style: TextStyle(color: p.back)),
              ),
              if (scope.data.problem != null)
                TextButton(
                  onPressed: scope.data.dismissProblem,
                  child: Text(tr('OK'), style: TextStyle(color: p.back)),
                )
              else if (scope.notice.undo case final undo?)
                TextButton(
                  onPressed: () {
                    scope.notice.clear();
                    undo();
                  },
                  child: Text(
                    tr('Undo'),
                    style: TextStyle(
                      color: p.back,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
