import 'dart:async';
import 'dart:js_interop';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'palette.dart';

bool get onIphoneWeb => defaultTargetPlatform == TargetPlatform.iOS;

/// Fires each time the keyboard takes more of the screen.
final _roomTaken = ValueNotifier<double>(0);

/// Looks like the app's other text fields. Its fixed styles are in
/// web/index.html, under `.field`.
class IphoneField extends StatefulWidget {
  const IphoneField({
    super.key,
    required this.label,
    required this.controller,
    required this.palette,
    required this.maxLength,
    this.hint,
    this.money = false,
    this.code = false,
    this.chat = false,
    this.search = false,
    this.pencil = false,
    this.long = false,
    this.onDone,
  });
  final String label;
  final String? hint;
  final TextEditingController controller;
  final Palette palette;
  final int maxLength;
  final bool money, code, chat, search, long;

  /// Keeps room for a pencil at the end.
  final bool pencil;
  final VoidCallback? onDone;
  @override
  State<IphoneField> createState() => _IphoneFieldState();
}

class _IphoneFieldState extends State<IphoneField> {
  static const _line = 30.0, _around = 34.0;
  final _events = <StreamSubscription<web.Event>>[];
  web.HTMLElement? _element;
  late double _height = widget.chat
      ? 50
      : _line * (widget.long ? 3 : 1) + _around;

  /// Grows with its text, from the first number of lines to the second.
  bool get _grows => widget.code || widget.long;

  /// Fingers that Flutter still believes are down.
  final _down = <int>{};

  // Both kinds of element have these, but share no type that does.
  String get _text => switch (_element) {
    final web.HTMLTextAreaElement e when _grows => e.value,
    final e? => (e as web.HTMLInputElement).value,
    null => '',
  };

  set _text(String text) {
    if (_element case final e?) {
      if (_grows) {
        (e as web.HTMLTextAreaElement).value = text;
      } else {
        (e as web.HTMLInputElement).value = text;
      }
    }
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_show);
    _roomTaken.addListener(_keepInView);
  }

  @override
  void didUpdateWidget(IphoneField old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_show);
      widget.controller.addListener(_show);
      _show();
    }
    _style();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _style();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_show);
    _roomTaken.removeListener(_keepInView);
    for (final e in _events) {
      e.cancel();
    }
    super.dispose();
  }

  void _keepInView() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _element != null && web.document.activeElement == _element) {
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    }
  });

  void _created(Object element) {
    final e = _element = element as web.HTMLElement;
    e
      ..className = widget.chat
          ? 'field chat talk'
          : widget.search
          ? 'field chat'
          : widget.long
          ? 'field long'
          : 'field'
      ..setAttribute('aria-label', widget.label)
      ..setAttribute('placeholder', widget.hint ?? '')
      ..setAttribute('maxlength', '${widget.maxLength}')
      ..setAttribute('autocomplete', 'off')
      ..setAttribute('autocorrect', widget.code ? 'off' : 'on')
      ..setAttribute('autocapitalize', widget.code ? 'characters' : 'sentences')
      ..setAttribute(
        'enterkeyhint',
        widget.long
            ? 'enter'
            : widget.chat
            ? 'send'
            : widget.search
            ? 'search'
            : 'done',
      )
      ..setAttribute('inputmode', widget.money ? 'decimal' : 'text');
    if (widget.pencil) e.style.paddingRight = '50px';
    if (widget.code) e.setAttribute('spellcheck', 'false');
    _text = widget.controller.text;
    _style();
    void on(String name, void Function(web.Event) then) =>
        _events.add(web.EventStreamProvider(name).forTarget(e).listen(then));
    on('input', (_) {
      final text = _text;
      widget.controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    });
    on('fielddone', (_) {
      if (!widget.chat) e.blur();
      widget.onDone?.call();
    });
    // iOS 27 stops reporting a finger that it uses to move the cursor or open
    // the paste menu. Flutter would wait for that finger forever.
    on('pointerdown', (event) {
      _down.add((event as web.PointerEvent).pointerId);
    });
    for (final name in ['pointerup', 'pointercancel']) {
      on(name, (event) => _down.remove((event as web.PointerEvent).pointerId));
    }
    for (final name in ['touchend', 'touchcancel']) {
      on(name, (event) {
        if ((event as web.TouchEvent).targetTouches.length > 0) return;
        for (final id in _down.toList()) {
          e.dispatchEvent(
            web.PointerEvent(
              'pointercancel',
              web.PointerEventInit(
                pointerId: id,
                pointerType: 'touch',
                bubbles: true,
              ),
            ),
          );
        }
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  /// Shows text that the app put in, such as a pasted code.
  void _show() {
    if (_text != widget.controller.text) _text = widget.controller.text;
    _measure();
  }

  /// A code grows to three lines, a long text to six.
  void _measure() {
    final e = _element;
    if (!_grows || e == null || !mounted) return;
    e.style.height = '0';
    final lines = ((e.scrollHeight - _around) / _line).round().clamp(
      widget.long ? 3 : 1,
      widget.long ? 6 : 3,
    );
    e.style.height = '100%';
    final height = lines * _line + _around;
    if (height != _height) setState(() => _height = height);
  }

  void _style() {
    final e = _element;
    if (e == null) return;
    String css(Color c) =>
        '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final p = widget.palette;
    e.style
      ..setProperty('--ink', css(p.ink))
      ..setProperty('--quiet', css(p.quiet))
      ..setProperty('--card', css(p.card))
      ..setProperty('--link', css(p.link))
      // A field under another panel must not catch that panel's taps.
      ..pointerEvents = ModalRoute.isCurrentOf(context) ?? true
          ? 'auto'
          : 'none';
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _height,
    // A tap anywhere but on a field puts the keyboard away.
    child: TapRegion(
      groupId: IphoneField,
      onTapUpOutside: (_) => _element?.blur(),
      child: HtmlElementView.fromTagName(
        tagName: _grows ? 'textarea' : 'input',
        onElementCreated: _created,
      ),
    ),
  );
}

/// Tells the app how much of the screen the keyboard covers. Flutter only works
/// that out for its own text fields.
class IphoneKeyboardRoom extends StatefulWidget {
  const IphoneKeyboardRoom({super.key, required this.child});
  final Widget child;
  @override
  State<IphoneKeyboardRoom> createState() => _IphoneKeyboardRoomState();
}

class _IphoneKeyboardRoomState extends State<IphoneKeyboardRoom>
    with SingleTickerProviderStateMixin {
  /// The browser drops the focus of a field that is out of sight, even for one
  /// frame. So the room grows in steps smaller than a field, and the field
  /// scrolls back into view after each step.
  static const _step = 30.0;
  late final _ticker = createTicker((_) => _grow());
  late final JSFunction _listener = _measure.toJS;
  final _view = web.window.visualViewport;
  double _covered = 0, _target = 0;

  @override
  void initState() {
    super.initState();
    if (!onIphoneWeb) return;
    _view?.addEventListener('resize', _listener);
    _view?.addEventListener('scroll', _listener);
  }

  @override
  void dispose() {
    _view?.removeEventListener('resize', _listener);
    _view?.removeEventListener('scroll', _listener);
    _ticker.dispose();
    super.dispose();
  }

  void _measure(web.Event event) {
    final view = _view!;
    // Safari slides the page up to show the field. The app makes room itself.
    if (event.type == 'resize' && view.offsetTop > 0) {
      web.window.scrollTo(0.toJS, 0);
    }
    final page = web.document.documentElement!.clientHeight;
    final covered = page - view.height - view.offsetTop;
    // Less than this is a browser bar. Zooming in also makes the view smaller.
    _target = covered < 80 || view.scale > 1.01 ? 0 : covered;
    if (_target > _covered) {
      if (!_ticker.isActive) _ticker.start();
    } else {
      _ticker.stop();
      if (_target != _covered) setState(() => _covered = _target);
      _roomTaken.value = _covered;
    }
  }

  void _grow() {
    setState(() => _covered = min(_target, _covered + _step));
    _roomTaken.value = _covered;
    if (_covered == _target) _ticker.stop();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: _covered == 0
          ? media
          : media.copyWith(
              viewInsets: media.viewInsets.copyWith(
                bottom: max(media.viewInsets.bottom, _covered),
              ),
              padding: media.padding.copyWith(bottom: 0),
            ),
      child: widget.child,
    );
  }
}
