import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/guide.dart';
import '../data/ideas.dart';
import '../data/language.dart';
import '../data/bills.dart';
import '../data/app_reactions.dart';
import '../data/book.dart';
import '../data/chat.dart';
import '../data/colours.dart';
import '../data/controller.dart';
import '../data/models.dart';
import '../data/money.dart';
import '../data/money_parser.dart';
import '../data/money_replies.dart';
import '../data/nudges.dart';
import '../data/orders.dart';
import '../data/recap.dart';
import '../data/replies.dart';
import '../data/tips.dart';
import '../data/tour.dart';
import 'aim.dart';
import 'auto_backup.dart';
import 'bills.dart';
import 'budget_sheets.dart';
import 'chat_motion.dart';
import 'day_label.dart';
import 'edit_offer.dart';
import 'emoji_text.dart';
import 'grid_motion.dart';
import 'ideas.dart';
import 'iphone_field.dart';
import 'money_text.dart';
import 'motion.dart';
import 'move_motion.dart';
import 'notice.dart';
import 'nudges.dart';
import 'palette.dart';
import 'reactions.dart';
import 'recap.dart';
import 'scope.dart';
import 'spend_sheet.dart';
import 'tips.dart';
import 'wallets.dart';
import 'widgets.dart';
import 'win.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onHistory,
    required this.onCategory,
    required this.draft,
    required this.onIdea,
    required this.onPlace,
    this.talkAt = 0,
  });

  /// Opens the page that an answer in the chat is about. Null where there are
  /// no other pages.
  final ValueChanged<Spot>? onPlace;

  /// Opens the history of a category in a month, from a reply about it.
  final OpenCategory onCategory;

  /// How far up the talk starts.
  final double talkAt;

  /// Opens the page that a question in the chat is about.
  final ValueChanged<Idea> onIdea;

  /// What is typed in the chat and not sent yet.
  final TextEditingController draft;
  final VoidCallback onHistory;
  @override
  Widget build(BuildContext context) =>
      Scope.of(context).data.settings['layout'] == 'grid'
      ? _Grid(onHistory)
      : _Chat(onHistory, onCategory, draft, onIdea, onPlace, talkAt);
}

/// [month] is written as yyyy-mm, and [talkAt] is where to come back to.
typedef OpenCategory =
    void Function(String budget, String month, double talkAt);

/// How many budgets a list shows before the rest move behind "See all".
const shortList = 6;

class SeeAll extends StatelessWidget {
  const SeeAll({super.key});
  @override
  Widget build(BuildContext context) => LinkButton(
    tr('See all {count} categories', {
      'count': Scope.of(context).data.book.budgets.length,
    }),
    onTap: () => openSheet(context, const EveryBudgetSheet()),
  );
}

/// Every budget at a glance.
class EveryBudgetSheet extends StatelessWidget {
  const EveryBudgetSheet({super.key});
  @override
  Widget build(BuildContext context) {
    final budgets = Scope.of(context).data.book.budgets;
    return SheetFrame(
      title: tr('All categories'),
      children: [
        if (budgets.isEmpty)
          Quiet(
            tr(
              'Nothing here yet. Add your own, or write a spend and I’ll suggest one.',
            ),
            size: 17,
          )
        else ...[
          BudgetTiles(budgets),
          Quiet(tr('Tap one to change it. Hold it to delete it.')),
        ],
        const Align(alignment: Alignment.centerLeft, child: AddCategory()),
        // The one on the page is behind this sheet.
        const NoticeBar(),
      ],
    );
  }
}

class AddCategory extends StatelessWidget {
  const AddCategory({super.key});
  @override
  Widget build(BuildContext context) => LinkButton(
    tr('Add a category'),
    onTap: () => openSheet(context, const NewBudgetSheet()),
  );
}

/// Budgets three to a row, each with what is left. Holding one picks it out, and
/// shows a button to delete it.
class BudgetTiles extends StatefulWidget {
  const BudgetTiles(this.budgets, {super.key});
  final List<Budget> budgets;
  @override
  State<BudgetTiles> createState() => _BudgetTilesState();
}

class _BudgetTilesState extends State<BudgetTiles> {
  String? _held;

  void _let() => setState(() => _held = null);

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final book = scope.data.book;
    final colours = coloursOf(book.budgets);
    return TapRegion(
      onTapOutside: _held == null ? null : (_) => _let(),
      child: LayoutBuilder(
        builder: (context, box) => Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final b in widget.budgets)
              SizedBox(
                key: ValueKey(b.id),
                width: (box.maxWidth - 12.01) / 3,
                child: Wiggle(
                  on: _held == b.id,
                  child: Stack(
                    children: [
                      _tile(b, solid(colours[b.id]!), box.maxWidth),
                      if (_held == b.id)
                        Positioned(
                          top: 0,
                          right: 0,
                          child: _DeleteCorner(
                            tr('Delete {name}', {'name': b.name}),
                            onTap: () {
                              _let();
                              deleteCategory(context, b);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _tile(Budget b, Color colour, double width) {
    final data = Scope.of(context).data;
    return Semantics(
      onLongPressHint: tr('Delete'),
      child: Tap(
        // The first tap after holding only lets go.
        onTap: _held != null ? _let : () => openSheet(context, BudgetSheet(b)),
        onHold: () {
          HapticFeedback.mediumImpact();
          setState(() => _held = b.id);
        },
        colour: colour,
        ink: rowInk,
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // A little smaller before it is cut off.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: (width / 3 - 28) * 1.3),
                  child: Words(
                    b.name,
                    lines: 1,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  leftText(data.book, b, data.month),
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
    );
  }
}

/// The button at the top right of a category that is held. It can be hit a good
/// way around the dot that shows.
class _DeleteCorner extends StatelessWidget {
  const _DeleteCorner(this.label, {required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: tapSize,
        height: tapSize,
        child: Align(
          alignment: Alignment.topRight,
          child: Container(
            width: 26,
            height: 26,
            margin: const EdgeInsets.all(5),
            decoration: const BoxDecoration(
              color: rowInk,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.close_rounded,
              size: 18,
              color: Colors.white,
            ),
          ),
        ),
      ),
    ),
  );
}

String leftText(Book book, Budget budget, String month) {
  if (budget.id == billsBudget &&
      book.allBillsPaid(month) &&
      book.left(budget, month) >= 0) {
    return tr('Paid');
  }
  if (budget.monthly == 0) {
    final spent = book.spent(budget.id, month);
    return spent == 0
        ? tr('Set')
        : tr('{money} spent', {'money': amount(spent)});
  }
  final left = book.left(budget, month);
  return left < 0 ? tr('{money} over', {'money': amount(-left)}) : rm(left);
}

/// The one big number, and what it means.
({int sen, String over, String under}) headline(Book book, DateTime today) {
  final month = Book.monthOf(today);
  final days = daysLeft(today);
  final time = switch (days) {
    0 => tr('last day'),
    1 => tr('1 more day'),
    _ => tr('{count} more days', {'count': days}),
  };
  if (book.planned.isEmpty) {
    final spent = book.spends(month).fold(0, (sum, e) => sum + e.sen);
    return (
      sen: spent,
      over: tr('spent in'),
      under: tr(months[today.month - 1]),
    );
  }
  final left = book.leftTotal(month);
  return (
    sen: left,
    over: left < 0
        ? days == 0
              ? tr('over budget on the')
              : tr('over budget with')
        : days == 0
        ? tr('left for the')
        : tr('left for'),
    under: time,
  );
}

class _BigNumber extends StatelessWidget {
  const _BigNumber(
    this.sen,
    this.size,
    this.label, {
    required this.onTap,
    this.beside = false,
  });
  final int sen;
  final double size;
  final Widget label;
  final bool beside;

  /// Opens the history.
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final data = scope.data;
    final plan = data.book.planTotal();
    final number = MoneyText(
      // A new month, another plan or the other space is not a spend.
      key: ValueKey((data.shared, data.month, plan)),
      sen,
      size: size,
      label: label,
      beside: beside,
      colour: sen < 0 ? scope.palette.down : null,
      // Without a plan it adds up what was spent, and nothing goes down.
      still: plan == 0,
    );
    return MergeSemantics(
      child: Semantics(
        hint: tr('Opens your history'),
        child: Tap(
          onTap: onTap,
          radius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: number,
        ),
      ),
    );
  }
}

class _SetBudgets extends StatelessWidget {
  const _SetBudgets();
  @override
  Widget build(BuildContext context) {
    final none = Scope.of(context).data.book.budgets.isEmpty;
    return Glow(
      child: RowCard(
        none ? tr('Add your first category') : tr('Set your budgets'),
        sub: none
            ? tr('Like Food or Transport, with a budget if you want.')
            : tr('See what you have left, not only what you spent.'),
        icon: Icons.chevron_right_rounded,
        onTap: () => openSheet(
          context,
          none ? const NewBudgetSheet() : const EveryBudgetSheet(),
        ),
      ),
    );
  }
}

/// Closes a month in the talk.
class _RecapView extends StatelessWidget {
  const _RecapView(this.recap);
  final Recap recap;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    final name = monthName(recap.month);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Bubble(
            mine: false,
            text: recapText(
              recap,
              name,
              nextMonthName(recap.month),
            ).replaceAll('RM ', 'RM\u00a0'),
            onTap: () => showRecap(context, recap),
          ),
          if (recap.month == Scope.of(context).data.lastMonth)
            Tap(
              onTap: () => showRecap(context, recap),
              colour: p.mine,
              ink: p.onMine,
              radius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Text(
                tr('See your {name}', {'name': name}),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Saves with [change], and says so when the reply is out of sight: on another
/// day, or in the person's own records while the family's are on the screen.
void _tell(Scope scope, Undo? Function() change) {
  final data = scope.data;
  int own() => data.personal.entries.where((e) => !e.kind.ofFamily).length;
  final before = own();
  final undo = change();
  if (undo == null) return;
  scope.notice.show(
    data.shared && own() > before
        ? tr('Added to your own records')
        : tr('Added to another day'),
    undo,
  );
}

/// Says where a spend with the wrong category went, and offers to undo it.
void _tellFixed(Scope scope, String id, Undo undo) {
  final entry = scope.data.book.entries.firstWhere((e) => e.id == id);
  final values = {
    'item': entry.label,
    'name': scope.data.book.budget(entry.budget)!.name,
  };
  scope.notice.show(
    scope.data.remembers(entry)
        ? tr('“{item}” is in {name} now. I’ll remember that.', values)
        : tr('“{item}” is in {name} now.', values),
    undo,
  );
}

/// Something in the talk that is no record: a request with its answer, or a
/// message that waits for one, by its place in [Chat.waiting].
typedef _Extra = ({String day, Note? note, int? open});

class _Chat extends StatefulWidget {
  const _Chat(
    this.onHistory,
    this.onCategory,
    this.draft,
    this.onIdea,
    this.onPlace,
    this.talkAt,
  );
  final OpenCategory onCategory;
  final double talkAt;
  final ValueChanged<Idea> onIdea;
  final ValueChanged<Spot>? onPlace;
  final TextEditingController draft;
  final VoidCallback onHistory;
  @override
  State<_Chat> createState() => _ChatState();
}

class _ChatState extends State<_Chat> {
  late final _scroll = ScrollController(initialScrollOffset: widget.talkAt);
  final _bar = GlobalKey();

  // What the talk looked like the last time, to see what is new in it.
  bool? _shared;
  var _known = <String, String?>{};
  var _asked = <Waiting>[];

  /// The new parts of the talk, by record, and by place for open questions.
  final _arrivals = <String, Arrival>{};
  final _questions = <int, Arrival>{};

  /// The new messages with a pencil next to them, by record.
  final _offers = <String, EditOffer>{};
  var _notes = <String>{};
  final _questionPlaces = <GlobalKey>[];

  /// What was sent since the last look, and what is on its way.
  Sent? _sent;
  ({Sent sent, bool joins})? _flying;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Pointer.of(context)?.send = _try;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _openCategory(String budget, String month) =>
      widget.onCategory(budget, month, _scroll.offset);

  void _send(String text, Rect from) {
    HapticFeedback.lightImpact();
    // Back to the newest message, where the reply is.
    _scroll.jumpTo(0);
    if (!MediaQuery.disableAnimationsOf(context)) {
      // Another one so soon: the last one is there at once.
      _flying?.sent.landed.value = true;
      _sent = Sent(text, from);
    }
    final scope = Scope.of(context);
    scope.notice.clear();
    _tell(
      scope,
      () => scope.data.say(
        text,
        onFixed: (id, undo) => _tellFixed(scope, id, undo),
      ),
    );
  }

  /// Sends an example, as if it was typed.
  void _try(String text) {
    final box = _bar.currentContext!.findRenderObject()! as RenderBox;
    _send(text, box.localToGlobal(Offset.zero) & box.size);
  }

  /// Finds what came into the talk since the last look, and how it arrives.
  void _look(Controller data, List<Entry> entries, List<Waiting> waiting) {
    final known = _known, asked = _asked, sent = _sent, told = _notes;
    final notes = data.notes;
    final same = _shared == data.shared;
    _known = {for (final e in entries) e.id: e.budget};
    _asked = [...waiting];
    _notes = {for (final n in notes) n.id};
    _shared = data.shared;
    _sent = null;
    // What was answered goes, and the others keep their own place.
    final answered = asked.length > waiting.length;
    final gone = <GlobalKey>[];
    for (var i = 0; same && asked.length > waiting.length;) {
      if (i < waiting.length &&
          asked[i].at == waiting[i].at &&
          (asked[i].at != null || asked[i].text == waiting[i].text)) {
        i++;
        continue;
      }
      asked.removeAt(i);
      gone.add(_questionPlaces.removeAt(i));
      final after = {
        for (final MapEntry(:key, :value) in _questions.entries)
          if (key != i) key > i ? key - 1 : key: value,
      };
      _questions
        ..clear()
        ..addAll(after);
    }
    while (_questionPlaces.length < waiting.length) {
      _questionPlaces.add(GlobalKey());
    }
    if (!same) {
      _arrivals.clear();
      _questions.clear();
      _offers.clear();
      return;
    }
    final still = MediaQuery.disableAnimationsOf(context);

    final now = data.now.millisecondsSinceEpoch;
    final fresh = [
      for (final e in entries.reversed)
        // One of my own that comes back with Undo is not a new message.
        if (!known.containsKey(e.id) &&
            (!data.canChange(e) ||
                now - e.at < 10000 ||
                // It has the time it was sent, before the question.
                answered))
          e,
    ];
    // Many at once are a family catching up.
    if (fresh.length > 5) fresh.clear();
    for (final (i, e) in fresh.indexed) {
      if (!data.canChange(e)) continue;
      _offers[e.id] = EditOffer(
        still ? Duration.zero : messageGap * i + landingTime,
      );
    }
    if (still) return;

    // With another category the reply is a new one, so it is typed again.
    for (final e in entries) {
      final last = known[e.id];
      if (last != null && last != e.budget && data.canChange(e)) {
        _arrivals[e.id] = Arrival(Fresh.added);
      }
    }

    var joins = false;
    // An answered question makes way for the record.
    var over = 0.0;
    if (fresh.isNotEmpty) {
      for (final key in gone) {
        final box = key.currentContext?.findRenderObject() as RenderBox?;
        if (box != null && box.hasSize) over += box.size.height;
      }
    }
    // With a reply of its own, what was sent lands above that.
    final replied =
        sent != null &&
        notes.any((n) => !told.contains(n.id) && n.said == sent.text.trim());
    for (final (i, e) in fresh.indexed) {
      final read = sent == null ? null : data.read(sent.text);
      final part = !answered || i > 0
          ? Fresh.message
          : replied
          ? Fresh.added
          : data.asked.contains(e.id)
          ? Fresh.answer
          // On its own it could not have been a spend.
          : sent == null || read!.sen == null || read.name.isEmpty
          ? Fresh.added
          : Fresh.message;
      if (i == 0) joins = part == Fresh.added && !replied;
      _arrivals[e.id] = Arrival(
        part,
        sent: i == 0 && !replied ? sent : null,
        over: i == 0 ? over : 0,
        delay: messageGap * i,
      );
    }
    _questions.removeWhere((i, _) => i >= waiting.length);
    for (final (i, w) in waiting.indexed) {
      final last = i < asked.length ? asked[i] : null;
      if (last != null &&
          last.text == w.text &&
          last.tried == w.tried &&
          last.facts.length == w.facts.length) {
        continue;
      }
      final part = last == null
          ? Fresh.message
          : last.text == w.text && last.facts.length != w.facts.length
          ? Fresh.added
          : last.text == w.text
          ? Fresh.answer
          : w.text.contains(last.text)
          ? Fresh.added
          : Fresh.message;
      joins = part == Fresh.added;
      _questions[i] = Arrival(part, sent: sent);
    }
    // A request that was heard, with its answer.
    var heard = false;
    for (final n in notes) {
      if (told.contains(n.id)) continue;
      heard = sent != null && (fresh.isEmpty || replied);
      _arrivals[n.id] = Arrival(Fresh.message, sent: heard ? sent : null);
    }
    // "Cancel" leaves no message behind, so nothing flies.
    if (sent != null &&
        (heard ||
            fresh.isNotEmpty ||
            _questions.values.any((a) => a.sent == sent))) {
      _flying = (sent: sent, joins: joins);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final book = scope.data.book;
    final today = scope.data.now;
    final head = headline(book, today);
    final entries = book.entries.reversed.toList();
    final bills = scope.data.billsToPay;
    final askBackup =
        scope.data.asksForBackup &&
        bills.isEmpty &&
        scope.data.newRecap == null &&
        book.planned.isNotEmpty &&
        !(entries.isNotEmpty && scope.data.asksForBudget(entries.first));
    // The bills, the month and the backup come before last week.
    // One question at a time.
    final idea =
        entries.isEmpty ||
            bills.isNotEmpty ||
            askBackup ||
            scope.data.newRecap != null ||
            scope.walk
        ? null
        : scope.data.ideaFor(entries.first);
    final tip =
        entries.isEmpty ||
            bills.isNotEmpty ||
            askBackup ||
            scope.data.newRecap != null ||
            scope.data.asksForBudget(entries.first) ||
            scope.walk
        ? null
        : scope.data.tipFor(entries.first);
    final win =
        !scope.walk &&
            idea == null &&
            tip == null &&
            bills.isEmpty &&
            scope.data.newRecap == null &&
            !askBackup
        ? book.weekWin(today)
        : null;
    final waiting = scope.data.waiting;
    final guessed = scope.data.guessed;
    // Requests and open questions go under the record that came before them, by
    // the time they were sent.
    final notes = scope.data.notes;
    final extras = [
      for (final n in notes)
        (day: n.day, at: n.at, extra: (day: n.day, note: n, open: null)),
      for (final (i, w) in waiting.indexed)
        (
          day: w.sentDay,
          at: w.at ?? 0,
          extra: (
            // The link under a reply asks without a message.
            day: w.fixes && w.text.isEmpty ? '' : w.sentDay,
            note: null,
            open: i,
          ),
        ),
    ];
    final order = {for (final (i, e) in extras.indexed) e.extra: i};
    extras.sort((a, b) {
      final day = a.day.compareTo(b.day);
      final at = day != 0 ? day : a.at.compareTo(b.at);
      return at != 0 ? at : order[a.extra]!.compareTo(order[b.extra]!);
    });
    final under = <String, List<_Extra>>{};
    for (final (:day, :at, :extra) in extras) {
      final before = entries
          .where(
            (e) => switch (e.day.compareTo(day)) {
              0 => e.at <= at,
              final days => days < 0,
            },
          )
          .firstOrNull;
      final list = under[before?.id ?? ''] ??= [];
      list.add(
        extra.day.isEmpty
            ? (
                day: list.lastOrNull?.day ?? before?.day ?? day,
                note: null,
                open: extra.open,
              )
            : extra,
      );
    }
    // A question that nothing was saved after ends the talk. Until then there
    // is no other one, and what came after it is below it.
    final last = under[entries.firstOrNull?.id ?? ''] ?? [];
    final asking = last.indexWhere((x) => x.open != null);
    final ending = asking < 0 ? const <_Extra>[] : last.sublist(asking);
    final waits = ending.isNotEmpty;
    if (waits) last.removeRange(asking, last.length);
    if (last.isEmpty) under.remove(entries.firstOrNull?.id ?? '');
    final newest = scope.data.openNote;
    // One question at a time.
    final asks = newest != null;
    Widget told(Note n) => Grow(
      key: ValueKey(n.id),
      arrival: _arrivals[n.id],
      child: _NoteView(
        n,
        _arrivals[n.id],
        newest: n.id == newest?.id,
        low: _typing(context),
        onPlace: widget.onPlace,
        onCategory: _openCategory,
      ),
    );
    final back = scope.palette.back;
    _look(scope.data, entries, waiting);

    /// One after the other, with a line where a new day begins.
    List<Widget> since(List<_Extra>? extras, String day, {required bool low}) {
      final all = <Widget>[];
      for (final x in extras ?? const <_Extra>[]) {
        if (x.day != day) all.add(DayLine(x.day));
        day = x.day;
        all.add(
          OfDay(
            x.day,
            child: switch (x) {
              (:final note?, day: _, open: _) => told(note),
              (:final open?, day: _, note: _) => Grow(
                key: _questionPlaces[open],
                arrival: _questions[open],
                child: _WaitingView(
                  open,
                  waiting[open],
                  under: x.day,
                  low: low,
                  arrival: _questions[open],
                ),
              ),
              _ => const SizedBox.shrink(),
            },
          ),
        );
      }
      return all;
    }

    final lastDay = entries.isEmpty
        ? under['']?.last.day ?? ''
        : under[entries.first.id]?.last.day ?? entries.first.day;
    final talk = LayoutBuilder(
      builder: (context, screen) {
        final low = screen.maxHeight < _roomy;
        return Column(
          children: [
            // The keyboard takes half the screen. What is left is for the talk.
            if (screen.maxHeight >= 300)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                child: _BigNumber(
                  head.sen,
                  46,
                  Text.rich(
                    TextSpan(
                      text: '${head.over}\n',
                      children: [
                        // It looks like a link, so people find the history.
                        TextSpan(
                          text: head.under,
                          style: linkStyle(scope.palette),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.end,
                    style: TextStyle(fontSize: 15, color: scope.palette.quiet),
                  ),
                  beside: true,
                  onTap: widget.onHistory,
                ),
              ),
            // On a small phone, or one on its side, it only makes way for the
            // keyboard.
            if (screen.maxHeight >= _roomy || !_typing(context))
              Padding(
                padding: EdgeInsets.only(top: screen.maxHeight < 300 ? 8 : 0),
                child: const _AllCategories(),
              ),
            Expanded(
              child: DayFloat(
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
                    // A message keeps its state when newer ones push it up.
                    findChildIndexCallback: (key) {
                      final i = entries.indexWhere(
                        (e) => ValueKey(e.id) == key,
                      );
                      return i < 0 ? null : i + 1;
                    },
                    itemBuilder: (context, i) {
                      if (i == 0) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // From before the first record, or without any.
                            if (entries.isEmpty)
                              ...since(under[''], '', low: low),
                            if (entries.isEmpty && !waits && !asks)
                              Bubble(
                                mine: false,
                                title: tr('Tell me what you spend'),
                                text: scope.data.shared
                                    ? tr(
                                        'Write it like a message, such as “Lunch 18”.',
                                      )
                                    : tr(
                                        'Write it like a message, such as “Lunch 18”. “Salary 5000” and “Lent Ali 50” work too.',
                                      ),
                              ),
                            // One nudge at a time: the newest reply may ask.
                            // It makes way little by little for what comes next.
                            Grow(
                              child: waits || asks
                                  ? const SizedBox(width: double.infinity)
                                  : idea != null
                                  ? IdeaView(
                                      idea,
                                      entries.first,
                                      key: ValueKey(('idea', entries.first.id)),
                                      wait: _arrivals.containsKey(
                                        entries.first.id,
                                      ),
                                      onGo: widget.onIdea,
                                    )
                                  : tip != null
                                  ? TipView(
                                      tip,
                                      entries.first,
                                      key: ValueKey(('tip', entries.first.id)),
                                      wait: _arrivals.containsKey(
                                        entries.first.id,
                                      ),
                                      onTry: _try,
                                      onHistory: widget.onHistory,
                                    )
                                  : const SizedBox(width: double.infinity),
                            ),
                            if (idea == null &&
                                tip == null &&
                                book.planned.isEmpty &&
                                !waits &&
                                !asks &&
                                !(entries.isNotEmpty &&
                                    scope.data.asksForBudget(entries.first)))
                              const Padding(
                                padding: EdgeInsets.only(top: 8, bottom: 8),
                                child: _SetBudgets(),
                              ),
                            if (bills.isNotEmpty && !waits && !asks)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  spacing: 8,
                                  children: [
                                    Bubble(
                                      mine: false,
                                      text: tr(
                                        'Still to pay this month. Tap one when it’s paid, or type the new price, like “{name} {money}”.',
                                        {
                                          'name': bills.last.bill.name,
                                          'money': amount(bills.last.sen + 500),
                                        },
                                      ),
                                    ),
                                    const BillChips(),
                                  ],
                                ),
                              ),
                            if (askBackup && !waits && !asks) ...[
                              Bubble(
                                mine: false,
                                title: scope.data.backup.on
                                    ? tr('One more step')
                                    : tr('Want me to keep your records safe?'),
                                text: scope.data.backup.on
                                    ? tr(
                                        'Keep your backup code somewhere safe. Without it, I can’t bring your records back.',
                                      )
                                    : tr(
                                        'Your own records are only on this phone. I can keep a locked copy online by myself, just in case.',
                                      ),
                              ),
                              const Padding(
                                padding: EdgeInsets.only(top: 6, bottom: 8),
                                child: BackupNudge(),
                              ),
                            ],
                            if (win != null && !asks)
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    '${tr('You kept to your plan last week.')} ',
                                  ),
                                  LinkButton(
                                    tr('See how you did'),
                                    onTap: () => showWeek(context, win),
                                  ),
                                ],
                              ),
                            ...since(ending, lastDay, low: low),
                          ],
                        );
                      }
                      final entry = entries[i - 1];
                      final older = i == entries.length ? null : entries[i];
                      final first =
                          (under[older?.id ?? '']?.last.day ?? older?.day) !=
                          entry.day;
                      final arrival = _arrivals[entry.id];
                      final month = entry.day.substring(0, 7);
                      final ends =
                          month !=
                          (i == 1
                              ? scope.data.month
                              : entries[i - 2].day.substring(0, 7));
                      final recap = ends ? scope.data.recap(month) : null;
                      return Grow(
                        key: ValueKey(entry.id),
                        arrival: arrival,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (i == entries.length)
                              ...since(under[''], '', low: low),
                            if (first) DayLine(entry.day),
                            OfDay(
                              entry.day,
                              child: _EntryView(
                                entry,
                                arrival,
                                offer: _offers[entry.id],
                                guessed: guessed == entry.id,
                                newest: i == 1,
                                onCategory: _openCategory,
                              ),
                            ),
                            if (recap != null) _RecapView(recap),
                            ...since(under[entry.id], entry.day, low: low),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            Aimed(
              Aim.bar,
              child: _ChatBar(widget.draft, key: _bar, onSend: _send),
            ),
          ],
        );
      },
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        talk,
        if (_flying case (:final sent, :final joins)?)
          Flight(
            key: ObjectKey(sent),
            sent,
            joins: joins,
            onDone: () {
              if (mounted && _flying?.sent == sent) {
                setState(() => _flying = null);
              }
            },
          ),
      ],
    );
  }
}

/// Something that was asked for, such as "Undo that", and the answer.
class _NoteView extends StatelessWidget {
  const _NoteView(
    this.note,
    this.arrival, {
    required this.newest,
    required this.low,
    required this.onPlace,
    required this.onCategory,
  });
  final Note note;
  final ValueChanged<Spot>? onPlace;

  /// Opens the history of a category in a month.
  final void Function(String budget, String month) onCategory;

  /// Nothing came after it, so it can still be answered or taken back.
  final bool newest;
  final Arrival? arrival;

  /// Little room, so the answers take one row that scrolls sideways.
  final bool low;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final data = scope.data;
    final choices = !newest
        ? const <({String label, Map<String, String> facts})>[]
        : data.asksFor(note)
        ? data.choices(note)
        : [
            for (final t in data.tries(note))
              if (onPlace != null || data.placeOf(t.facts) == null) t,
          ];
    void pick(void Function() act) {
      scope.notice.clear();
      act();
    }

    final chips = Chips<int>(
      {for (final (i, c) in choices.indexed) i: c.label},
      null,
      (i) => switch (data.placeOf(choices[i].facts)) {
        final place? => onPlace?.call(place),
        null => pick(
          () => data.choose(note, choices[i].label, choices[i].facts),
        ),
      },
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          _Reacted(
            note.reaction,
            arrival,
            _Landing(
              arrival,
              (place) => Bubble(
                place: place,
                mine: true,
                title: note.said,
                time: stampOf(note.at, note.day, data.now).time,
              ),
            ),
          ),
          // A reaction can say it all.
          if (note.reply != note.reaction)
            TypedReply(
              arrival,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Aimed(
                      newest ? Aim.answer : null,
                      child: Bubble(
                        mine: false,
                        text: note.wallets && data.hidden
                            ? note.reply.replaceAll(
                                RegExp(r'RM [\d,.]*\d'),
                                'RM $covered',
                              )
                            : note.reply,
                        onTap: switch (data.categoryOf(note)) {
                          final about? => () => onCategory(
                            about.budget,
                            about.month,
                          ),
                          null => null,
                        },
                      ),
                    ),
                  ),
                  if (choices.isNotEmpty)
                    low
                        ? SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: chips,
                          )
                        : chips,
                  if (newest && data.canTakeBack(note))
                    Align(
                      alignment: Alignment.centerLeft,
                      child: LinkButton(
                        data.takeBackLabel(note),
                        onTap: () => pick(() => data.takeBack(note)),
                      ),
                    ),
                ],
              ),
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
    child: Aimed(
      Aim.categories,
      child: Tap(
        onTap: () => openSheet(context, const EveryBudgetSheet()),
        colour: Scope.of(context).palette.card,
        radius: 22,
        padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                tr('All categories'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
            Icon(Icons.chevron_right_rounded),
          ],
        ),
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
    clipBehavior: Clip.none,
    children: [
      Positioned.fill(child: child),
      Positioned(
        // A pixel more, or a line that scrolls out shows at the edge.
        top: -1,
        left: 0,
        right: 0,
        height: 35,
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

/// Whether the keyboard is up. The Scaffold hides that from what is in it.
bool _typing(BuildContext context) =>
    (Navigator.of(context).context
            .getInheritedWidgetOfExactType<MediaQuery>()
            ?.data
            .viewInsets
            .bottom ??
        0) >
    0;

String get _whichBudget => tr('Which category should I take it from?');

/// Where to write. Empty, its button opens the form with every detail. With
/// something in it, the button sends.
class _ChatBar extends StatefulWidget {
  const _ChatBar(this.text, {super.key, required this.onSend});
  final TextEditingController text;

  /// Gets the text, and where on the screen it was typed.
  final void Function(String text, Rect from) onSend;
  @override
  State<_ChatBar> createState() => _ChatBarState();
}

class _ChatBarState extends State<_ChatBar> {
  late final _text = widget.text;
  final _field = GlobalKey();

  void _send() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    final box = _field.currentContext!.findRenderObject()! as RenderBox;
    _text.clear();
    widget.onSend(text, box.localToGlobal(Offset.zero) & box.size);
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
              key: _field,
              child: Field(
                tr('Message'),
                _text,
                hint: tr('What did you spend?'),
                chat: true,
                onDone: _send,
              ),
            ),
            // Tapping it must not put the keyboard away.
            TextFieldTapRegion(
              child: TapRegion(
                groupId: IphoneField,
                child: Padding(
                  padding: const EdgeInsets.all(7),
                  child: ListenableBuilder(
                    listenable: _text,
                    builder: (context, _) {
                      final empty = _text.text.trim().isEmpty;
                      return Tap(
                        onTap: empty
                            ? () => openSheet(context, const SpendSheet())
                            : _send,
                        label: empty ? tr('Add with details') : tr('Send'),
                        colour: p.mine,
                        ink: p.onMine,
                        radius: tapSize / 2,
                        child: SizedBox.square(
                          dimension: tapSize,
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

/// Stands for the chip that makes the category the app would pick.
const _usual = '+usual';

/// A message the app has a question about.
class _WaitingView extends StatelessWidget {
  const _WaitingView(
    this.index,
    this.waiting, {
    required this.under,
    required this.low,
    this.arrival,
  });
  final int index;
  final Waiting waiting;

  /// The day of the separator above it.
  final String under;

  /// Little room, so the answers take one row that scrolls sideways.
  final bool low;
  final Arrival? arrival;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final data = scope.data;
    final book = data.book;
    if (data.readWaitingOwn(waiting) case final money?) {
      return _WaitingMoney(
        index,
        waiting,
        money,
        under: under,
        low: low,
        arrival: arrival,
      );
    }
    if (waiting.fixes) {
      return _WaitingFix(
        index,
        waiting,
        under: under,
        low: low,
        arrival: arrival,
      );
    }
    final read = data.readWaiting(waiting);
    final missing = read.missing ?? Missing.budget;
    final tried = waiting.tried;
    void save(Undo? Function() act) {
      final undo = data.agree(act);
      scope.notice.clear();
      if (undo != null) scope.notice.show(tr('Added to another day'), undo);
    }

    void take(String budget, {String? bill}) =>
        save(() => data.answer(index, budget, bill: bill));
    // A new one can be what the other messages wait for too.
    void takeNew(String budget) => save(() {
      final undo = data.answer(index, budget, made: true);
      data.settleWaiting();
      return undo;
    });
    final usual = starterBudgets[read.suggest];

    void add(String name) =>
        openSheet(context, NewBudgetSheet(name: name, onAdded: takeNew));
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
          _Landing(
            arrival?.fresh == Fresh.answer ? null : arrival,
            (place) => Bubble(
              place: place,
              mine: true,
              title: read.name.isNotEmpty
                  ? read.name
                  : missing == Missing.bill
                  ? tr('Bill')
                  : waiting.text,
              text: waiting.day == under
                  ? null
                  : dayName(waiting.day, data.now),
              time: stampOf(waiting.at ?? 0, under, data.now).time,
              value:
                  read.sen == null ||
                      read.name.isEmpty && missing != Missing.bill
                  ? null
                  : amount(read.sen!),
            ),
          ),
          if (tried != null) ...[
            Bubble(mine: false, text: _whichBudget),
            _Landing(
              arrival?.fresh == Fresh.answer ? arrival : null,
              (place) => Bubble(place: place, mine: true, title: tried),
            ),
          ],
          TypedReply(
            arrival,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Bubble(
                    mine: false,
                    text: switch (missing) {
                      Missing.amount when read.talk => notUnderstood,
                      Missing.amount => tr(
                        'How much was it? Just send the price, like “18”.',
                      ),
                      Missing.name => tr('What was it for?'),
                      Missing.bill => tr('Which bill was it?'),
                      Missing.budget when tried != null => tr(
                        'I don’t have “{text}”. Pick one of these, or add it.',
                        {'text': tried},
                      ),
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
                        if (usual != null)
                          _usual: tr('+ {name}', {'name': tr(usual)}),
                        for (final b in shown) b.id: b.name,
                        if (shown.length < book.budgets.length)
                          '': tr('See all {count}', {
                            'count': book.budgets.length,
                          }),
                        '+': tried == null
                            ? tr('+ New')
                            : tr('+ Add “{text}”', {'text': tried}),
                      },
                      null,
                      (id) => switch (id) {
                        '' => openSheet(context, _PickBudget(take)),
                        _usual => save(
                          () => data.answerUsual(index, read.suggest!),
                        ),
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
                    read.talk ? tr('Clear this') : tr('Don’t add this'),
                    onTap: () => scope.notice.show(
                      read.talk ? tr('Cleared') : tr('Not added'),
                      data.dropWaiting(index),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A message about money in, a loan or a move, with what is still to be asked.
class _WaitingMoney extends StatelessWidget {
  const _WaitingMoney(
    this.index,
    this.waiting,
    this.money, {
    required this.under,
    required this.low,
    this.arrival,
  });
  final int index;
  final Waiting waiting;

  /// The day of the separator above it.
  final String under;
  final MoneyMessage money;
  final bool low;
  final Arrival? arrival;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final data = scope.data;
    final own = data.personal;
    final m = money;
    void take(Map<String, String> facts) {
      scope.notice.clear();
      _tell(scope, () => data.agree(() => data.answerOwn(index, facts)));
    }

    final asksWallet =
        m.ask == Ask.from || m.ask == Ask.to || m.ask == Ask.into;
    final walletFact = m.ask == Ask.to ? Fact.to : Fact.wallet;
    final other = m.ask == Ask.to
        ? m.wallet
        : m.ask == Ask.from
        ? m.to
        : null;
    // People there is an open debt with, in case the name was another one.
    final people = {
      for (final d in own.openDebts)
        if (d.owedToMe == (m.kind == Kind.paidBack)) d.person,
    };
    final Map<Map<String, String>, String> chips = switch (m.ask) {
      Ask.own => {
        const {Fact.own: '1'}: tr('Yes, add it'),
        const {Fact.kind: Fact.spend}: tr('No, it’s a family spend'),
      },
      Ask.inOrOut => {
        const {Fact.kind: Fact.income}: tr('It came in'),
        const {Fact.kind: Fact.spend}: tr('I paid it'),
      },
      Ask.direction => {
        const {Fact.kind: Fact.lend}: tr('I lent it'),
        const {Fact.kind: Fact.borrow}: tr('I borrowed it'),
      },
      Ask.amount || Ask.tooMuch when m.owed > 0 => {
        {Fact.sen: '${m.owed}'}: tr('All of it, {money}', {
          'money': rm(m.owed),
        }),
      },
      Ask.debt => {
        for (final p in people) {Fact.person: p}: p,
        if (m.kind == Kind.paidBack)
          const {Fact.kind: Fact.income}: tr(moneyIn)
        else
          const {Fact.kind: Fact.spend}: tr('A spend'),
      },
      Ask.from || Ask.to || Ask.into => {
        // Only a move can go into a pay later wallet, to pay it back.
        for (final w in m.ask == Ask.to ? data.wallets : own.ownWallets)
          if (w.id != other) {walletFact: w.id}: w.name,
        const {}: tr('+ New'),
      },
      _ => const {},
    };
    final known =
        m.ask != Ask.own &&
        m.ask != Ask.direction &&
        m.sen != null &&
        (m.kind == Kind.move || m.kind == Kind.income || m.person != null);
    final to = own.wallet(m.to);
    final cash = to != null && to == cashWallet(own.wallets);
    final question = moneyQuestion(m);
    final tried = waiting.tried;
    final pick = Chips<Map<String, String>>(
      chips,
      null,
      (facts) => facts.isEmpty
          ? openSheet(
              context,
              WalletSheet(
                name: tried ?? (m.ask == Ask.to ? tr(cashName) : null),
                onAdded: (id) => take({walletFact: id}),
              ),
            )
          : take(facts),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          _Landing(
            arrival?.fresh == Fresh.answer ? null : arrival,
            (place) => Bubble(
              place: place,
              mine: true,
              title: !known
                  ? waiting.text
                  : m.kind == Kind.income && m.label.isNotEmpty
                  ? m.label
                  : moneyTitle(
                      m.kind,
                      person: m.person,
                      to: to?.name,
                      cash: cash,
                    ),
              text: waiting.day == under
                  ? null
                  : dayName(waiting.day, data.now),
              time: stampOf(waiting.at ?? 0, under, data.now).time,
              value: known ? amount(m.sen!) : null,
            ),
          ),
          if (tried != null) ...[
            Bubble(mine: false, text: question),
            _Landing(
              arrival?.fresh == Fresh.answer ? arrival : null,
              (place) => Bubble(place: place, mine: true, title: tried),
            ),
          ],
          TypedReply(
            arrival,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Bubble(
                    mine: false,
                    text: tried != null && asksWallet
                        ? tr(
                            'I don’t have a wallet called “{name}”. Pick one of these, or add it.',
                            {'name': tried},
                          )
                        : question,
                  ),
                ),
                if (chips.isNotEmpty)
                  low
                      ? SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: pick,
                        )
                      : pick,
                Align(
                  alignment: Alignment.centerLeft,
                  child: LinkButton(
                    tr('Don’t add this'),
                    onTap: () => scope.notice.show(
                      tr('Not added'),
                      data.dropWaiting(index),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks where a spend with the wrong category belongs.
class _WaitingFix extends StatelessWidget {
  const _WaitingFix(
    this.index,
    this.waiting, {
    required this.under,
    required this.low,
    this.arrival,
  });
  final int index;
  final Waiting waiting;

  /// The day of the separator above it.
  final String under;
  final bool low;
  final Arrival? arrival;

  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final data = scope.data;
    final book = data.book;
    final entry = data.fixing(waiting)!;
    final now = book.budget(entry.budget);
    final tried = waiting.tried;
    final said = waiting.text;
    void take(String budget) => _tellFixed(
      scope,
      entry.id,
      data.agree(() => data.recategorise(entry, budget), entry: entry),
    );
    final others = [
      for (final b in book.mostUsed(shortList + 1, data.now, also: now?.id))
        if (b.id != now?.id) b,
    ];
    final chips = Chips<String>(
      {
        for (final b in others) b.id: b.name,
        if (others.length + 1 < book.budgets.length)
          '': tr('See all {count}', {'count': book.budgets.length}),
        '+': tried == null
            ? tr('+ New')
            : tr('+ Add “{text}”', {'text': tried}),
      },
      null,
      (id) => switch (id) {
        '' => openSheet(context, _PickBudget(take, without: now?.id)),
        '+' => openSheet(
          context,
          NewBudgetSheet(
            name: tried == null
                ? ''
                : tried[0].toUpperCase() + tried.substring(1),
            onAdded: take,
          ),
        ),
        _ => take(id),
      },
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          // The link under a reply asks without a message.
          if (said.isNotEmpty || tried != null)
            _Landing(
              arrival,
              (place) => Bubble(
                place: place,
                mine: true,
                title: tried ?? said,
                time: tried == null
                    ? stampOf(waiting.at ?? 0, under, data.now).time
                    : null,
              ),
            ),
          TypedReply(
            arrival,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Bubble(
                    mine: false,
                    text: tried == null
                        ? tr('Oops, my bad! Where should “{item}” go?', {
                            'item': entry.label,
                          })
                        : tr(
                            'I don’t have “{text}”. Pick one of these, or add it.',
                            {'text': tried},
                          ),
                  ),
                ),
                low
                    ? SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: chips,
                      )
                    : chips,
                Align(
                  alignment: Alignment.centerLeft,
                  child: LinkButton(
                    now == null
                        ? tr('Leave it')
                        : tr('Keep it in {name}', {'name': now.name}),
                    onTap: () => data.dropWaiting(index),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Every category, to answer the chat's question with.
class _PickBudget extends StatelessWidget {
  const _PickBudget(this.onPick, {this.without});

  /// The one it is in already.
  final String? without;
  final ValueChanged<String> onPick;
  @override
  Widget build(BuildContext context) => SheetFrame(
    title: tr('Which category?'),
    children: [
      Chips<String>(
        {
          for (final b in Scope.of(context).data.book.budgets)
            if (b.id != without) b.id: b.name,
        },
        null,
        (id) {
          Navigator.pop(context);
          onPick(id);
        },
      ),
    ],
  );
}

/// A message with the app's reaction close under it, if there is one.
class _Reacted extends StatelessWidget {
  const _Reacted(this.emoji, this.arrival, this.message);
  final String? emoji;
  final Arrival? arrival;
  final Widget message;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 1,
    children: [
      message,
      if (emoji case final emoji?) AppReaction(emoji, arrival: arrival),
    ],
  );
}

/// A bubble of the person that what they send can land on.
class _Landing extends StatefulWidget {
  const _Landing(this.arrival, this.bubble);
  final Arrival? arrival;
  final Widget Function(Key? place) bubble;
  @override
  State<_Landing> createState() => _LandingState();
}

class _LandingState extends State<_Landing> {
  final _place = GlobalKey();
  @override
  Widget build(BuildContext context) {
    widget.arrival?.sent
      ?..place = _place
      ..bubble = widget.bubble(null);
    return NewBubble(widget.arrival, child: widget.bubble(_place));
  }
}

class Bubble extends StatelessWidget {
  const Bubble({
    super.key,
    required this.mine,
    this.other = false,
    this.title,
    this.text,
    this.value,
    this.time,
    this.onTap,
    this.onHold,
    this.place,
    this.beside,
    this.aim,
  });

  /// For the walkthrough.
  final Aim? aim;
  final bool mine;

  /// Written by another member of the family.
  final bool other;
  final String? title, text, value;

  /// When it was sent.
  final String? time;
  final VoidCallback? onTap, onHold;

  /// To find the bubble itself on the screen.
  final Key? place;

  /// Stands before a bubble of the person.
  final Widget? beside;
  @override
  Widget build(BuildContext context) {
    final p = Scope.of(context).palette;
    const round = Radius.circular(24), sharp = Radius.circular(6);
    final sent = time == null
        ? null
        : Text(
            time!,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: (mine ? p.onMine : p.ink).withValues(alpha: 0.85),
            ),
          );
    final bubble = ConstrainedBox(
      key: place,
      constraints: const BoxConstraints(maxWidth: 310),
      child: Aimed(
        aim,
        child: Tap(
          onTap: onTap,
          onHold: onHold,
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
            crossAxisAlignment: value == null
                ? CrossAxisAlignment.end
                : time == null
                ? CrossAxisAlignment.center
                // The name stays in place when an answer adds a line under it.
                : CrossAxisAlignment.start,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (title != null)
                      Words(
                        title!,
                        style: TextStyle(
                          fontSize: mine || other ? 18 : 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (text != null)
                      Words(
                        text!,
                        inks: mine || other
                            ? const {}
                            : categoryInks(
                                switch (Scope.of(context).data.book.budgets) {
                                  // The first screen shows examples.
                                  [] => [
                                    for (final b in starterBudgets.entries)
                                      Budget(b.key, name: b.value),
                                  ],
                                  final own => own,
                                },
                                p.theirs,
                                gone: Scope.of(context).data.book.goneBudgets,
                              ),
                        style: mine || other
                            ? const TextStyle(fontSize: 14)
                            : TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                      ),
                  ],
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: 20),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(value!, style: big(24)),
                    ?sent,
                  ],
                ),
              ] else if (sent != null) ...[
                const SizedBox(width: 12),
                sent,
              ],
            ],
          ),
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
                beside!,
                Flexible(child: bubble),
              ],
            ),
    );
  }
}

class _EntryView extends StatefulWidget {
  const _EntryView(
    this.entry,
    this.arrival, {
    this.offer,
    required this.guessed,
    required this.newest,
    required this.onCategory,
  });

  /// The last record in the talk.
  final bool newest;

  /// Opens the history of a category in a month.
  final void Function(String budget, String month) onCategory;
  final Entry entry;

  /// Set when it was just sent, to show that it can be changed.
  final EditOffer? offer;

  /// The app chose its category, so it offers to change it.
  final bool guessed;

  /// Set when it just came into the talk.
  final Arrival? arrival;
  @override
  State<_EntryView> createState() => _EntryViewState();
}

class _EntryViewState extends State<_EntryView> {
  final _place = GlobalKey();

  /// The popup shows the message, so the one under it stays out of sight.
  var _lifted = false;

  /// Reactions that were there the last time, and those that came since.
  Set<String>? _reactions;
  final _newReactions = <String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = {
      for (final r in Scope.of(context).data.book.reactionsTo(widget.entry))
        reactionKey(r),
    };
    if (_reactions case final last?) {
      _newReactions
        ..retainAll(now)
        ..addAll(now.difference(last));
    }
    _reactions = now;
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final scope = Scope.of(context);
    final book = scope.data.book;
    void open() {
      if (scope.data.canChange(entry)) scope.data.knows(Tip.edit);
      openSheet(
        context,
        entry.kind == Kind.spend && scope.data.canChange(entry)
            ? SpendSheet(edit: entry)
            : entry.kind == Kind.move
            ? MoveSheet(edit: entry)
            : EntrySheet(entry),
      );
    }

    // In the family space, the member who added it when that isn't me.
    final other = scope.data.shared && !scope.data.canChange(entry)
        ? scope.data.family.nameOf(entry.by)
        : null;
    // Money in, a loan or a move that was written here gets an answer.
    final told =
        !scope.data.shared &&
        entry.kind != Kind.spend &&
        !entry.kind.ofFamily &&
        entry.label.isNotEmpty;
    final stamp = stampOf(entry.at, entry.day, scope.data.now);
    if (entry.kind != Kind.spend && entry.kind != Kind.income && !told) {
      final what = describe(book, entry);
      return Center(
        child: Tap(
          onTap: open,
          radius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Quiet(
                other == null ? what : '$other: $what',
                align: TextAlign.center,
              ),
              if (stamp.time ?? stamp.added case final sent?)
                Quiet(sent, size: 12),
            ],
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
    final to = scope.data.personal.wallet(entry.to);
    final person = book.debts
        .where((d) => d.id == entry.debt)
        .firstOrNull
        ?.person;
    final comesIn = entry.kind.sign > 0;
    final coins = entry.kind == Kind.move && from != null && to != null;
    Widget bubble({
      Key? place,
      VoidCallback? onTap,
      VoidCallback? onHold,
      Widget? beside,
      Aim? aim,
    }) => Bubble(
      aim: aim,
      place: place,
      beside: beside,
      onTap: onTap,
      onHold: onHold,
      mine: other == null,
      other: other != null,
      title: entry.kind == Kind.spend
          ? entry.label
          : entry.kind == Kind.income && told && entry.label != moneyIn
          ? entry.label
          : moneyTitle(
              entry.kind,
              person: person,
              to: to?.name,
              cash: to != null && to == cashWallet(scope.data.wallets),
              later: to != null && to.later,
            ),
      text: switch ([
        ?comesIn
            ? from == null || !told
                  ? from
                  : tr('Into {to}', {'to': from})
            : other != null
            ? [other, ?budget?.name].join(', ')
            : from == null
            ? null
            : tr('From {from}', {'from': from}),
        ?stamp.added,
      ]) {
        [] => null,
        final lines => lines.join('\n'),
      },
      time: stamp.time,
      value: '${comesIn ? '+' : ''}${amount(entry.sen)}',
    );
    Future<void> pick() async {
      await showReactions(
        context,
        entry,
        _place,
        bubble(),
        onLift: () => setState(() => _lifted = true),
      );
      if (mounted) setState(() => _lifted = false);
    }

    final arrival = widget.arrival;
    final answers = arrival?.fresh == Fresh.answer;
    // One is enough: a shock comes before "okay". It goes under the message
    // that told the app what it needed to know.
    final asked = budget != null && scope.data.asked.contains(entry.id);
    final reaction =
        (budget == null ? null : shockAt(book, budget, entry)) ??
        (scope.data.agreed.contains(entry.id) ? okay(entry.id) : null);
    if (!answers) {
      arrival?.sent
        ?..place = _place
        ..bubble = bubble();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            // Close enough to read as one with its message.
            spacing: 1,
            children: [
              NewBubble(
                answers ? null : arrival,
                mine: other == null,
                child: Opacity(
                  opacity: _lifted ? 0 : 1,
                  child: bubble(
                    place: _place,
                    onTap: open,
                    onHold: scope.data.canReact(entry) ? pick : open,
                    beside: other == null
                        ? EditPencil(widget.offer, onTap: open)
                        : null,
                    aim: widget.newest ? Aim.message : null,
                  ),
                ),
              ),
              if (reaction != null && !asked)
                AppReaction(reaction, arrival: arrival, mine: other == null),
              if (book.reactionsTo(entry).isNotEmpty)
                Reactions(
                  entry,
                  end: other == null,
                  onTap: pick,
                  fresh: _newReactions,
                ),
              if (scope.data.showsHowToReact(entry))
                Padding(
                  padding: EdgeInsets.fromLTRB(6, 3, 0, 0),
                  child: Quiet(tr('Hold the message to react'), size: 14),
                ),
            ],
          ),
          if (asked) ...[
            Bubble(mine: false, text: _whichBudget),
            _Reacted(
              reaction,
              arrival,
              _Landing(
                answers ? arrival : null,
                (place) => Bubble(place: place, mine: true, title: budget.name),
              ),
            ),
          ],
          if (told)
            TypedReply(
              arrival,
              scene: coins ? CoinHop(from, to.name) : null,
              sceneTime: coins ? CoinHop.time : typingTime,
              child: Bubble(
                mine: false,
                text: moneyReply(book, entry, hidden: scope.data.hidden),
              ),
            ),
          if (entry.kind == Kind.spend && budget != null)
            TypedReply(
              arrival,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Aimed(
                    widget.newest ? Aim.reply : null,
                    child: Bubble(
                      mine: false,
                      text:
                          replyTo(book, budget, entry).text +
                          owedReply(scope.data.personal, entry, wallet),
                      // It tells what is left in the category, so that opens.
                      onTap: () => widget.onCategory(
                        budget.id,
                        entry.day.substring(0, 7),
                      ),
                      onHold: other == null ? open : null,
                    ),
                  ),
                  if (widget.guessed)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: LinkButton(
                        tr('Wrong category?'),
                        onTap: () => scope.data.askToFix(entry),
                      ),
                    ),
                  // Not above an answer that came after it.
                  if (scope.data.openNote == null &&
                      scope.data.asksForBudget(entry)) ...[
                    Bubble(
                      mine: false,
                      text: tr('Want to set a monthly budget for {name}?', {
                        'name': budget.name,
                      }),
                    ),
                    BudgetNudge(budget),
                  ],
                ],
              ),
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
    Kind.spend => tr('{money} for {label}', {'money': money, 'label': e.label}),
    Kind.income => tr('{money} in', {'money': money}),
    Kind.lend => tr('You lent {who} {money}', {'who': who, 'money': money}),
    Kind.borrow => tr('You borrowed {money} from {who}', {
      'money': money,
      'who': who,
    }),
    Kind.paidBack => tr('{who} paid you back {money}', {
      'who': who,
      'money': money,
    }),
    Kind.payBack => tr('You paid {who} back {money}', {
      'who': who,
      'money': money,
    }),
    Kind.save => tr('{money} saved for {goal}', {'money': money, 'goal': goal}),
    Kind.unsave => tr('{money} taken out of {goal}', {
      'money': money,
      'goal': goal,
    }),
    Kind.toFamily => tr('{money} for the family, {label}', {
      'money': money,
      'label': e.label,
    }),
    Kind.move when book.wallet(e.to)?.later ?? false => tr(
      'You paid {who} back {money}',
      {'who': book.wallet(e.to)!.name, 'money': money},
    ),
    Kind.move => tr('{money} moved from {from} to {to}', {
      'money': money,
      'from': '${book.wallet(e.wallet)?.name}',
      'to': '${book.wallet(e.to)?.name}',
    }),
    Kind.fromFamily => tr('{money} back from the family, {label}', {
      'money': money,
      'label': e.label,
    }),
  };
}

class _Grid extends StatelessWidget {
  const _Grid(this.onHistory);
  final VoidCallback onHistory;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final book = scope.data.book;
    final today = scope.data.now;
    final month = scope.data.month;
    final head = headline(book, today);
    final bills = scope.data.billsToPay;
    final recap = scope.data.newRecap;
    // One card at a time, so that the budgets stay in view.
    final askBackup =
        scope.data.asksForBackup && recap == null && bills.isEmpty;
    final win = recap == null && bills.isEmpty && !askBackup
        ? book.weekWin(today)
        : null;
    final plan = book.planTotal();
    final used = plan == 0 ? 0.0 : (plan - book.leftTotal(month)) / plan;
    final nearlyOut = (used * 100).round() >= 90;
    return LayoutBuilder(
      builder: (context, box) {
        final extra =
            book.planned.isEmpty ||
                recap != null ||
                bills.isNotEmpty ||
                askBackup ||
                win != null
            ? 76.0
            : 0.0;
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
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: _BigNumber(
                        head.sen,
                        38,
                        Text.rich(
                          TextSpan(
                            text: '${head.over} ',
                            children: [
                              TextSpan(
                                text: head.under,
                                style: linkStyle(scope.palette),
                              ),
                            ],
                          ),
                        ),
                        onTap: onHistory,
                      ),
                    ),
                  ),
                  if (plan > 0)
                    SizedBox.square(
                      dimension: 76,
                      child: SpentRing(
                        // Only a spend moves it.
                        key: ValueKey((scope.data.shared, month, plan)),
                        used,
                        nearlyOut ? scope.palette.down : scope.palette.mine,
                        scope.palette.card,
                        label: (percent) => Text.rich(
                          TextSpan(
                            text: '$percent%',
                            style: TextStyle(
                              color: nearlyOut ? scope.palette.down : null,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              height: 1.15,
                            ),
                            children: [
                              TextSpan(
                                text: '\n${tr('spent')}',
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
            else if (recap != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: RowCard(
                  tr('{month} is wrapped up!', {
                    'month': monthName(recap.month),
                  }),
                  sub: tr('See how it went'),
                  icon: Icons.chevron_right_rounded,
                  onTap: () => showRecap(context, recap),
                ),
              )
            else if (bills.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: RowCard(
                  bills.length == 1
                      ? tr('1 bill still to pay')
                      : tr('{count} bills still to pay', {
                          'count': bills.length,
                        }),
                  sub: bills.map((b) => b.bill.name).join(', '),
                  icon: Icons.chevron_right_rounded,
                  onTap: () => openSheet(context, const BillsSheet()),
                ),
              )
            else if (askBackup)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: RowCard(
                  scope.data.backup.on
                      ? tr('Keep your backup code')
                      : tr('Keep your records safe?'),
                  sub: scope.data.backup.on
                      ? tr('One more step')
                      : tr('Turn on automatic backup'),
                  icon: Icons.chevron_right_rounded,
                  onTap: () => openBackup(context),
                ),
              )
            else if (win != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: RowCard(
                  tr('You kept to your plan last week'),
                  sub: tr('See how you did'),
                  icon: Icons.chevron_right_rounded,
                  onTap: () => showWeek(context, win),
                ),
              ),
            for (final b in shown)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _GridRow(
                  key: ValueKey((scope.data.shared, month, b.id, b.monthly)),
                  b,
                  height,
                ),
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
  const _GridRow(this.budget, this.height, {super.key});
  final Budget budget;
  final double height;
  @override
  Widget build(BuildContext context) {
    final scope = Scope.of(context);
    final p = scope.palette;
    final book = scope.data.book;
    final month = scope.data.month;
    final colour = rowColour(budget, book.budgets);
    final text = leftText(book, budget, month);
    final paid = text == tr('Paid');
    final full = paid
        ? 8
        : budget.monthly == 0
        ? 0
        : (book.left(budget, month) * 8 / budget.monthly).ceil().clamp(0, 8);
    final ink = scope.dark ? p.ink : rowInk;
    final bar = scope.dark ? colour : rowInk;
    return Hop(
      book.spent(budget.id, month),
      child: ConstrainedBox(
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
                              child: Words(
                                budget.name,
                                lines: 1,
                                style: big(23),
                              ),
                            ),
                            SwapText(
                              text,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        Blocks(full, bar),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 8, 8, 8),
                  child: Tap(
                    onTap: () =>
                        openSheet(context, SpendSheet(budget: budget.id)),
                    label: tr('Add to {name}', {'name': budget.name}),
                    colour: scope.dark ? colour : Colors.white,
                    ink: rowInk,
                    radius: 16,
                    child: SizedBox(
                      width: 58,
                      child: AnimatedSwitcher(
                        duration: isStill(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 600),
                        switchInCurve: const Interval(0.5, 1, curve: spring),
                        switchOutCurve: const Interval(0.5, 1),
                        transitionBuilder: (child, turn) =>
                            ScaleTransition(scale: turn, child: child),
                        child: Icon(
                          paid ? Icons.check_rounded : Icons.add_rounded,
                          key: ValueKey(paid),
                          size: 30,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
