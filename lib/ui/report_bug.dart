import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bug_report.dart';
import '../data/language.dart';
import 'palette.dart';
import 'scope.dart';
import 'widgets.dart';

/// Makes any picture a PNG, and smaller until it is at most [most] bytes. This
/// also drops hidden details, such as where a photo was taken.
Future<Uint8List> asPng(Uint8List picture, {int most = largestPicture}) async {
  for (final side in const [2000, 1600, 1300, 1000, 800, 600, 450, 300]) {
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(picture),
      getTargetSize: (width, height) {
        final scale = min(1.0, side / max(width, height));
        return ui.TargetImageSize(
          width: max(1, (width * scale).round()),
          height: max(1, (height * scale).round()),
        );
      },
    );
    final image = (await codec.getNextFrame()).image;
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    codec.dispose();
    if (png!.lengthInBytes <= most) return png.buffer.asUint8List();
  }
  throw const FormatException('Too large');
}

/// Such as "Samsung SM-S911B, Android 16". See MainActivity.kt.
Future<String> phoneName() async {
  if (kIsWeb) {
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => 'web app on iPhone',
      TargetPlatform.android => 'web app on Android',
      _ => 'web app on a computer',
    };
  }
  try {
    const channel = MethodChannel('budget_tracker/phone');
    return await channel.invokeMethod<String>('name') ?? 'Android';
  } catch (_) {
    return 'Android';
  }
}

enum _Step { write, sending, done }

/// Sends a bug report to the admin page.
class BugSheet extends StatefulWidget {
  const BugSheet({super.key});
  @override
  State<BugSheet> createState() => _BugSheetState();
}

class _BugSheetState extends State<BugSheet> {
  final _text = TextEditingController();
  String? _kind, _phone, _problem;
  Uint8List? _picture;
  var _step = _Step.write;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
    unawaited(_findPhone());
  }

  Future<void> _findPhone() async {
    final phone = await phoneName();
    if (mounted) setState(() => _phone = phone);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    setState(() => _problem = null);
    try {
      final picture = await Scope.of(context).files.readPicture();
      if (picture == null) return;
      final png = await asPng(picture);
      if (mounted) setState(() => _picture = png);
    } catch (_) {
      if (mounted) {
        setState(() => _problem = tr('This picture could not be read.'));
      }
    }
  }

  Future<void> _send() async {
    final data = Scope.of(context).data;
    setState(() {
      _step = _Step.sending;
      _problem = null;
    });
    final sent = await data.bugs.put(
      BugReport(
        kind: _kind!,
        text: _text.text,
        app: aboutApp(
          phone: _phone!,
          grid: data.settings['layout'] == 'grid',
          family: data.family.inside,
        ),
      ),
      _picture,
    );
    if (!mounted) return;
    setState(() {
      _step = sent ? _Step.done : _Step.write;
      _problem = sent
          ? null
          : tr(
              'That did not get through. Check your connection, or try again later.',
            );
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    if (_step == _Step.done) return _done(p);
    final sending = _step == _Step.sending;
    final ready = _kind != null && _text.text.trim().isNotEmpty;
    return SheetFrame(
      title: tr('Report a bug'),
      edits: (_kind, _text.text.trim(), _picture),
      children: [
        Labelled(
          tr('What is it about?'),
          Chips(
            {for (final k in bugKinds) k: tr(k)},
            _kind,
            (k) => setState(() => _kind = k),
          ),
        ),
        Field(
          tr('What happened?'),
          _text,
          hint: tr('What did you do, and what went wrong?'),
          long: true,
        ),
        Labelled(tr('Screenshot, if you have one'), _screenshot(p)),
        Quiet(
          tr(
            'This goes only to the developer, with your app version, kind of phone, language and layout.',
          ),
        ),
        if (_problem != null)
          Text(
            _problem!,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: p.ink,
            ),
          ),
        BigButton(
          sending ? tr('Sending…') : tr('Send'),
          colour: p.mine,
          ink: p.onMine,
          onTap: sending || !ready || _phone == null ? null : _send,
        ),
      ],
    );
  }

  Widget _done(Palette p) => SheetFrame(
    title: tr('Thank you!'),
    children: [
      Quiet(tr('Your report has arrived.'), size: 17),
      BigButton(
        tr('Done'),
        colour: p.mine,
        ink: p.onMine,
        onTap: () => Navigator.pop(context),
      ),
    ],
  );

  Widget _screenshot(Palette p) {
    final picture = _picture;
    if (picture == null) {
      return RowCard(
        tr('Add a screenshot'),
        icon: Icons.add_photo_alternate_outlined,
        onTap: _choose,
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        spacing: 14,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.memory(
              picture,
              height: 96,
              width: 72,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              semanticLabel: tr('Your screenshot'),
            ),
          ),
          Expanded(
            child: Text(
              tr('Check that it shows nothing private.'),
              style: TextStyle(color: p.ink),
            ),
          ),
          IconButton(
            tooltip: tr('Remove the screenshot'),
            onPressed: () => setState(() => _picture = null),
            icon: Icon(Icons.close_rounded, color: p.ink),
          ),
        ],
      ),
    );
  }
}
