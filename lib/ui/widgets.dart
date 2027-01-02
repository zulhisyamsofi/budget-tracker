import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bug_report.dart';
import '../data/language.dart';
import 'emoji_text.dart';
import 'iphone_field.dart';
import 'motion.dart';
import 'palette.dart';
import 'scope.dart';

export '../data/days.dart';

TextStyle big(double size) => TextStyle(
  fontSize: size,
  height: 1.08,
  fontWeight: FontWeight.w700,
  letterSpacing: -0.045 * size,
);

/// A coloured, rounded surface that can be tapped.
class Tap extends StatefulWidget {
  const Tap({
    super.key,
    required this.child,
    this.onTap,
    this.onHold,
    this.colour,
    this.ink,
    this.radius = 24,
    this.corners,
    this.padding = EdgeInsets.zero,
    this.label,
    this.selected,
  });
  final Widget child;
  final VoidCallback? onTap, onHold;
  final Color? colour, ink;
  final double radius;
  final BorderRadius? corners;
  final EdgeInsets padding;
  final String? label;
  final bool? selected;
  @override
  State<Tap> createState() => _TapState();
}

class _TapState extends State<Tap> {
  final _squash = GlobalKey<SquashState>();

  @override
  Widget build(BuildContext context) {
    final shape = widget.corners ?? BorderRadius.circular(widget.radius);
    final p = Scope.of(context).palette;
    final colourInk = widget.ink ?? p.ink;
    final edge = p.edgeOf(widget.colour);
    return Semantics(
      button: widget.onTap != null,
      selected: widget.selected,
      label: widget.label,
      child: Squash(
        key: _squash,
        child: Material(
          color: widget.colour ?? Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: shape,
            side: edge == null ? BorderSide.none : BorderSide(color: edge),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            onLongPress: widget.onHold,
            onTapDown: widget.onTap == null
                ? null
                : (_) => _squash.currentState?.press(),
            onTapUp: widget.onTap == null
                ? null
                : (_) => _squash.currentState?.release(),
            onTapCancel: () => _squash.currentState?.release(),
            child: IconTheme.merge(
              data: IconThemeData(color: colourInk),
              child: DefaultTextStyle.merge(
                style: TextStyle(color: colourInk),
                child: Padding(padding: widget.padding, child: widget.child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class BigButton extends StatelessWidget {
  const BigButton(this.text, {super.key, this.onTap, this.colour, this.ink});
  final String text;
  final VoidCallback? onTap;
  final Color? colour, ink;

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: Tap(
        onTap: onTap,
        colour: colour ?? p.ink,
        ink: ink ?? p.back,
        radius: 30,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

/// Around the talk, where chips, links and cards are smaller than on the other
/// pages. A panel that opens from the talk is not in it.
class Small extends InheritedWidget {
  const Small({super.key, required super.child});
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Small>() != null;
  @override
  bool updateShouldNotify(Small old) => false;
}

/// Anything smaller is hard to hit with a finger.
const tapSize = 48.0;

/// Text that can be tapped.
TextStyle linkStyle(Palette p) => TextStyle(
  color: p.link,
  fontWeight: FontWeight.w700,
  decoration: TextDecoration.underline,
  decorationColor: p.link,
);

class LinkButton extends StatelessWidget {
  const LinkButton(
    this.text, {
    super.key,
    required this.onTap,
    this.under = false,
  });
  final String text;
  final VoidCallback onTap;

  /// Close under the message it is about, in line with its text. The room for
  /// a finger is all below it.
  final bool under;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    final small = Small.of(context);
    if (under) {
      return Tap(
        onTap: onTap,
        radius: 14,
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
        child: Text(text, style: linkStyle(p)),
      );
    }
    return Tap(
      onTap: onTap,
      radius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: small ? 40 : tapSize),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: small ? 8 : 12),
            child: Text(text, style: linkStyle(p)),
          ),
        ),
      ),
    );
  }
}

class Quiet extends StatelessWidget {
  const Quiet(this.text, {super.key, this.size = 15, this.align});
  final String text;
  final double size;
  final TextAlign? align;
  @override
  Widget build(BuildContext context) => Words(
    text,
    align: align,
    style: TextStyle(fontSize: size, color: Scope.of(context).palette.quiet),
  );
}

/// A name on the left and an amount on the right.
class RowCard extends StatelessWidget {
  const RowCard(
    this.title, {
    super.key,
    this.sub,
    this.value,
    this.valueColour,
    this.icon,
    this.onTap,
  });
  final String title;
  final String? sub, value;
  final Color? valueColour;
  final IconData? icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    colour: Scope.of(context).palette.card,
    child: Container(
      constraints: BoxConstraints(minHeight: Small.of(context) ? 52 : 64),
      padding: Small.of(context)
          ? const EdgeInsets.symmetric(horizontal: 16, vertical: 9)
          : const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Words(
                  title,
                  style: TextStyle(
                    fontSize: Small.of(context) ? 15 : 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (sub != null) Quiet(sub!, size: Small.of(context) ? 13 : 15),
              ],
            ),
          ),
          if (value != null) ...[
            const SizedBox(width: 12),
            Text(value!, style: big(23).copyWith(color: valueColour)),
          ],
          if (icon != null) Icon(icon),
        ],
      ),
    ),
  );
}

EdgeInsets chipPadding(BuildContext context) => Small.of(context)
    ? const EdgeInsets.symmetric(horizontal: 13, vertical: 10)
    : const EdgeInsets.symmetric(horizontal: 16, vertical: 12);

TextStyle chipStyle(BuildContext context) => TextStyle(
  fontSize: Small.of(context) ? 13 : 15,
  fontWeight: FontWeight.w600,
);

class Chips<T> extends StatelessWidget {
  const Chips(this.options, this.selected, this.onPick, {super.key});
  final Map<T, String> options;
  final T? selected;
  final ValueChanged<T> onPick;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final MapEntry(:key, :value) in options.entries)
          Tap(
            onTap: () => onPick(key),
            selected: key == selected,
            colour: key == selected ? p.mine : p.card,
            ink: key == selected ? p.onMine : p.ink,
            radius: 22,
            padding: chipPadding(context),
            child: Words(value, style: chipStyle(context)),
          ),
      ],
    );
  }
}

/// Two or three choices side by side, one of them picked.
class Choice<T> extends StatelessWidget {
  const Choice(this.options, this.selected, this.onPick, {super.key});
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onPick;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return Row(
      spacing: 8,
      children: [
        for (final MapEntry(:key, :value) in options.entries)
          Expanded(
            child: Tap(
              onTap: () => onPick(key),
              selected: key == selected,
              colour: key == selected ? p.ink : p.card,
              ink: key == selected ? p.back : p.ink,
              child: Container(
                constraints: const BoxConstraints(minHeight: 52),
                alignment: Alignment.center,
                padding: const EdgeInsets.all(8),
                child: Text(
                  value,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Names the group of rows under it.
class Heading extends StatelessWidget {
  const Heading(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
      child: Quiet(text, size: 16),
    ),
  );
}

class Labelled extends StatelessWidget {
  const Labelled(this.label, this.child, {super.key, this.info});
  final String label;
  final Widget child;

  /// A button right after the label, see [InfoButton].
  final Widget? info;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: EdgeInsets.fromLTRB(4, 0, 4, info == null ? 6 : 0),
        child: info == null
            ? Quiet(label)
            : Row(
                children: [
                  Flexible(child: Quiet(label)),
                  info!,
                ],
              ),
      ),
      child,
    ],
  );
}

/// A small "i" that opens more about what it stands next to.
class InfoButton extends StatelessWidget {
  const InfoButton(
    this.tooltip, {
    super.key,
    required this.onTap,
    this.size = 21,
  });
  final String tooltip;
  final double size;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onTap,
    constraints: const BoxConstraints.tightFor(width: 44, height: 40),
    padding: EdgeInsets.zero,
    style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
    icon: Icon(
      Icons.info_outline_rounded,
      size: size,
      color: Scope.of(context).palette.link,
    ),
  );
}

class Field extends StatelessWidget {
  const Field(
    this.label,
    this.controller, {
    super.key,
    this.hint,
    this.money = false,
    this.autofocus = false,
    this.code = false,
    this.chat = false,
    this.search = false,
    this.long = false,
    this.onDone,
    this.info,
    this.saved = false,
  });
  final String label;
  final String? hint;
  final TextEditingController controller;

  /// An invite or recovery code, or the whole message around it.
  final bool code;
  final bool money, autofocus;

  /// The chat bar: no label above it, and the keyboard stays after sending.
  final bool chat;

  /// Round and without a label above it, like the chat bar.
  final bool search;

  /// Several lines of text. Enter starts a new one.
  final bool long;
  final VoidCallback? onDone;

  /// A button right after the label.
  final Widget? info;

  /// It changes something that was saved before, so a pencil in it tells it
  /// from the cards around it, which only show something.
  final bool saved;
  @override
  Widget build(BuildContext context) {
    assert(
      context.findAncestorWidgetOfExactType<SheetFrame>()?.edits != null ||
          context.findAncestorWidgetOfExactType<SheetFrame>() == null,
      'Give the SheetFrame around "$label" its edits, so it asks before they '
      'are lost.',
    );
    final p = Scope.of(context).palette;
    // iPhones zoom in on a field with text below 16.
    final style = TextStyle(
      fontSize: chat ? 17 : 20,
      fontWeight: FontWeight.w600,
    );
    final maxLength = long
        ? longestReport
        : code
        ? 1000
        : chat
        ? 500
        : 60;
    Widget labelled(Widget field) =>
        chat || search ? field : Labelled(label, field, info: info);
    // Next to the text and not a button: the whole field takes the tap.
    final pencil = Icon(Icons.edit_rounded, size: 20, color: p.quiet);
    // No autofocus here: iOS shows no keyboard until the person taps.
    // In the walkthrough nothing is typed, and a real input would lie over the
    // card.
    if (onIphoneWeb && !Scope.of(context).walk) {
      final field = IphoneField(
        label: label,
        controller: controller,
        palette: p,
        maxLength: maxLength,
        hint: hint,
        money: money,
        code: code,
        chat: chat,
        search: search,
        long: long,
        pencil: saved,
        onDone: onDone,
      );
      return labelled(
        !saved
            ? field
            : Stack(
                alignment: Alignment.centerRight,
                children: [
                  field,
                  Padding(
                    padding: const EdgeInsets.only(right: 18),
                    child: IgnorePointer(child: pencil),
                  ),
                ],
              ),
      );
    }
    return labelled(
      Semantics(
        label: label,
        child: TextField(
          controller: controller,
          autofocus: autofocus,
          maxLength: maxLength,
          maxLines: long
              ? 6
              : code
              ? 3
              // A pasted list keeps its lines, and Enter still sends.
              : chat
              ? 4
              : 1,
          minLines: long ? 3 : 1,
          autocorrect: !code,
          enableSuggestions: !code,
          keyboardType: money
              ? const TextInputType.numberWithOptions(decimal: true)
              : long
              ? TextInputType.multiline
              : TextInputType.text,
          textCapitalization: code
              ? TextCapitalization.characters
              : TextCapitalization.sentences,
          textInputAction: long
              ? TextInputAction.newline
              : chat
              ? TextInputAction.send
              : search
              ? TextInputAction.search
              : TextInputAction.done,
          onEditingComplete: chat ? () {} : null,
          onSubmitted: (_) => onDone?.call(),
          style: style.copyWith(color: p.ink),
          cursorColor: p.link,
          decoration: InputDecoration(
            counterText: '',
            hintText: hint,
            hintStyle: style.copyWith(color: p.quiet),
            hintMaxLines: long ? 3 : null,
            filled: true,
            fillColor: p.card,
            suffixIcon: saved
                ? Padding(
                    padding: const EdgeInsets.only(left: 12, right: 18),
                    child: pencil,
                  )
                : null,
            suffixIconConstraints: const BoxConstraints(),
            contentPadding: chat
                ? const EdgeInsets.symmetric(horizontal: 18, vertical: 14)
                : const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(chat || search ? 31 : 20),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(chat || search ? 31 : 20),
              borderSide: chat || search
                  ? BorderSide.none
                  : BorderSide(color: p.ink, width: 2),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens a panel from the bottom of the screen.
Future<T?> openSheet<T>(BuildContext context, Widget child) {
  Scope.of(context).notice.clear();
  // Else the keyboard comes back for the chat bar when the panel closes.
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    constraints: const BoxConstraints(maxWidth: 520),
    builder: (_) => child,
  );
}

/// Asks before what someone filled in is lost. True when it may go.
Future<bool> mayDiscard(BuildContext context) async =>
    await openSheet<bool>(
      context,
      Builder(
        builder: (sheet) {
          final p = Scope.of(sheet).palette;
          return SheetFrame(
            title: tr('Discard your changes?'),
            children: [
              Quiet(tr('What you filled in is not saved yet.'), size: 17),
              BigButton(
                tr('Keep editing'),
                colour: p.mine,
                ink: p.onMine,
                onTap: () => Navigator.pop(sheet, false),
              ),
              BigButton(
                tr('Discard'),
                colour: p.card,
                ink: p.ink,
                onTap: () => Navigator.pop(sheet, true),
              ),
            ],
          );
        },
      ),
    ) ??
    false;

/// Closes the app like the back button does, but asks first.
Future<void> leaveApp(BuildContext context) async {
  if (await mayDiscard(context)) await SystemNavigator.pop();
}

/// The way back at the top of a page, in line with the title under it.
class BackArrow extends StatelessWidget {
  const BackArrow({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: IconButton(
      tooltip: tr('Back'),
      onPressed: onTap,
      padding: EdgeInsets.zero,
      alignment: Alignment.centerLeft,
      icon: Icon(
        Icons.arrow_back_rounded,
        color: Scope.of(context).palette.ink,
      ),
    ),
  );
}

/// A panel with a title and a cross. With [edits], closing it asks first when
/// something was changed. Saving closes it with [Navigator.pop] and never asks.
class SheetFrame extends StatefulWidget {
  const SheetFrame({
    super.key,
    required this.title,
    required this.children,
    this.edits,
    this.before,
    this.ownBack = false,
    this.back = false,
  });
  final String title;
  final List<Widget> children;

  /// What is filled in now, as something that can be compared with ==.
  final Object? edits;

  /// What [edits] was at the start. Left out, it is the first one seen.
  final Object? before;

  /// The sheet has steps, and does its own thing on back or a tap outside.
  final bool ownBack;

  /// Opened from another sheet, to read: an arrow back instead of the cross,
  /// which stays at the top while the words scroll.
  final bool back;
  @override
  State<SheetFrame> createState() => _SheetFrameState();
}

class _SheetFrameState extends State<SheetFrame> {
  late Object? _before = widget.before ?? widget.edits;

  /// How far a finger went down.
  var _down = 0.0;

  bool get _changed => widget.edits != null && widget.edits != _before;

  @override
  void didUpdateWidget(SheetFrame old) {
    super.didUpdateWidget(old);
    _before = widget.before ?? _before ?? widget.edits;
  }

  Future<void> _close() async {
    if (_changed && !await mayDiscard(context)) return;
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final changed = _changed;
    return PopScope(
      canPop: widget.ownBack || !changed,
      onPopInvokedWithResult: (popped, _) {
        // Something else in the sheet may have held it back, not this.
        if (!popped && changed && !widget.ownBack) _close();
      },
      // Flutter closes a sheet that is swiped down without asking PopScope, so
      // once something is changed the swipe is caught here.
      child: GestureDetector(
        onVerticalDragStart: changed ? (_) => _down = 0 : null,
        onVerticalDragUpdate: changed ? (d) => _down += d.delta.dy : null,
        onVerticalDragEnd: changed
            ? (d) {
                if (_down > 80 || d.velocity.pixelsPerSecond.dy > 700) _close();
              }
            : null,
        child: _panel(context),
      ),
    );
  }

  Widget _panel(BuildContext context) {
    final p = Scope.of(context).palette;
    final title = Expanded(
      child: Words(widget.title, style: big(28).copyWith(color: p.ink)),
    );
    final top = Row(
      children: widget.back
          ? [
              IconButton(
                tooltip: tr('Back'),
                onPressed: _close,
                icon: Icon(Icons.arrow_back_rounded, color: p.ink),
              ),
              const SizedBox(width: 4),
              title,
            ]
          : [
              const SizedBox(width: 4),
              title,
              IconButton(
                tooltip: tr('Close'),
                onPressed: _close,
                icon: Icon(Icons.close_rounded, color: p.ink),
              ),
            ],
    );
    final body = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        18,
        widget.back ? 6 : 16,
        18,
        20 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [if (!widget.back) top, ...widget.children],
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Material(
        color: p.back,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        clipBehavior: Clip.antiAlias,
        child: widget.back
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 16, 18, 8),
                    child: top,
                  ),
                  Flexible(child: body),
                ],
              )
            : body,
      ),
    );
  }
}

/// A scrolling page whose last widget sits at the bottom when there's room.
class Screen extends StatelessWidget {
  const Screen({super.key, required this.children, this.bottom});
  final List<Widget> children;
  final Widget? bottom;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
          children: children,
        ),
      ),
      if (bottom != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: SizedBox(width: double.infinity, child: bottom),
        ),
    ],
  );
}
