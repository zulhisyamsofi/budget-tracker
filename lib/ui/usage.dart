import 'package:flutter/material.dart';

import '../data/language.dart';
import 'scope.dart';
import 'widgets.dart';

/// What the count is, and the switch.
class UsageSheet extends StatelessWidget {
  const UsageSheet({super.key});
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final usage = scope.data.usage;
    return SheetFrame(
      title: tr('Analytics'),
      children: [
        Quiet(
          tr(
            'Once a day the app sends its version, the kind of phone, the language, whether sharing and backup are on, and how many errors happened. Never your name, spending or messages.',
          ),
          size: 17,
        ),
        BigButton(
          usage.on ? tr('Turn off') : tr('Turn on'),
          onTap: () {
            final off = usage.on;
            off ? usage.turnOff() : usage.turnOn();
            Navigator.pop(context);
            scope.notice.show(
              off ? tr('Analytics is off') : tr('Analytics is on'),
            );
          },
        ),
      ],
    );
  }
}
