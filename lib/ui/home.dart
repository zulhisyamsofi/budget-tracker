import 'dart:math';

import 'package:flutter/material.dart';

import '../data/book.dart';
import '../data/chat.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../data/replies.dart';
import 'budget_sheets.dart';
import 'iphone_field.dart';
import 'money_text.dart';
import 'palette.dart';
import 'reactions.dart';
import 'scope.dart';
import 'spend_sheet.dart';
import 'widgets.dart';
import 'win.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context) =>
      Scope.of(context).data.settings['layout'] == 'grid'
      ? const _Grid()
      : const _Chat();
}

/// How many budgets a list shows before the rest move behind "See all".
const shortList = 6;

class SeeAll extends StatelessWidget {
  const SeeAll({super.key});
  @override
  Widget build(BuildContext context) => LinkButton(
    'See all ${Scope.of(context).data.book.budgets.length} categories',
    onTap: () => openSheet(context, const EveryBudgetSheet()),
  );
}

/// Every budget at a glance.
class EveryBudgetSheet extends StatelessWidget {
  const EveryBudgetSheet({super.key});
  @override
  Widget build(BuildContext context) => SheetFrame(
    title: 'All categories',
    children: [
      BudgetTiles(Scope.of(context).data.book.budgets),
      const Align(alignment: Alignment.centerLeft, child: AddCategory()),
    ],
  );
}

class AddCategory extends StatelessWidget {
  const AddCategory({super.key});
  @override
  Widget build(BuildContext context) => LinkButton(
    'Add a category',
    onTap: () => openSheet(context, const NewBudgetSheet()),
  );
}

/// Budgets three to a row, each with what is left.
class BudgetTiles extends StatelessWidget {
  const BudgetTiles(this.budgets, {super.key});
  final List<Budget> budgets;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final book = scope.data.book;
    return LayoutBuilder(
      builder: (context, box) => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final b in budgets)
            SizedBox(
              width: (box.maxWidth - 12.01) / 3,
              child: Tap(
                onTap: () => openSheet(context, BudgetSheet(b)),
                colour: p.card,
                radius: 16,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, color: p.quiet),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        leftText(book, b, scope.data.month),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String leftText(Book book, Budget budget, String month) {
  if (budget.id == billsBudget &&
      book.allBillsPaid(month) &&
      book.left(budget, month) >= 0) {
    return 'Paid';
  }
  if (budget.monthly == 0) {
    final spent = book.spent(budget.id, month);
    return spent == 0 ? 'Set' : '${amount(spent)} spent';
  }
  final left = book.left(budget, month);
  return left < 0 ? '${amount(-left)} over' : rm(left);
}

/// The one big number, and what it means.
({int sen, String over, String under}) headline(Book book, DateTime today) {
  final month = Book.monthOf(today);
  final days = daysLeft(today);
  final time = switch (days) {
    0 => 'last day',
    1 => '1 more day',
    _ => '$days more days',
  };
  if (book.planned.isEmpty) {
    final spent = book.spends(month).fold(0, (sum, e) => sum + e.sen);
    return (sen: spent, over: 'spent in', under: months[today.month - 1]);
  }
  final left = book.leftTotal(month);
  return (
    sen: left,
    over: left < 0
        ? 'over budget${days == 0 ? ' on the' : ' with'}'
        : days == 0
        ? 'left for the'
        : 'left for',
    under: time,
  );
}

class _BigNumber extends StatelessWidget {
  const _BigNumber(this.sen, this.size);
  final int sen;
  final double size;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final data = scope.data;
    final plan = data.book.planTotal();
    return MoneyText(
      // A new month, another plan or the other space is not a spend.
      key: ValueKey((data.shared, data.month, plan)),
      sen,
      size: size,
      colour: sen < 0 ? scope.palette.down : null,
      // Without a plan it adds up what was spent, and nothing goes down.
      still: plan == 0,
    );
  }
}

class _SetBudgets extends StatelessWidget {
  const _SetBudgets();
  @override
  Widget build(BuildContext context) => RowCard(
    'Set your budgets',
    sub: 'See what you have left, not only what you spent.',
    icon: Icons.chevron_right_rounded,
    onTap: () => openSheet(context, const AllBudgetsSheet()),
  );
}

class _Chat extends StatefulWidget {
  const _Chat();
  @override
  State<_Chat> createState() => _ChatState();
}

class _ChatState extends State<_Chat> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final book = scope.data.book;
    final today = scope.data.now;
    final head = headline(book, today);
    final entries = book.entries.reversed.toList();
    final win = book.weekWin(today);
    final waiting = scope.data.waiting;
    final back = scope.palette.back;
    return LayoutBuilder(
      builder: (context, screen) => Column(
        children: [
          // The keyboard takes half the screen. What is left is for the talk.
          if (screen.maxHeight >= 300)
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(child: _BigNumber(head.sen, 46)),
                  const SizedBox(width: 12),
                  Quiet('${head.over}\n${head.under}', align: TextAlign.end),
                ],
              ),
            ),
          if (screen.maxHeight >= _roomy) const _AllCategories(),
          Expanded(
            child: _FadingTop(
              back,
              child: ListView.builder(
                key: const ValueKey('talk'),
                controller: _scroll,
                reverse: true,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(18, 30, 18, 12),
                itemCount: entries.length + 1,
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (entries.isEmpty && waiting.isEmpty)
                          const _Bubble(
                            mine: false,
                            title: 'Tell me what you spend',
                            text:
                                'Write it like a message, such as “Lunch 18”.',
                          ),
                        if (book.planned.isEmpty)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: _SetBudgets(),
                          ),
                        if (win != null)
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text('You kept to your plan last week. '),
                              LinkButton(
                                'See how you did',
                                onTap: () => showWeek(context, win),
                              ),
                            ],
                          ),
                        for (final (i, w) in waiting.indexed)
                          _WaitingView(i, w, low: screen.maxHeight < _roomy),
                      ],
                    );
                  }
                  final entry = entries[i - 1];
                  final first =
                      i == entries.length || entries[i].day != entry.day;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (first)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Quiet(
                            dayName(entry.day, today),
                            align: TextAlign.center,
                          ),
                        ),
                      _EntryView(entry),
                    ],
                  );
                },
              ),
            ),
          ),
          _ChatBar(
            key: const ValueKey('bar'),
            // Back to the newest message, where the reply is.
            onSent: () => _scroll.jumpTo(0),
          ),
        ],
      ),
    );
  }
}

/// Opens every category with what is left in each.
class _AllCategories extends StatelessWidget {
  const _AllCategories();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18),
    child: Tap(
      onTap: () => openSheet(context, const EveryBudgetSheet()),
      colour: Scope.of(context).palette.card,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(20, 10, 12, 10),
      child: const Row(
        children: [
          Expanded(
            child: Text(
              'All categories',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          Icon(Icons.chevron_right_rounded),
        ],
      ),
    ),
  );
}

/// Lets what scrolls up melt into the background, not end at a hard line.
class _FadingTop extends StatelessWidget {
  const _FadingTop(this.back, {required this.child});
  final Color back;
  final Widget child;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: child),
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        height: 34,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [back, back.withValues(alpha: 0)],
                // First a clear gap under the header.
                stops: const [0.3, 1],
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

/// Below this height, most likely with the keyboard up, the talk goes first.
const _roomy = 500.0;

const _whichBudget = 'Which category should I take it from?';

/// Where to write. Empty, its button opens the form with every detail. With
/// something in it, the button sends.
class _ChatBar extends StatefulWidget {
  const _ChatBar({super.key, required this.onSent});
  final VoidCallback onSent;
  @override
  State<_ChatBar> createState() => _ChatBarState();
}

class _ChatBarState extends State<_ChatBar> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _send() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    _text.clear();
    widget.onSent();
    final scope = Scope.of(context);
    scope.notice.clear();
    if (scope.data.say(text) case final undo?) {
      scope.notice.show('Added to another day', undo);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(32),
        ),
        child: Row(
          children: [
            Expanded(
              child: Field(
                'Message',
                _text,
                hint: 'What did you spend?',
                chat: true,
                onDone: _send,
              ),
            ),
            // Tapping it must not put the keyboard away.
            TextFieldTapRegion(
              child: TapRegion(
                groupId: IphoneField,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: ListenableBuilder(
                    listenable: _text,
                    builder: (context, _) {
                      final empty = _text.text.trim().isEmpty;
                      return Tap(
                        onTap: empty
                            ? () => openSheet(context, const SpendSheet())
                            : _send,
                        label: empty ? 'Add with details' : 'Send',
                        colour: p.mine,
                        ink: p.onMine,
                        radius: 23,
                        child: SizedBox.square(
                          dimension: 46,
                          child: AnimatedSwitcher(
                            duration: Durations.short3,
                            transitionBuilder: (child, turn) =>
                                ScaleTransition(scale: turn, child: child),
                            child: Icon(
                              empty
                                  ? Icons.add_rounded
                                  : Icons.arrow_upward_rounded,
                              key: ValueKey(empty),
                              size: 28,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A message the app has a question about.
class _WaitingView extends StatelessWidget {
  const _WaitingView(this.index, this.waiting, {required this.low});
  final int index;
  final Waiting waiting;

  /// Little room, so the answers take one row that scrolls sideways.
  final bool low;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final data = scope.data;
    final book = data.book;
    final read = data.readWaiting(waiting);
    final missing = read.missing ?? Missing.budget;
    final tried = waiting.tried;
    void take(String budget, {String? bill}) {
      final undo = data.answer(index, budget, bill: bill);
      scope.notice.clear();
      if (undo != null) scope.notice.show('Added to another day', undo);
    }

    void add(String name) =>
        openSheet(context, NewBudgetSheet(name: name, onAdded: take));
    final shown = book.mostUsed(shortList, data.now);
    Widget answers(Widget chips) => low
        ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: chips)
        : chips;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          _Bubble(
            mine: true,
            title: read.name.isNotEmpty
                ? read.name
                : missing == Missing.bill
                ? 'Bill'
                : waiting.text,
            text: waiting.day == data.today
                ? null
                : dayName(waiting.day, data.now),
            value:
                read.sen == null || read.name.isEmpty && missing != Missing.bill
                ? null
                : amount(read.sen!),
          ),
          if (tried != null) ...[
            const _Bubble(mine: false, text: _whichBudget),
            _Bubble(mine: true, title: tried),
          ],
          Semantics(
            liveRegion: true,
            child: _Bubble(
              mine: false,
              text: switch (missing) {
                Missing.amount when read.talk => notASpend,
                Missing.amount =>
                  'How much was it? Just send the price, like “18”.',
                Missing.name => 'What was it for?',
                Missing.bill => 'Which bill was it?',
                Missing.budget when tried != null =>
                  'I don’t have “$tried”. Pick one of these, or add it.',
                Missing.budget => _whichBudget,
              },
            ),
          ),
          if (missing == Missing.bill && book.bills.isNotEmpty)
            answers(
              Chips<String>(
                {for (final b in book.bills) b.name: b.name},
                null,
                (name) => take(billsBudget, bill: name),
              ),
            ),
          if (missing == Missing.name || missing == Missing.budget)
            answers(
              Chips<String>(
                {
                  for (final b in shown) b.id: b.name,
                  if (shown.length < book.budgets.length)
                    '': 'See all ${book.budgets.length}',
                  '+': tried == null ? '+ New' : '+ Add “$tried”',
                },
                null,
                (id) => switch (id) {
                  '' => openSheet(context, _PickBudget(take)),
                  '+' => add(
                    tried == null
                        ? ''
                        : tried[0].toUpperCase() + tried.substring(1),
                  ),
                  _ => take(id),
                },
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: LinkButton(
              read.talk ? 'Clear this' : 'Don’t add this',
              onTap: () => scope.notice.show(
                read.talk ? 'Cleared' : 'Not added',
                data.dropWaiting(index),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Every category, to answer the chat's question with.
class _PickBudget extends StatelessWidget {
  const _PickBudget(this.onPick);
  final ValueChanged<String> onPick;
  @override
  Widget build(BuildContext context) => SheetFrame(
    title: 'Which category?',
    children: [
      Chips<String>(
        {for (final b in Scope.of(context).data.book.budgets) b.id: b.name},
        null,
        (id) {
          Navigator.pop(context);
          onPick(id);
        },
      ),
    ],
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.mine,
    this.other = false,
    this.title,
    this.text,
    this.value,
    this.onTap,
    this.beside,
  });
  final bool mine;

  /// Written by another member of the family.
  final bool other;
  final String? title, text, value;
  final VoidCallback? onTap;

  /// A small button next to it.
  final Widget? beside;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    const round = Radius.circular(24), sharp = Radius.circular(6);
    final bubble = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 310),
      child: Tap(
        onTap: onTap,
        colour: mine
            ? p.mine
            : other
            ? p.card
            : p.theirs,
        ink: mine
            ? p.onMine
            : other
            ? p.ink
            : p.onTheirs,
        corners: BorderRadius.only(
          topLeft: round,
          topRight: round,
          bottomLeft: mine ? round : sharp,
          bottomRight: mine ? sharp : round,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null)
                    Text(
                      title!,
                      style: TextStyle(
                        fontSize: mine || other ? 18 : 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  if (text != null)
                    Text(
                      text!,
                      style: TextStyle(fontSize: mine || other ? 14 : 17),
                    ),
                ],
              ),
            ),
            if (value != null) ...[
              const SizedBox(width: 20),
              Text(value!, style: big(24)),
            ],
          ],
        ),
      ),
    );
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: beside == null
          ? bubble
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (mine) beside!,
                Flexible(child: bubble),
                if (!mine) beside!,
              ],
            ),
    );
  }
}

class _EntryView extends StatefulWidget {
  _EntryView(this.entry) : super(key: ValueKey(entry.id));
  final Entry entry;
  @override
  State<_EntryView> createState() => _EntryViewState();
}

class _EntryViewState extends State<_EntryView> {
  /// The emojis to react with are on show.
  var _picking = false;

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final scope = Scope.of(context);
    final book = scope.data.book;
    void pick() => setState(() => _picking = !_picking);
    void open() => openSheet(
      context,
      entry.kind == Kind.spend && scope.data.canChange(entry)
          ? SpendSheet(edit: entry)
          : EntrySheet(entry),
    );
    // In the family space, the member who added it when that isn't me.
    final other = scope.data.shared && !scope.data.canChange(entry)
        ? scope.data.family.nameOf(entry.by)
        : null;
    if (entry.kind != Kind.spend && entry.kind != Kind.income) {
      return Center(
        child: Tap(
          onTap: open,
          radius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Quiet(
            other == null
                ? describe(book, entry)
                : '$other: ${describe(book, entry)}',
            align: TextAlign.center,
          ),
        ),
      );
    }
    final budget = book.budget(entry.budget);
    // A family record keeps its wallet on the phone that paid.
    final wallet = scope.data.shared
        ? scope.data.walletSide(entry)?.wallet
        : entry.wallet;
    final from = scope.data.personal.wallet(wallet)?.name;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            // Close enough to read as one with its message.
            spacing: _picking ? 8 : 1,
            children: [
              _Bubble(
                mine: other == null,
                other: other != null,
                title: entry.kind == Kind.income ? 'Money in' : entry.label,
                text: entry.kind == Kind.income
                    ? from
                    : other != null
                    ? [other, ?budget?.name].join(', ')
                    : from == null
                    ? null
                    : 'From $from',
                value:
                    '${entry.kind == Kind.income ? '+' : ''}${amount(entry.sen)}',
                onTap: open,
                beside: scope.data.canReact(entry)
                    ? IconButton(
                        tooltip: _picking ? 'Close reactions' : 'React',
                        onPressed: pick,
                        icon: Icon(
                          _picking
                              ? Icons.close_rounded
                              : Icons.add_reaction_outlined,
                          size: 22,
                          color: scope.palette.quiet,
                        ),
                      )
                    : entry.kind == Kind.spend && other == null
                    ? IconButton(
                        tooltip: 'Remove ${entry.label}',
                        onPressed: () => scope.notice.show(
                          'Removed',
                          scope.data.removeEntry(entry),
                        ),
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 22,
                          color: scope.palette.quiet,
                        ),
                      )
                    : null,
              ),
              if (_picking)
                ReactionPicker(entry, onPicked: pick)
              else if (book.reactionsTo(entry).isNotEmpty)
                Reactions(entry, end: other == null, onTap: pick),
            ],
          ),
          if (budget != null && scope.data.asked.contains(entry.id)) ...[
            const _Bubble(mine: false, text: _whichBudget),
            _Bubble(mine: true, title: budget.name),
          ],
          if (entry.kind == Kind.spend && budget != null)
            _Bubble(
              mine: false,
              text: replyTo(book, budget, entry).text,
              onTap: () => openSheet(context, BudgetSheet(budget)),
            ),
        ],
      ),
    );
  }
}

String describe(Book book, Entry e) {
  final money = rm(e.sen);
  final who = book.debts.where((d) => d.id == e.debt).firstOrNull?.person ?? '';
  final goal = book.jars.where((j) => j.id == e.jar).firstOrNull?.name ?? '';
  return switch (e.kind) {
    Kind.spend => '$money for ${e.label}',
    Kind.income => '$money in',
    Kind.lend => 'You lent $who $money',
    Kind.borrow => 'You borrowed $money from $who',
    Kind.paidBack => '$who paid you back $money',
    Kind.payBack => 'You paid $who back $money',
    Kind.save => '$money saved for $goal',
    Kind.unsave => '$money taken out of $goal',
    Kind.toFamily => '$money for the family, ${e.label}',
    Kind.fromFamily => '$money back from the family, ${e.label}',
  };
}

class _Grid extends StatelessWidget {
  const _Grid();
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final book = scope.data.book;
    final today = scope.data.now;
    final month = scope.data.month;
    final head = headline(book, today);
    final win = book.weekWin(today);
    final plan = book.planTotal();
    final used = plan == 0 ? 0.0 : (plan - book.leftTotal(month)) / plan;
    return LayoutBuilder(
      builder: (context, box) {
        final extra = book.planned.isEmpty || win != null ? 76.0 : 0.0;
        // As many as fit without scrolling, with the link under them.
        final room = box.maxHeight - 126 - 48 - extra;
        final shown = book.mostUsed(max(shortList, room ~/ 76), today);
        final all = shown.length == book.budgets.length;
        final height = (room / shown.length - 8).clamp(68.0, 116.0);
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
          children: [
            SizedBox(
              height: 84,
              child: Row(
                children: [
                  const SizedBox(width: 6),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _BigNumber(head.sen, 38),
                          Text('${head.over} ${head.under}'),
                        ],
                      ),
                    ),
                  ),
                  if (plan > 0)
                    SizedBox.square(
                      dimension: 76,
                      child: CustomPaint(
                        painter: _Ring(
                          used,
                          scope.palette.mine,
                          scope.palette.card,
                        ),
                        child: Center(
                          child: Text.rich(
                            TextSpan(
                              text: '${(used * 100).round()}%',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                height: 1.15,
                              ),
                              children: const [
                                TextSpan(
                                  text: '\nspent',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w400,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            textAlign: TextAlign.center,
                            textScaler: TextScaler.noScaling,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(width: 6),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (book.planned.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: _SetBudgets(),
              )
            else if (win != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: RowCard(
                  'You kept to your plan last week',
                  sub: 'See how you did',
                  icon: Icons.chevron_right_rounded,
                  onTap: () => showWeek(context, win),
                ),
              ),
            for (final b in shown)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _GridRow(b, height),
              ),
            Padding(
              padding: const EdgeInsets.only(left: 14),
              child: Align(
                alignment: Alignment.centerLeft,
                child: all ? const AddCategory() : const SeeAll(),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _GridRow extends StatelessWidget {
  const _GridRow(this.budget, this.height);
  final Budget budget;
  final double height;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final book = scope.data.book;
    final month = scope.data.month;
    final colour = rowColour(budget.id, book.budgets.map((b) => b.id));
    final text = leftText(book, budget, month);
    final paid = text == 'Paid';
    final full = paid
        ? 8
        : budget.monthly == 0
        ? 0
        : (book.left(budget, month) * 8 / budget.monthly).ceil().clamp(0, 8);
    final ink = scope.dark ? p.ink : rowInk;
    final bar = scope.dark ? colour : rowInk;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: IntrinsicHeight(
        child: Material(
          color: scope.dark ? p.card : colour,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Tap(
                  onTap: () => openSheet(context, BudgetSheet(budget)),
                  radius: 0,
                  ink: ink,
                  padding: const EdgeInsets.fromLTRB(18, 8, 14, 8),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 9,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        spacing: 8,
                        children: [
                          Expanded(
                            child: Text(
                              budget.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: big(23),
                            ),
                          ),
                          Text(
                            text,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        spacing: 4,
                        children: [
                          for (var i = 0; i < 8; i++)
                            Expanded(
                              child: Container(
                                height: 8,
                                decoration: BoxDecoration(
                                  color: bar.withValues(
                                    alpha: i < full ? 1 : 0.22,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 8, 8, 8),
                child: Tap(
                  onTap: () =>
                      openSheet(context, SpendSheet(budget: budget.id)),
                  label: 'Add to ${budget.name}',
                  colour: scope.dark ? colour : Colors.white,
                  ink: rowInk,
                  radius: 16,
                  child: SizedBox(
                    width: 58,
                    child: Icon(
                      paid ? Icons.check_rounded : Icons.add_rounded,
                      size: 30,
                    ),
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

class _Ring extends CustomPainter {
  _Ring(this.used, this.on, this.off);
  final double used;
  final Color on, off;
  @override
  void paint(Canvas canvas, Size size) {
    const turn = 6.283185307179586;
    final full = (used * 8).round().clamp(0, 8);
    for (var i = 0; i < 8; i++) {
      canvas.drawArc(
        (Offset.zero & size).deflate(6),
        -turn / 4 + turn * i / 8 + 0.05,
        turn / 8 - 0.1,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..color = i < full ? on : off,
      );
    }
  }

  @override
  bool shouldRepaint(_Ring old) =>
      old.used != used || old.on != on || old.off != off;
}
