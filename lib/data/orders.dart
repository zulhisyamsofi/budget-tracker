import 'dart:convert';
import 'dart:math';

import 'app_reactions.dart';
import 'book.dart';
import 'chat.dart';
import 'clean.dart';
import 'controller.dart';
import 'days.dart';
import 'fixes.dart';
import 'guide.dart';
import 'language.dart';
import 'models.dart';
import 'money.dart';
import 'money_parser.dart';
import 'money_replies.dart';
import 'order_parser.dart';
import 'recap.dart';
import 'small_talk.dart';
import 'spend_parser.dart';

/// What the chat still needs to know before it can do an [Order].
enum Want {
  /// Which record. The ones to choose from are in [Say.items], if there are any.
  item,

  /// The record is from another day, so is it really that one?
  sure,

  /// After one "undo", the next can mean "bring it back" or "the one before".
  which,
  name,
  sen,

  /// An amount that can also wait.
  monthly,
  day,
  wallet,
  budget,
  jar,

  /// What is wrong with a record.
  part,

  /// A savings jar of that name is not there. Make it?
  make,
}

/// The records before and after something that was asked for in the chat, so
/// that it can be undone, also after the app was closed.
class Change {
  const Change(this.parts);

  /// By space, table and id: what was there before, and what is there now.
  final Map<String, ({Object? before, Object? after})> parts;

  Map<String, Object?> toJson() => {
    for (final MapEntry(:key, :value) in parts.entries)
      key: [value.before, value.after],
  };

  /// Null when a part of it can't be put back, so that it never does half.
  static Change? read(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final parts = <String, ({Object? before, Object? after})>{};
    for (final MapEntry(:key, :value) in json.entries) {
      if ((key.split(' '), value) case (
        ['own' || 'family', final table, final id],
        [final Map<String, Object?>? before, final after],
      ) when table != 'setting') {
        try {
          if (before != null &&
              !believable(itemFromJson(table, id, before, by: ''))) {
            return null;
          }
        } catch (_) {
          return null;
        }
        parts[key] = (before: before, after: after);
      } else {
        return null;
      }
    }
    return Change(parts);
  }
}

/// Something that was asked for in the chat, with the answer. The talk is the
/// person's own: a family never sees it.
class Note {
  const Note(
    this.id, {
    required this.day,
    required this.at,
    this.said = '',
    this.reply = '',
    this.order,
    this.want,
    this.change,
    this.me,
    this.wallets = false,
    this.tapped = false,
  });
  final String id, day;
  final int at;

  /// Their message, and the answer. Without an answer it is only here to be
  /// undone.
  final String said, reply;

  /// What was asked for, and what is still missing.
  final Order? order;
  final Want? want;
  final Change? change;

  /// Who I was in the family it is about.
  final String? me;

  /// Says what is in a wallet, which can be hidden.
  final bool wallets;

  /// Their message was a tap on one of the choices.
  final bool tapped;

  /// What the app reacts to the message with. A plain "okay" gets nothing
  /// else, and neither does one that only leads to the next question.
  String? get reaction => order?.what == Do.fine
      ? '👌'
      : tapped && want == null
      ? okay(id)
      : null;

  Map<String, Object?> toJson({bool old = false}) => {
    'id': id,
    'day': day,
    'at': at,
    if (said.isNotEmpty) 'said': said,
    if (reply.isNotEmpty) 'reply': reply,
    if (order case final o?) ...{
      'do': o.what.name,
      if (o.facts.isNotEmpty) 'facts': o.facts,
    },
    if (want != null && !old) 'want': want!.name,
    'change': ?old ? null : change?.toJson(),
    'me': ?me,
    if (wallets) 'wallets': true,
    if (tapped) 'tapped': true,
  };

  static Note? read(Object? json) {
    if (json case {
      'id': final String id,
      'day': final String day,
      'at': final int at,
    } when isDay(day)) {
      final what = Do.values.asNameMap()[json['do']];
      return Note(
        id,
        day: day,
        at: at,
        said: cleanText('${json['said'] ?? ''}'),
        reply: _plain(
          '${json['reply'] ?? ''}'.split('\n').map(cleanText).join('\n'),
        ),
        order: what == null
            ? null
            : Order(what, {
                if (json['facts'] case final Map<String, Object?> facts)
                  for (final MapEntry(:key, :value) in facts.entries)
                    key: '$value',
              }),
        want: what == null ? null : Want.values.asNameMap()[json['want']],
        change: Change.read(json['change']),
        me: switch (json['me']) {
          final String me => me,
          _ => null,
        },
        wallets: json['wallets'] == true,
        tapped: json['tapped'] == true,
      );
    }
    return null;
  }
}

/// Answers had an emoji at the end of a sentence up to version 0.25. They are
/// kept as they were written, so it goes when they are read.
String _plain(String reply) => reply.replaceAll(
  RegExp(r'(?<=[.!?”]) [\u{1f300}-\u{1faff}]', unicode: true),
  '',
);

/// The answer to an [Order], and what it still asks for.
class _Answer {
  const _Answer(this.text, {this.want, this.order, this.wallets = false});
  final String text;
  final Want? want;

  /// What the answer to [want] completes, when it isn't the same order.
  final Order? order;
  final bool wallets;
}

/// "For" in "for food 600"
final _forWhat = RegExp(r'^(?:for|untuk)\s+', caseSensitive: false);

/// "Not a spend", while a question about one is open.
final _noSpend = RegExp(
  r"^(?:(?:it.?s|that.?s|its|this is|tu|ni|itu|eh|no|actually)[,\s]+)*(?:not (?:a )?(?:spend(?:ing)?|expense)|bukan (?:belanja|spend(?:ing)?|perbelanjaan)|not spending|don.?t (?:save|record|add) (?:it|this|that)|jangan (?:simpan|rekod|catat)(?: (?:tu|ni))?)(?: (?:la|lah|ya|je|tau))*[.!]*$",
  caseSensitive: false,
);
final _cancel = RegExp(
  r'^(?:cancel|never ?mind|nvm|forget it|no|nope|nah|not now|later|skip|keep it|leave it|batal|batalkan|'
  r'tak jadi|tak payah|tak|x|tidak|takpe|nanti|nanti la|lupakan|biar je)[.!]*$',
  caseSensitive: false,
);
final _yes = RegExp(
  r'^(?:yes|y|ya|yup|yeah|yep|ok|okay|sure|boleh|betul|do it|remove it|delete it|yes please)[.!]*$',
  caseSensitive: false,
);

/// How many answers stay in the talk, and how many of them can be undone.
const _kept = 60, _undoable = 12;

/// Does what someone asks for in the chat, and answers.
extension Orders on Controller {
  String get _key => shared ? 'notesFamily' : 'notes';

  List<Note> get _notes {
    final saved = settings[_key];
    if (saved == null || saved.isEmpty) return const [];
    final List<Object?> all;
    try {
      all = jsonDecode(saved) as List;
    } catch (_) {
      // Damaged. The talk goes on without them.
      return const [];
    }
    return [
      for (final n in all)
        ?switch (Note.read(n)) {
          final note? when !shared || note.me == family.me => note,
          _ => null,
        },
    ];
  }

  /// What was asked and answered, oldest first.
  List<Note> get notes => [
    for (final n in _notes)
      if (n.reply.isNotEmpty) n,
  ];

  void _keep(Note note) {
    final all = [..._notes, note];
    final kept = all.skip(max(0, all.length - _kept)).toList();
    set(
      _key,
      jsonEncode([
        for (final (i, n) in kept.indexed)
          n.toJson(old: i < kept.length - _undoable),
      ]),
    );
  }

  // Changes.

  Map<String, Item> _shot() => {
    for (final i in personal.items)
      if (i is! Setting) 'own ${i.table} ${i.id}': i,
    if (shared)
      for (final i in family.book.items)
        if (i is! Setting) 'family ${i.table} ${i.id}': i,
  };

  /// Does [act], and tells what became different.
  Change? _watch(void Function() act) {
    final before = _shot();
    act();
    final after = _shot();
    final parts = <String, ({Object? before, Object? after})>{};
    for (final key in {...before.keys, ...after.keys}) {
      final a = before[key], b = after[key];
      if (identical(a, b)) continue;
      final was = a?.toJson(), now = b?.toJson();
      if (jsonEncode(was) != jsonEncode(now)) {
        parts[key] = (before: was, after: now);
      }
    }
    return parts.isEmpty ? null : Change(parts);
  }

  /// Does [act] without a word, so that "undo" knows about it.
  void logChange(void Function() act) {
    final change = _watch(act);
    if (change == null) return;
    _keep(
      Note(
        newId(),
        day: today,
        at: now.millisecondsSinceEpoch,
        change: change,
        me: shared ? family.me : null,
      ),
    );
  }

  /// Whether everything is still the way [change] left it, so that taking it
  /// back undoes nothing else.
  bool _stands(Change change) {
    final now = <String, Item>{};
    void look(String space, Iterable<Item> items) {
      for (final i in items) {
        final key = '$space ${i.table} ${i.id}';
        if (change.parts.containsKey(key)) now[key] = i;
      }
    }

    look('own', personal.items);
    if (shared) look('family', family.book.items);
    for (final MapEntry(:key, :value) in change.parts.entries) {
      if (key.startsWith('family ') && !shared) return false;
      if (jsonEncode(now[key]?.toJson()) != jsonEncode(value.after)) {
        return false;
      }
      // Something new that is in use by now.
      if (value.before != null) continue;
      final [_, table, id] = key.split(' ');
      final used = [...personal.entries, if (shared) ...book.entries].any(
        (e) =>
            !change.parts.containsKey('own entry ${e.id}') &&
            !change.parts.containsKey('family entry ${e.id}') &&
            switch (table) {
              'budget' => e.budget == id,
              'wallet' => e.wallet == id || e.to == id,
              'jar' => e.jar == id,
              'debt' => e.debt == id,
              'bill' => e.bill == id,
              _ => false,
            },
      );
      if (used || table == 'wallet' && personal.wallets.length == 1) {
        return false;
      }
    }
    return true;
  }

  void _revert(Change change) {
    final now = _shot();
    List<Item> put(String space) => [
      for (final MapEntry(:key, :value) in change.parts.entries)
        if (key.split(' ') case [
          final s,
          final table,
          final id,
        ] when s == space)
          if (value.before case final Map<String, Object?> json)
            itemFromJson(table, id, json, by: s == 'family' ? family.me : null),
    ];
    List<Item> remove(String space) => [
      for (final MapEntry(:key, :value) in change.parts.entries)
        if (key.startsWith('$space ') && value.before == null) ?now[key],
    ];
    restoreItems(
      put: put('own'),
      remove: remove('own'),
      putFamily: put('family'),
      removeFamily: remove('family'),
    );
  }

  // The records it can be about.

  /// The person's own records that show in this talk, the last one first.
  List<Entry> get _mine {
    final mine = [
      for (final e in book.entries.reversed)
        if (canChange(e)) e,
      // Money of one's own that was just written in the family's talk.
      if (shared)
        for (final e in personal.entries.reversed)
          if (!e.kind.ofFamily &&
              e.kind != Kind.spend &&
              e.label.isNotEmpty &&
              now.millisecondsSinceEpoch - e.at < 600000)
            e,
    ];
    final place = {for (final (i, e) in mine.indexed) e.id: i};
    return mine..sort((a, b) {
      final at = b.at.compareTo(a.at);
      return at != 0 ? at : place[a.id]!.compareTo(place[b.id]!);
    });
  }

  bool _isOwn(Entry e) => !shared || personal.entries.any((o) => o.id == e.id);
  Book _bookOf(Entry e) =>
      shared && book.entries.any((o) => o.id == e.id) ? book : personal;

  /// What [e] is called in the talk.
  String nameOf(Entry e) {
    if (e.kind == Kind.spend || e.kind == Kind.income && e.label.isNotEmpty) {
      return e.label;
    }
    final own = _bookOf(e);
    final to = personal.wallet(e.to);
    final jar = own.jars.where((j) => j.id == e.jar).firstOrNull;
    return jar != null
        ? jar.name
        : moneyTitle(
            e.kind,
            person: own.debts.where((d) => d.id == e.debt).firstOrNull?.person,
            to: to?.name,
            cash: to != null && to == cashWallet(wallets),
            later: to != null && to.later,
          );
  }

  String _called(Entry e) => '“${nameOf(e)}”, ${rm(e.sen)}';

  /// Two spends of one message belong together.
  List<Entry> _together(List<Entry> mine) {
    final first = mine.first;
    final same = mine
        .takeWhile((e) => (first.at - e.at).abs() < 500 && e.day == first.day)
        .toList();
    // More than that came from another app.
    return same.length > 5 ? [first] : same;
  }

  /// Which of [Say.items] are still there.
  List<Entry> _items(Order order) {
    final ids = (order[Say.items] ?? '').split(',');
    return [
      for (final e in _mine)
        if (ids.contains(e.id)) e,
    ];
  }

  // The talk.

  /// The last answer, while nothing newer was written after it.
  Note? get openNote {
    final last = _notes.lastOrNull;
    if (last == null || last.reply.isEmpty) return null;
    bool newer(Entry e) => canChange(e) && e.at > last.at;
    return book.entries.any(newer) ||
            shared &&
                personal.entries.any(
                  (e) =>
                      !e.kind.ofFamily &&
                      e.kind != Kind.spend &&
                      e.at > last.at,
                )
        ? null
        : last;
  }

  /// Whether [note] still waits for an answer.
  bool asksFor(Note note) =>
      note.want != null &&
      openNote?.id == note.id &&
      (note.order?.what == Do.newCategory ||
          waiting.every((w) => w.isBefore(note.day, note.at)));

  /// Whether what [note] did can be taken back with a tap.
  bool canTakeBack(Note note) =>
      note.change != null && openNote?.id == note.id && _stands(note.change!);

  /// Takes back what [note] did.
  void takeBack(Note note) => _answer(
    _brings(note) ? tr('Bring it back') : tr('Undo'),
    Order(_brings(note) ? Do.redo : Do.undo),
  );
  bool _brings(Note note) =>
      note.order?.what == Do.undo || note.order?.what == Do.remove;

  /// The word for [takeBack].
  String takeBackLabel(Note note) =>
      _brings(note) ? tr('Bring it back') : tr('Undo');

  /// Hears a request, or the answer to a question about one. False when [text]
  /// is something else, such as a spend.
  bool hear(String text) {
    final said = text.trim();
    final last = waiting.lastOrNull;
    final talk = last != null && !last.fixes && _isTalk(last);
    // What is further up is not what "undo" or "hello" is about.
    final late = last != null && passed(last);
    final waits = last != null && !talk && !late;
    final open = openNote;
    // Not while something newer is asked, such as which wallet it came into.
    final asked =
        open != null &&
            asksFor(open) &&
            (last == null || last.isBefore(open.day, open.at))
        ? open
        : null;
    // "It was yesterday" is about what waits.
    if (waits && !last.fixes && dayOnly(said) != null) return false;
    // "Both yesterday", when one of the two still waits
    if (waits && !last.fixes && dayOfBoth(said, now) != null) {
      final day = dayOfBoth(said, now)!;
      final other = _mine
          .where((e) => e.kind == Kind.spend && e.day == today)
          .firstOrNull;
      moveWaiting(day);
      if (other != null) {
        logChange(
          () => spend(
            sen: other.sen,
            name: other.label,
            budget: other.budget!,
            wallet: (shared ? walletSide(other)?.wallet : other.wallet) ?? '',
            day: day,
            edit: other,
          ),
        );
      }
      return true;
    }
    // "Forget the brunch"
    if (last != null && !last.fixes && _forgets(said, last.text)) {
      dropWaiting(waiting.length - 1);
      _say(said, _dropped(last), null, null);
      return true;
    }
    final heard = meant(said);
    final order = readOrder(
      heard,
      book,
      personal,
      records: _mine,
      nameOf: nameOf,
      now: now,
      waits: waits,
    );

    if (asked != null && asked.change == null && order?.what == Do.undo) {
      // It is about the question, not about what came before it.
      _say(said, _Answer(tr('Okay, never mind then.')), null, null);
      return true;
    }
    if (asked != null) {
      // "Target 5000" is how much, when that was asked.
      final amount =
          (asked.want == Want.sen || asked.want == Want.monthly) &&
          const {Do.newJar, Do.setBudget}.contains(order?.what) &&
          order![Say.name] == null &&
          order[Say.budget] == null &&
          order[Say.unknown] == null;
      final direct =
          !amount &&
          order != null &&
          (!_loose.contains(order.what) || order[Say.talk] == Talk.hurt.name) &&
          !(asked.want == Want.name &&
              order[Say.talk] != Talk.hurt.name &&
              !const {Do.undo, Do.guide, Do.unsure}.contains(order.what));
      if (!direct || _cancel.hasMatch(said)) {
        final facts = _factsIn(heard, asked);
        if (facts != null) {
          _answer(said, asked.order!.plus(facts));
          return true;
        }
        if (_cancel.hasMatch(said)) {
          _say(said, _Answer(tr('Okay, never mind then.')), null, null);
          return true;
        }
      }
    }
    if (_followUp(said, order, waits: waits) case final more?) {
      if (talk) dropWaiting(waiting.length - 1);
      _answer(said, more);
      return true;
    }
    if (waits && !last.fixes && order == null && _noSpend.hasMatch(said) ||
        waits && !last.fixes && _cancel.hasMatch(said)) {
      dropWaiting(waiting.length - 1);
      _say(said, _dropped(last), null, null);
      return true;
    }
    if (order == null) {
      if (!late || last.fixes || !_cancel.hasMatch(said)) return false;
      dropWaiting(waiting.length - 1);
      _say(said, _dropped(last), null, null);
      return true;
    }
    // "Cancel" is the short way out of a question.
    if (waits && _cancel.hasMatch(said)) {
      if (last.fixes) return false;
      dropWaiting(waiting.length - 1);
      _say(said, _dropped(last), null, null);
      return true;
    }
    // What came before was no spend, so it is not what this is about.
    if (talk) dropWaiting(waiting.length - 1);
    if (waits && order.what == Do.undo) {
      final fixes = last.fixes;
      dropWaiting(waiting.length - 1);
      _say(
        said,
        _Answer(
          fixes ? tr('Okay, I’ll leave it as it was.') : _dropped(last).text,
        ),
        null,
        null,
      );
      return true;
    }
    _answer(said, order);
    return true;
  }

  bool _forgets(String said, String what) {
    final m = RegExp(
      r'^(?:forget|never ?mind|nvm|skip|lupakan|ignore|cancel|batal(?:kan)?|tak jadi)(?: about)?(?: the| my| that)? (.+?)(?: (?:tu|please|pls|la|lah|je))*$',
      caseSensitive: false,
    ).firstMatch(said);
    return m != null &&
        ' ${what.toLowerCase()} '.contains(' ${m[1]!.toLowerCase()} ');
  }

  /// What a few words mean after the last answer: "just food" after "how much
  /// is left?", or "this week only" after "what did I spend?". [read] is what
  /// they mean on their own. Null when they are nothing of the kind.
  Order? _followUp(String said, Order? read, {required bool waits}) {
    final last = openNote?.order;
    if (last == null || waits || said.split(RegExp(r'\s+')).length > 5) {
      return null;
    }
    RegExp re(String p) => RegExp(p, caseSensitive: false);
    final clear =
        read != null && read.what != Do.unsure && read[Say.unknown] == null;
    final plain = said
        .replaceAll(RegExp(r'[?.!,]+(?=\s|$)'), '')
        .replaceFirst(
          re(
            r'^(?:(?:and|just|only|what about|how about|for|untuk|yang|kalau|macam mana dengan|the|in|on)\s+)+',
          ),
          '',
        )
        .replaceFirst(
          re(
            r'(?:\s+(?:only|je|jer|sahaja|saja|pulak|pula|lak|tu|pls|please|ya))+$',
          ),
          '',
        );
    // A whole question starts anew.
    final whole =
        clear &&
        re(
          r'\b(?:how|what|berapa|spend|spent|spending|belanja|total|left|baki)\b',
        ).hasMatch(plain);
    switch (last.what) {
      // "In cash", after what is left or what is in the wallets
      case Do.left || Do.wallets
          when namedWallet(
                plain.replaceFirst(re(r'^(?:dalam|kat|di|dekat|dan)\s+'), ''),
                personal.wallets,
              ) !=
              null:
        return Order(Do.wallets, {
          Say.wallet: namedWallet(
            plain.replaceFirst(re(r'^(?:dalam|kat|di|dekat|dan)\s+'), ''),
            personal.wallets,
          )!.id,
        });
      // "Per day?" and "biggest?"
      case Do.left
          when re(
            r'^(?:(?:a|per|each|every) day|daily|sehari|setiap hari|one day)$',
          ).hasMatch(plain):
        return const Order(Do.left, {Say.daily: '1'});
      case Do.spent
          when last[Say.from] != null &&
              re(
                r'^(?:(?:the|which|what|yang|mana)\s+)*(?:biggest|most|highest|top|most expensive|paling (?:banyak|besar|mahal))(?: one| category| kategori)?$',
              ).hasMatch(plain):
        return last.plus({
          Say.most: re(r'category|kategori').hasMatch(plain) ? Say.budget : '1',
        });
      // "On grab"
      case Do.spent
          when last[Say.from] != null &&
              re(
                r'^(?:and |how about |what about )?(?:on|at|for|kat|untuk)\s',
              ).hasMatch(said) &&
              !RegExp(r'\d').hasMatch(said) &&
              dayOnly(said) == null &&
              !re(
                r'\b(?:week|month|year|minggu|bulan|tahun)\b',
              ).hasMatch(plain) &&
              namedBudget(plain, book.budgets) == null:
        return Order(Do.spent, {
          Say.from: last[Say.from]!,
          Say.until: last[Say.until]!,
          Say.unknown: plain,
        });
      // "This month", after what is left
      case Do.left
          when re(r'^(?:this month|bulan (?:ni|ini))$').hasMatch(plain):
        return last;
      case Do.left || Do.spent when whole:
        return null;
      case Do.left || Do.spent
          when !clear ||
              read.what == Do.spent ||
              // "Last month?" asks. "It was yesterday" moves the last spend.
              read.what == Do.day &&
                  !re(
                    r'\b(?:it|that|was|actually|sebenarnya|change|tukar|move)\b',
                  ).hasMatch(said):
        if (this.read(said).sen != null) return null;
        if (re(
          r'^which(?: one| category)?$|^(?:yang )?mana(?: satu)?$',
        ).hasMatch(plain)) {
          return last.what == Do.left
              ? const Order(Do.left, {Say.over: '1'})
              : last.plus({Say.most: Say.budget});
        }
        if (namedBudget(plain, book.budgets) case final budget?) {
          return Order(last.what, {
            for (final MapEntry(:key, :value) in last.facts.entries)
              if (key == Say.from || key == Say.until) key: value,
            Say.budget: budget.id,
          });
        }
        // The time, for the same category as before.
        final time = readOrder(
          'how much did i spend $plain',
          book,
          personal,
          records: _mine,
          nameOf: nameOf,
          now: now,
        );
        if (time?.what != Do.spent ||
            time![Say.unknown] != null ||
            time[Say.budget] != null ||
            !re(
              r'\b(?:today|yesterday|week|month|year|semalam|hari|minggu|bulan|tahun|monday|tuesday|wednesday|thursday|friday|saturday|sunday|isnin|selasa|rabu|khamis|jumaat|sabtu|ahad)\b',
            ).hasMatch(plain)) {
          return null;
        }
        return time.plus({Say.budget: ?last[Say.budget]});
      case Do.newJar || Do.pour || Do.saved
          when re(r'\b(?:berapa|how much|total)\b').hasMatch(plain) &&
              re(
                r'\b(?:ada|now|there|inside|dalam|so far|saved|terkumpul)\b',
              ).hasMatch(plain):
        return const Order(Do.saved);
      case Do.newJar || Do.pour:
        final sen = re(
          r'^(?:add|put|save|tambah|masuk(?:kan)?|simpan)\s+(\S+(?:\s+ringgit)?)(?:\s+(?:in|into|to|dalam|ke)(?: it| that| tu)?)?$',
        ).firstMatch(plain)?[1];
        final jar =
            book.openJars.where((j) => j.id == last[Say.jar]).firstOrNull ??
            book.openJars
                .where(
                  (j) => j.name.toLowerCase() == last[Say.name]?.toLowerCase(),
                )
                .firstOrNull;
        return jar == null || sen == null || readAmount(sen) == null
            ? null
            : Order(Do.pour, {Say.jar: jar.id, Say.sen: '${readAmount(sen)}'});
      // "Make it 450"
      case Do.setBudget
          when last[Say.budget] != null &&
              re(
                r'^(?:(?:no|actually|sorry|eh|make (?:it|that)|change (?:it |that )?to|change (?:it|that)|set (?:it )?(?:to )?|tukar(?: jadi| ke)?|jadi(?:kan)?|ubah(?: jadi| ke)?|sebenarnya|silap)\s+)+(\S+(?:\s+ringgit)?)$',
              ).hasMatch(plain):
        final sen = readAmount(
          plain.replaceFirst(
            re(
              r'^(?:(?:no|actually|sorry|eh|make|it|that|change|to|set|tukar|jadi(?:kan)?|ke|ubah|sebenarnya|silap)\s+)+',
            ),
            '',
          ),
        );
        return sen == null
            ? null
            : Order(Do.setBudget, {
                Say.budget: last[Say.budget]!,
                Say.sen: '$sen',
              });
      case Do.setBudget || Do.newCategory
          when re(
            r'^(?:monthly|every month|each month|a month|sebulan|setiap bulan|bulanan)$',
          ).hasMatch(plain):
        return const Order(Do.fine);
      case Do.guide:
        if (last[Say.guide] == Guide.deleteSpend.name &&
            re(r'^(?:all|everything|semua)\b').hasMatch(plain)) {
          return const Order(Do.wipe);
        }
        return re(
              r"^(?:where(?:'s|’s|s| is)? (?:that|it)|(?:kat |di )?mana(?: tu)?|show me|take me there)$",
            ).hasMatch(plain)
            ? last
            : null;
      // More about something that nobody here knows.
      case Do.unsure when last[Say.guide] == null:
        return !clear && !RegExp(r'\d').hasMatch(said) ||
                read?.what == Do.again ||
                re(
                  r'^(?:pls|please|sure ah|really|betul ke|tolong la)$',
                ).hasMatch(plain)
            ? const Order(Do.unsure)
            : null;
      case _:
        return null;
    }
  }

  _Answer _dropped(Waiting w) => _Answer(
    tr('Okay, I dropped “{text}”. Nothing was saved.', {'text': w.text}),
  );

  /// Does [act] for an answer to a question further up, and replies to it.
  /// False when nothing was saved, because there is more to ask.
  bool answerLate(String said, void Function() act) {
    final before = _notes.lastOrNull?.id;
    act();
    final all = _notes;
    final done = all.lastOrNull;
    if (done == null || done.id == before) return false;
    // The reply takes the place of the silent note, see [logChange].
    set(
      _key,
      jsonEncode([for (final n in all.take(all.length - 1)) n.toJson()]),
    );
    final ids = {
      for (final key in done.change!.parts.keys)
        if (key.split(' ') case [_, 'entry', final id]) id,
    };
    final entry = _mine.where((e) => ids.contains(e.id)).firstOrNull;
    final budget = entry?.kind == Kind.spend
        ? book.budget(entry!.budget)
        : null;
    _say(
      said,
      _Answer(
        entry == null
            ? tr('Got it.')
            : budget == null
            ? tr('Got it, {item} is added.', {'item': _called(entry)})
            : tr('Got it, {item} went into {name}.', {
                'item': _called(entry),
                'name': budget.name,
              }),
      ),
      null,
      done.change,
    );
    return true;
  }

  static const _loose = {
    Do.hello,
    Do.talk,
    Do.thanks,
    Do.fine,
    Do.again,
    Do.amount,
  };

  bool _isTalk(Waiting w) =>
      readWaitingOwn(w) == null &&
      readWaiting(w).missing == Missing.amount &&
      readWaiting(w).talk;

  /// Taps one of the [choices] under [note].
  void choose(Note note, String label, Map<String, String> facts) =>
      facts.isEmpty
      ? _say(
          label,
          _Answer(tr('Okay, never mind then.')),
          null,
          null,
          tapped: true,
        )
      : facts[_run] != null
      ? _answer(
          label,
          Order(Do.values.byName(facts[_run]!), {...facts}..remove(_run)),
          // Those under "what can you do?" are questions of their own.
          tapped: !const {
            Do.help,
            Do.guide,
            Do.unsure,
            Do.talk,
          }.contains(note.order?.what),
        )
      : _answer(label, note.order!.plus(facts), tapped: true);

  static const _run = 'run';

  /// The category and the month (yyyy-mm) that [note] answers a question
  /// about, when there are spends to show.
  ({String budget, String month})? categoryOf(Note note) {
    final o = note.order;
    if (o == null || !const {Do.left, Do.spent, Do.afford}.contains(o.what)) {
      return null;
    }
    final budget = book.budget(
      o[Say.budget] ??
          (o[Say.unknown] == null
              ? null
              : parseBudget(o[Say.unknown]!, book.budgets)),
    );
    // "How much on grab?" is about names, not about a category.
    if (budget == null || !note.reply.contains(budget.name)) return null;
    final month = (o[Say.until] ?? note.day).substring(0, 7);
    return book.spends(month).any((e) => e.budget == budget.id)
        ? (budget: budget.id, month: month)
        : null;
  }

  void _answer(String said, Order order, {bool tapped = false}) {
    late _Answer answer;
    final change = _watch(() => answer = _do(order));
    _say(said, answer, answer.order ?? order, change, tapped: tapped);
    // The question about an earlier spend was which category, and here it is.
    if (order.what == Do.newCategory && change != null) {
      _fill(namedLike(order[Say.name] ?? '')?.id);
    }
  }

  void _say(
    String said,
    _Answer answer,
    Order? order,
    Change? change, {
    bool tapped = false,
  }) => _keep(
    Note(
      newId(),
      day: today,
      at: now.millisecondsSinceEpoch,
      said: said,
      reply: answer.text,
      order: order,
      want: answer.want,
      change: change,
      me: shared ? family.me : null,
      wallets: answer.wallets,
      tapped: tapped,
    ),
  );

  /// Gives the category that was just made to the spend that waits for one.
  void _fill(String? budget) {
    final last = waiting.lastOrNull;
    if (last == null || budget == null) return;
    if (fixing(last) case final entry?) {
      recategorise(entry, budget);
    } else if (readWaitingOwn(last) == null &&
        const {Missing.budget, null}.contains(readWaiting(last).missing) &&
        fills(last)) {
      answer(waiting.length - 1, budget, made: true);
    }
  }

  /// What [said] answers to the question of [note]. Null when it is something
  /// else.
  /// Whether the last answer asked how much.
  bool get waitsForMoney =>
      openNote?.want == Want.sen || openNote?.want == Want.monthly;

  Map<String, String>? _factsIn(String said, Note note) {
    final order = note.order!;
    final sen = readAmount(said);
    final money = read(said).sen != null;
    switch (note.want!) {
      case Want.sure:
        return _yes.hasMatch(said) ? const {Say.sure: '1'} : null;
      case Want.make:
        return _yes.hasMatch(said) ? const {Say.sure: '1'} : null;
      case Want.which || Want.part:
        return null;
      case Want.sen || Want.monthly:
        if (sen != null) return {Say.sen: '$sen'};
        if (order.what == Do.newWallet &&
            RegExp(
              r'^(?:rm ?)?0+(?:\.0+)?$|^(?:zero|empty|none|nothing|nil|kosong|takde|tak ada|xde|sifar)(?: (?:yet|lagi|je|now))?$',
              caseSensitive: false,
            ).hasMatch(said)) {
          return const {Say.sen: '0'};
        }
        // "Set budget 150", "target 5000", "put 100 in it"
        final bare = said
            .replaceFirst(
              RegExp(
                r"^(?:(?:set|put|make|letak|add|the|a|its|it's|it is|it|is|to|at|monthly|budget|bajet|limit|target|goal|baki|awal|balance|opening|amount|jumlah|ada|about|around|dalam|sekarang|now)\s+)+",
                caseSensitive: false,
              ),
              '',
            )
            .replaceFirst(
              RegExp(
                r'(?:\s+(?:in it|inside|in there|for it|je|ya|la|only|now|please|pls))+$',
                caseSensitive: false,
              ),
              '',
            );
        if (bare != said && readAmount(bare) != null) {
          return {Say.sen: '${readAmount(bare)}'};
        }
        // "100 a month"
        if (RegExp(
              r'^(\S+(?:\s+(?:ringgit|rm))?)\s+(?:a month|per month|monthly|sebulan)$',
              caseSensitive: false,
            ).firstMatch(said)
            case final m? when readAmount(m[1]!) != null) {
          return {Say.sen: '${readAmount(m[1]!)}'};
        }
        return note.want == Want.monthly && _cancel.hasMatch(said)
            ? const {Say.skip: '1'}
            : null;
      case _ when _cancel.hasMatch(said):
        return null;
      case Want.name:
        // "Lunch 18" is not what the new one is called.
        if (said.split(' ').length > 5) return null;
        if (!money) {
          final name = said.replaceFirst(
            RegExp(
              r"^(?:(?:it.?s|its|for|untuk|called|nama(?:nya)?|a|my|the)\s+)+(?=\S)",
              caseSensitive: false,
            ),
            '',
          );
          return {Say.name: titled(name)};
        }
        // "Duit gaji 2980" came in.
        final own = readOwn(said);
        if (own?.kind == Kind.income && own?.ask != Ask.inOrOut) return null;
        final parsed = parseSpend(said);
        // "RM 10 a day" and "change to 40" are no names.
        if (RegExp(
          r'^(?:(?:a|per|every|each|setiap) \w+|sehari|sebulan|seminggu|daily|monthly|weekly|(?:no|actually|sorry|change|make|set|add|put|target|tukar)\b.*)$',
          caseSensitive: false,
        ).hasMatch(parsed.name)) {
          return null;
        }
        return read(said).known || parsed.name.isEmpty
            ? null
            : {Say.name: titled(parsed.name), Say.sen: '${parsed.sen}'};
      // "Makan 600", when it asked which budget
      case Want.budget
          when money &&
              order.what == Do.setBudget &&
              order.sen == null &&
              namedBudget(
                    parseSpend(said.replaceFirst(_forWhat, '')).name,
                    book.budgets,
                  ) !=
                  null:
        final parsed = parseSpend(said.replaceFirst(_forWhat, ''));
        return {
          Say.budget: namedBudget(parsed.name, book.budgets)!.id,
          Say.sen: '${parsed.sen}',
        };
      case _ when money:
        return null;
      case Want.day:
        final day = readDay(said, now);
        return day == null ? null : {Say.day: day};
      case Want.wallet:
        final wallet = namedWallet(said, personal.wallets);
        return wallet == null ? null : {Say.wallet: wallet.id};
      case Want.budget:
        final name = said.replaceFirst(
          RegExp(r'^(?:for|untuk)\s+', caseSensitive: false),
          '',
        );
        final budget = parseBudget(name, book.budgets);
        // "For pets" can become a category of its own.
        return budget != null
            ? {Say.budget: budget}
            : order.what == Do.setBudget && name != said
            ? {Say.unknown: titled(name)}
            : null;
      case Want.jar:
        final jar = namedJar(said, book.openJars);
        return jar == null ? null : {Say.jar: jar.id};
      case Want.item:
        final found = [
          for (final e in _items(order))
            if (nameOf(e).toLowerCase() == said.toLowerCase()) e,
        ];
        return found.length == 1 ? {Say.items: found.single.id} : null;
    }
  }

  /// What can be tapped as an answer to [note].
  List<({String label, Map<String, String> facts})> choices(Note note) {
    final order = note.order!;
    return switch (note.want!) {
      Want.item => [
        for (final e in _choosable(order))
          (
            label: e.day == today
                ? '${nameOf(e)} ${amount(e.sen)}'
                : '${nameOf(e)} ${amount(e.sen)}, ${dayName(e.day, now)}',
            facts: {Say.items: e.id, Say.sure: '1'},
          ),
        (label: tr('None of these'), facts: const {}),
      ],
      Want.sure => [
        (label: tr('Yes, remove it'), facts: const {Say.sure: '1'}),
        (label: tr('Keep it'), facts: const {}),
      ],
      Want.which => [
        (label: tr('Bring it back'), facts: const {_run: 'redo'}),
        if (_mine
                .where(
                  (e) => e.at < (int.tryParse(order[Say.before] ?? '') ?? 0),
                )
                .firstOrNull
            case final next?)
          (
            label: tr('Remove {item} too', {
              'item': '${nameOf(next)} ${amount(next.sen)}',
            }),
            facts: {_run: 'remove', Say.items: next.id, Say.sure: '1'},
          ),
      ],
      Want.part => [
        for (final (what, label) in [
          (Do.amount, tr('The amount')),
          if (_items(order).firstOrNull?.kind == Kind.spend) ...[
            (Do.category, tr('The category')),
            (Do.rename, tr('The name')),
          ],
          (Do.day, tr('The day')),
          if (personal.wallets.length > 1) (Do.wallet, tr('The wallet')),
          (Do.remove, tr('Remove it')),
        ])
          (
            label: label,
            facts: {
              _run: what.name,
              Say.items: ?order[Say.items],
              if (what == Do.remove) Say.sure: '1',
            },
          ),
      ],
      Want.monthly => [
        (label: tr('Not now'), facts: const {Say.skip: '1'}),
      ],
      Want.make => [
        (label: tr('Yes, make it'), facts: const {Say.sure: '1'}),
        (label: tr('No thanks'), facts: const {}),
      ],
      Want.budget => [
        for (final b in book.mostUsed(8, now))
          (label: b.name, facts: {Say.budget: b.id}),
        if (order[Say.unknown] case final name?
            when order.what == Do.setBudget && !budgetNameTaken(name))
          (
            label: tr('+ Add “{text}”', {'text': name}),
            facts: {
              _run: Do.newCategory.name,
              Say.name: name,
              if (order.sen != null && order[Say.more] == null)
                Say.sen: '${order.sen}',
            },
          ),
      ],
      Want.wallet => [
        for (final w in personal.wallets)
          (label: w.name, facts: {Say.wallet: w.id}),
      ],
      Want.jar => [
        for (final j in book.openJars) (label: j.name, facts: {Say.jar: j.id}),
      ],
      Want.day => [
        for (final back in [1, 2, 3])
          if (dayKey(DateTime(now.year, now.month, now.day - back))
              case final day)
            (label: dayName(day, now), facts: {Say.day: day}),
      ],
      Want.name || Want.sen => const [],
    };
  }

  /// What can be tapped under an answer that waits for nothing: a way to the
  /// page it is about, or something else to ask. One with [place] leads there,
  /// and is not for [choose].
  List<({String label, Map<String, String> facts})> tries(Note note) {
    if (openNote?.id != note.id) return const [];
    ({String label, Map<String, String> facts}) all(String label) =>
        (label: label, facts: {_place: Spot.questions.name});
    final order = note.order;
    switch (order?.what) {
      case Do.help:
        return [
          (label: tr('How much is left?'), facts: {_run: Do.left.name}),
          (
            label: tr('What did I spend today?'),
            facts: {_run: Do.spent.name, Say.from: today, Say.until: today},
          ),
          (label: tr('New category'), facts: {_run: Do.newCategory.name}),
          all(tr('What else can I ask?')),
        ];
      case Do.talk:
        return switch (Talk.values.asNameMap()[order![Say.talk]]) {
          Talk.lost => [
            (label: tr('What can you do?'), facts: {_run: Do.help.name}),
          ],
          Talk.ask => [all(tr('What can I ask?'))],
          Talk.broke || Talk.overspent || Talk.bored => [
            (label: tr('How much is left?'), facts: {_run: Do.left.name}),
          ],
          Talk.maker => [
            (label: tr('Take me there'), facts: {_place: Spot.about.name}),
          ],
          Talk.upset => [
            (label: tr('Report a bug'), facts: {_place: Spot.bug.name}),
          ],
          _ => const [],
        };
      case Do.unsure:
        return [
          all(
            order![Say.guide] == null
                ? tr('What can I ask?')
                : tr('Take me there'),
          ),
        ];
      case Do.guide:
        final guide = Guide.values.asNameMap()[order![Say.guide]];
        if (guide == null) return [all(tr('Take me there'))];
        return [
          if (guide.run case final run?)
            (
              label: switch (run) {
                'newWallet' => tr('New wallet'),
                'newJar' => tr('New savings goal'),
                _ => tr('New category'),
              },
              facts: {_run: run},
            ),
          if (guide.go case final to?
              when to != Spot.family || family.available)
            (label: tr('Take me there'), facts: {_place: to.name}),
        ];
      case _:
        return const [];
    }
  }

  static const _place = 'place';

  /// Where one of the [tries] leads. Null when it asks for something here.
  Spot? placeOf(Map<String, String> facts) =>
      Spot.values.asNameMap()[facts[_place]];

  /// The records to choose from when it isn't clear which one is meant.
  List<Entry> _choosable(Order order) {
    final named = _items(order);
    return named.length > 1 ? named.take(6).toList() : _mine.take(4).toList();
  }

  // Doing it.

  _Answer _do(Order o) => switch (o.what) {
    Do.undo => _undoLast(o),
    Do.redo => _redoLast(),
    Do.remove => _removeItems(o),
    Do.amount || Do.day || Do.wallet || Do.rename => _correct(o),
    Do.category => _recategory(o),
    Do.fix => _whatIsWrong(o),
    Do.again => _repeat(),
    Do.newCategory => _newCategory(o),
    Do.renameCategory => _renameCategory(o),
    Do.removeCategory => _removeCategory(o),
    Do.setBudget => _setBudget(o),
    Do.newWallet => _newWallet(o),
    Do.newJar => _newJar(o),
    Do.pour => _pour(o),
    Do.left => _left(o),
    Do.afford => _afford(o),
    Do.spent => _spent(o),
    Do.wallets => _wallets(o),
    Do.owed => _owed(o),
    Do.bills => _bills(),
    Do.saved => _saved(o),
    Do.help => _Answer(
      tr(
        'I can do quite a bit! Try these:\n“Undo” or “Delete lunch”\n“Change it to 20”\n“New category Pets”\n“Food budget 600”\n“How much is left for food?”',
      ),
    ),
    Do.earned => _earned(o),
    Do.guide => _Answer(
      Guide.values.asNameMap()[o[Say.guide]]?.answer(inFamily: family.inside) ??
          tr(
            'Everything you can ask is on one page, with the answers. It’s in Settings too, under “Questions and answers”.',
          ),
    ),
    Do.unsure => _Answer(
      o[Say.guide] == null
          ? _politeNo()
          : tr('I don’t know that one yet. It may be in my list of questions.'),
    ),
    Do.hello => _Answer(tr('Hey! What did you spend today?')),
    Do.talk => _Answer(_chat(o)),
    Do.thanks => _Answer(tr('Anytime!')),
    Do.fine => const _Answer('👌'),
    Do.wipe => _Answer(
      tr(
        'I only remove one thing at a time here, to be safe. To erase everything, go to Settings.',
      ),
    ),
    Do.page => _Answer(switch (o[Say.page]) {
      'wallets' => tr('You can do that in Wallets. Just tap the wallet.'),
      'savings' => tr('You can do that in Savings. Just tap the jar.'),
      _ => tr('You can do that in Settings.'),
    }),
  };

  /// The answer to small talk, another one each time.
  String _chat(Order o) {
    final talk = Talk.values.asNameMap()[o[Say.talk]] ?? Talk.here;
    final said = _notes.where((n) => n.order?[Say.talk] == talk.name).length;
    return talk.replies[said % talk.replies.length];
  }

  /// The answer to a question about anything else, never the last one again.
  String _politeNo() {
    final last = _notes
        .where((n) => n.order?.what == Do.unsure)
        .map((n) => offTopic.indexOf(n.reply))
        .where((i) => i >= 0)
        .lastOrNull;
    return offTopic[((last ?? -1) + 1) % offTopic.length];
  }

  /// Takes back the last thing that happened here: a record, or something that
  /// was asked for.
  _Answer _undoLast(Order o) {
    final last = _notes
        .where((n) => n.change != null && _stands(n.change!))
        .lastOrNull;
    final entry = _mine.firstOrNull;
    if (last != null && (entry == null || last.at >= entry.at)) {
      final before = last.order?[Say.before];
      if (last.order?.what == Do.undo &&
          before != null &&
          openNote?.id == last.id) {
        final more = _mine.any((e) => e.at < (int.tryParse(before) ?? 0));
        if (more) {
          return _Answer(
            tr('Do you want it back, or should the one before go too?'),
            want: Want.which,
            order: Order(Do.undo, {Say.before: before}),
          );
        }
      }
      return _takeBackNote(last);
    }
    if (entry == null) {
      return _Answer(tr('There is nothing to undo yet.'));
    }
    final items = _together(_mine);
    if (entry.day != today &&
        dayKey(DateTime.fromMillisecondsSinceEpoch(entry.at)) != today) {
      return _Answer(
        tr('The last one is {item}, from {day}. Remove it?', {
          'item': _called(entry),
          'day': dayName(entry.day, now),
        }),
        want: Want.sure,
        order: Order(Do.remove, {Say.items: items.map((e) => e.id).join(',')}),
      );
    }
    return _remove(items, Do.undo);
  }

  _Answer _takeBackNote(Note last) {
    _revert(last.change!);
    final before = last.order?[Say.before];
    if (_brings(last)) {
      return _Answer(
        tr('Okay, it’s back like it never left!'),
        order: Order(Do.redo, {Say.before: ?before}),
      );
    }
    if (last.order?.what == Do.redo) {
      return before != null
          ? _Answer(
              tr('Done, it’s gone again.'),
              order: Order(Do.undo, {Say.before: before}),
            )
          : _Answer(
              last.order?[Say.skip] != null
                  ? tr('Okay, I put that change back in.')
                  : tr('Done, that’s back the way it was.'),
              order: Order(Do.redo, {
                if (last.order?[Say.skip] == null) Say.skip: '1',
              }),
            );
    }
    return _Answer(
      tr('Done, that’s back the way it was.'),
      order: const Order(Do.redo, {Say.skip: '1'}),
    );
  }

  _Answer _redoLast() {
    // Right after a change was undone, it is about that change.
    if (openNote case final note?
        when note.order?.what == Do.redo &&
            note.order?[Say.skip] != null &&
            canTakeBack(note)) {
      return _takeBackNote(note);
    }
    final last = _notes
        .where((n) => n.change != null && _brings(n) && _stands(n.change!))
        .lastOrNull;
    return last == null
        ? _Answer(tr('There is nothing to bring back.'))
        : _takeBackNote(last);
  }

  _Answer _removeItems(Order o) {
    final items = _items(o);
    if (items.isEmpty) {
      final name = o[Say.unknown];
      if (_mine.isEmpty) {
        return _Answer(tr('There is nothing to undo yet.'));
      }
      return _Answer(
        name == null
            ? tr('Which one do you mean?')
            : tr('I can’t find “{text}”. Is it one of these?', {'text': name}),
        want: Want.item,
      );
    }
    if (items.length > 1 && o[Say.sure] == null) {
      return _Answer(tr('Which one do you mean?'), want: Want.item);
    }
    return _remove(items, Do.remove);
  }

  _Answer _remove(List<Entry> items, Do what) {
    final first = items.first;
    final before = items.map((e) => e.at).reduce(min);
    final names = items.reversed
        .map(_called)
        .reduce((a, b) => tr('{a} and {b}', {'a': a, 'b': b}));
    final old = first.day == today ? '' : ' (${dayName(first.day, now)})';
    for (final e in items) {
      _takeOut(e);
    }
    final said = tr('Done, I removed {item}.', {'item': '$names$old'});
    final budget = book.budget(first.budget);
    final after =
        items.length == 1 &&
            budget != null &&
            budget.monthly > 0 &&
            first.day.startsWith(month)
        ? ' ${_standing(budget)}'
        : '';
    return _Answer('$said$after', order: Order(what, {Say.before: '$before'}));
  }

  void _takeOut(Entry e) {
    final bill = book.bills.where((b) => b.id == e.bill).firstOrNull;
    if (shared && !book.entries.any((o) => o.id == e.id)) {
      // My own record, while the family's are on screen.
      restoreItems(
        put: const [],
        remove: [
          ...personal.entries.where(
            (o) => o.id == e.id || _opens(e) && o.debt == e.debt,
          ),
          if (_opens(e)) ...personal.debts.where((d) => d.id == e.debt),
        ],
        putFamily: const [],
        removeFamily: const [],
      );
      return;
    }
    removeEntry(e);
    // A bill that was only written down by mistake.
    if (bill != null &&
        e.day == today &&
        !book.entries.any((o) => o.bill == bill.id)) {
      forgetBill(bill);
    }
  }

  static bool _opens(Entry e) => e.kind == Kind.lend || e.kind == Kind.borrow;

  /// How much of [budget] there is, as a sentence.
  String _standing(Budget budget) {
    final left = book.left(budget, month);
    final values = {'name': budget.name, 'money': rm(left.abs())};
    return left < 0
        ? tr('{name} is {money} over this month.', values)
        : tr('{name} has {money} left this month.', values);
  }

  _Answer _correct(Order o) {
    if (_mine.isEmpty) {
      return _Answer(tr('There is nothing to change yet.'));
    }
    final named = _items(o);
    // "Both yesterday"
    if (named.length > 1 && o.what == Do.day && o[Say.sure] != null) {
      final day = o[Say.day]!;
      for (final e in named) {
        spend(
          sen: e.sen,
          name: e.label,
          budget: e.budget!,
          wallet: (shared ? walletSide(e)?.wallet : e.wallet) ?? '',
          day: day,
          edit: e,
        );
      }
      return _Answer(
        tr('Moved! All {count} are under {day} now.', {
          'count': '${named.length}',
          'day': dayName(day, now),
        }),
      );
    }
    if (named.length > 1) {
      return _Answer(tr('Which one do you mean?'), want: Want.item);
    }
    final e = named.firstOrNull ?? _mine.first;
    final order = o.plus({Say.items: e.id});
    final values = {'item': '“${nameOf(e)}”'};
    final own = _isOwn(e) && e.kind != Kind.spend;
    final wallet = shared ? walletSide(e)?.wallet : e.wallet;
    void spendAs({
      int? sen,
      String? name,
      String? budget,
      String? day,
      String? from,
    }) => spend(
      sen: sen ?? e.sen,
      name: name ?? e.label,
      budget: budget ?? e.budget!,
      wallet: from ?? wallet ?? '',
      day: day,
      edit: e,
    );
    final no = _Answer(
      tr('I can’t change that on {item} from here. Tap it to edit it.', values),
    );
    if (e.kind != Kind.spend && !own) return no;

    switch (o.what) {
      case Do.amount:
        final sen = o.sen;
        if (sen == null) {
          return _Answer(
            tr('What should {item} be? Just send the amount.', values),
            want: Want.sen,
            order: order,
          );
        }
        if (sen == 0) return no;
        if (e.kind == Kind.spend) {
          spendAs(sen: sen);
          final budget = book.budget(e.budget);
          return _Answer(
            '${tr('Fixed! {item} is {money} now.', {...values, 'money': rm(sen)})}'
            '${budget != null && budget.monthly > 0 && e.day.startsWith(month) ? ' ${_standing(budget)}' : ''}',
            order: order,
          );
        }
        final debt = personal.debts.where((d) => d.id == e.debt).firstOrNull;
        final fine = switch (e.kind) {
          Kind.income => true,
          Kind.lend || Kind.borrow => sen >= e.sen - personal.owed(debt!),
          Kind.paidBack || Kind.payBack => sen <= e.sen + personal.owed(debt!),
          Kind.move => true,
          _ => false,
        };
        if (!fine) return no;
        if (e.kind == Kind.move) {
          move(sen, from: e.wallet, to: e.to!, edit: e);
        } else {
          correct(e, sen: sen);
        }
        return _Answer(
          tr('Fixed! {item} is {money} now.', {...values, 'money': rm(sen)}),
          order: order,
        );
      case Do.day:
        final day = o[Say.day];
        if (day == null) {
          return _Answer(
            tr('Which day was {item}? Like “yesterday” or “23 Dec”.', values),
            want: Want.day,
            order: order,
          );
        }
        e.kind == Kind.spend ? spendAs(day: day) : correct(e, day: day);
        return _Answer(
          tr('Moved! {item} is under {day} now.', {
            ...values,
            'day': dayName(day, now),
          }),
          order: order,
        );
      case Do.wallet:
        final to = personal.wallet(o[Say.wallet]);
        if (to == null) {
          return _Answer(
            tr('Which wallet was it?'),
            want: Want.wallet,
            order: order,
          );
        }
        // A family record from a lost phone has no wallet here.
        if (wallet == null || e.kind.ofFamily) return no;
        if (e.kind == Kind.move) return no;
        if (e.kind == Kind.spend) {
          spendAs(from: to.id);
        } else {
          correct(e, wallet: to.id);
        }
        return _Answer(
          tr(
            e.kind.sign > 0
                ? 'Got it, {item} went into {name}.'
                : 'Got it, {item} came from {name}.',
            {...values, 'name': to.name},
          ),
          order: order,
        );
      case _:
        final name = o[Say.name];
        if (name == null) {
          return _Answer(
            tr('What should I call it?'),
            want: Want.name,
            order: order,
          );
        }
        if (e.kind == Kind.spend) {
          final budget = book.budget(o[Say.budget]);
          spendAs(name: name, budget: budget?.id);
          if (budget != null && budget.id != e.budget) {
            return _Answer(
              tr('“{item}” is in {name} now.', {
                'item': name,
                'name': budget.name,
              }),
              order: order,
            );
          }
        } else if (e.kind == Kind.income) {
          correct(e, label: name);
        } else {
          return no;
        }
        return _Answer(
          tr('Okay, it’s “{name}” now.', {'name': name}),
          order: order,
        );
    }
  }

  _Answer _recategory(Order o) {
    final e = _items(o).firstOrNull ?? mySpends.firstOrNull;
    if (e == null || e.kind != Kind.spend || !canChange(e)) {
      return _Answer(tr('There is nothing to change yet.'));
    }
    final values = {'item': nameOf(e)};
    final budget = book.budget(o[Say.budget]);
    if (budget == null) {
      return _Answer(
        tr('Oops, my bad! Where should “{item}” go?', values),
        want: Want.budget,
        order: o.plus({Say.items: e.id}),
      );
    }
    spend(
      sen: e.sen,
      name: e.label,
      budget: budget.id,
      wallet: (shared ? walletSide(e)?.wallet : e.wallet) ?? '',
      edit: e,
    );
    return _Answer(
      tr('“{item}” is in {name} now.', {...values, 'name': budget.name}),
      order: o,
    );
  }

  _Answer _whatIsWrong(Order o) {
    final named = _items(o);
    if (named.length > 1) {
      return _Answer(tr('Which one do you mean?'), want: Want.item);
    }
    final e = named.firstOrNull ?? _mine.first;
    return _Answer(
      tr('Sure! What should I change about {item}?', {'item': _called(e)}),
      want: Want.part,
      order: Order(Do.fix, {Say.items: e.id}),
    );
  }

  _Answer _repeat() {
    final e = mySpends.firstOrNull;
    if (e == null) return _Answer(tr('There is nothing to repeat yet.'));
    spend(
      sen: e.sen,
      name: e.label,
      budget: e.budget!,
      wallet:
          personal.wallet(shared ? walletSide(e)?.wallet : e.wallet)?.id ??
          personal.ownWallets.first.id,
    );
    final budget = book.budget(e.budget);
    return _Answer(
      '${tr('One more {item} coming up!', {'item': _called(e)})}'
      '${budget != null && budget.monthly > 0 ? ' ${_standing(budget)}' : ''}',
    );
  }

  _Answer _newCategory(Order o) {
    if (o[Say.skip] != null) {
      return _Answer(
        tr('Okay! You can set it any time, like “{name} budget 200”.', {
          'name': o[Say.name]!,
        }),
      );
    }
    final name = o[Say.name];
    if (name == null) {
      return _Answer(
        tr('Sure! What should I call the new category?'),
        want: Want.name,
      );
    }
    final there = namedLike(name);
    if (there == null && o[Say.offer] != null && o[Say.sure] == null) {
      return _Answer(
        tr('Want me to add a “{text}” category?', {'text': name}),
        want: Want.make,
      );
    }
    if (there != null) {
      if (o.sen case final sen?) {
        return _setBudget(
          Order(Do.setBudget, {Say.budget: there.id, Say.sen: '$sen'}),
        );
      }
      return _Answer(tr('You already have {name}.', {'name': there.name}));
    }
    final id = addBudget(name, sen: o.sen ?? 0).id;
    return o.sen != null
        ? _Answer(
            tr('Added “{name}” with {money} each month!', {
              'name': name,
              'money': rm(o.sen!),
            }),
          )
        : _Answer(
            tr(
              'Added “{name}”! How much for it each month? Just send the amount.',
              {'name': name},
            ),
            want: Want.monthly,
            order: Order(Do.setBudget, {Say.budget: id, Say.name: name}),
          );
  }

  /// The category with this name in any language.
  Budget? namedLike(String name) {
    final like = name.trim().toLowerCase();
    return book.budgets
        .where((b) => b.names.any((n) => n.trim().toLowerCase() == like))
        .firstOrNull;
  }

  _Answer _renameCategory(Order o) {
    final budget = book.budget(o[Say.budget]);
    final name = o[Say.name];
    if (budget == null && o[Say.unknown] != null) {
      return _unknown(o[Say.unknown]!);
    }
    if (budget == null || name == null || name.isEmpty) {
      return _Answer(tr('You can do that in Settings.'));
    }
    if (namedLike(name) case final there? when there.id != budget.id) {
      return _Answer(tr('You already have {name}.', {'name': there.name}));
    }
    final old = budget.name;
    saveBudget(budget, name: name, sen: budget.monthly);
    return _Answer(
      tr('Done, {old} is called “{name}” now.', {'old': old, 'name': name}),
    );
  }

  _Answer _removeCategory(Order o) {
    final budget = book.budget(o[Say.budget]);
    if (budget == null) {
      final name = o[Say.unknown];
      return _Answer(
        name == null
            ? tr('Which category do you want to remove?')
            : tr('I don’t have a “{text}” category. Which one do you mean?', {
                'text': name,
              }),
        want: Want.budget,
      );
    }
    final values = {'name': budget.name};
    final used = countIn(budget) > 0;
    keepPlan();
    removeBudget(budget);
    return _Answer(
      used
          ? tr(
              'Done, {name} is gone. What you spent there stays in your history.',
              values,
            )
          : tr('Done, {name} is gone.', values),
      order: Order(Do.remove),
    );
  }

  _Answer _setBudget(Order o) {
    if (o[Say.skip] != null) {
      return _Answer(
        tr('Okay! You can set it any time, like “{name} budget 200”.', {
          'name': book.budget(o[Say.budget])?.name ?? '',
        }),
      );
    }
    final budget = book.budget(o[Say.budget]);
    if (budget == null) {
      final name = o[Say.unknown];
      // With nothing it could be a slip of, it is a new one.
      if (name != null &&
          o.sen != null &&
          o[Say.more] == null &&
          (book.budgets.isEmpty || usualFor(name) != null)) {
        return _newCategory(
          Order(Do.newCategory, {Say.name: titled(name), Say.sen: '${o.sen}'}),
        );
      }
      return _Answer(
        name == null
            ? tr('Which category is it for?')
            : tr('I don’t have a “{text}” category. Which one do you mean?', {
                'text': name,
              }),
        want: Want.budget,
      );
    }
    if (o.sen == null) {
      return _Answer(
        tr('How much for {name} each month? Just send the amount.', {
          'name': budget.name,
        }),
        want: Want.sen,
      );
    }
    final sen = o[Say.more] == null
        ? o.sen!
        : min(maxSen, max(0, budget.monthly + o.sen!));
    saveBudget(budget, name: budget.name, sen: sen);
    if (sen == 0) {
      return _Answer(
        tr('Okay, {name} has no monthly budget now.', {'name': budget.name}),
      );
    }
    final now = book.budget(budget.id)!;
    return _Answer(
      '${tr('Done! {name} is {money} each month now.', {'name': now.name, 'money': rm(sen)})}'
      '${book.spent(now.id, month) == 0 ? '' : ' ${_standing(now)}'}',
    );
  }

  _Answer _newWallet(Order o) {
    final name = o[Say.name];
    if (name == null) {
      return _Answer(
        tr('Sure! What’s the new wallet called?'),
        want: Want.name,
      );
    }
    if (o[Say.skip] == null &&
        wallets.any(
          (w) => w.names.any((n) => n.toLowerCase() == name.toLowerCase()),
        )) {
      return _Answer(tr('You already have {name}.', {'name': name}));
    }
    final later = soundsLater(name);
    if (o.sen == null && o[Say.skip] == null) {
      return _Answer(
        later
            ? tr('How much do you owe on {name} now? Just send the amount.', {
                'name': name,
              })
            : tr('How much is in {name} now? Just send the amount.', {
                'name': name,
              }),
        want: Want.monthly,
      );
    }
    final sen = o.sen ?? 0;
    saveWallet(name, opening: later ? -sen : sen, later: later);
    return _Answer(tr('Added {name} to your wallets!', {'name': name}));
  }

  _Answer _newJar(Order o) {
    final name = o[Say.name];
    if (name == null) {
      return _Answer(
        tr('Ooh, nice! What are you saving for?'),
        want: Want.name,
      );
    }
    final there = book.openJars
        .where((j) => j.name.toLowerCase() == name.toLowerCase())
        .firstOrNull;
    if (there != null) {
      return _Answer(tr('You already have {name}.', {'name': there.name}));
    }
    final sen = o.sen;
    if (sen == null || sen == 0) {
      return _Answer(
        tr('How much do you need for {name}? Just send the amount.', {
          'name': name,
        }),
        want: Want.sen,
      );
    }
    saveJar(name, sen);
    return _Answer(
      tr(
        '{name} is ready, {money} to go! Write “Save 50 for {name}” to fill it.',
        {'name': name, 'money': rm(sen)},
      ),
    );
  }

  _Answer _pour(Order o) {
    final sen = o.sen!;
    final open = book.openJars.toList();
    final jar =
        open.where((j) => j.id == o[Say.jar]).firstOrNull ??
        (open.length == 1 && o[Say.unknown] == null ? open.single : null);
    if (jar == null) {
      final name = o[Say.unknown];
      if (o[Say.out] != null) {
        return open.isEmpty
            ? _Answer(tr('No savings yet. Try “New goal Holiday 2000”.'))
            : _Answer(tr('Which jar is it for?'), want: Want.jar);
      }
      if (o[Say.sure] != null || open.isEmpty && name == null) {
        return _newJar(
          Order(Do.newJar, {Say.name: ?name}),
        ).asking(Order(Do.newJar, {Say.name: ?name}));
      }
      return name == null
          ? _Answer(tr('Which jar is it for?'), want: Want.jar)
          : _Answer(
              tr('I don’t have a jar for “{text}” yet. Want me to make one?', {
                'text': name,
              }),
              want: Want.make,
            );
    }
    final own = personal.ownWallets;
    final wallet =
        (own.where((w) => w.id == settings['wallet']).firstOrNull ?? own.first)
            .id;
    final out = o[Say.out] != null;
    if (sen == 0) return _Answer(tr('There is nothing to change yet.'));
    if (out && book.saved(jar) < sen) {
      return _Answer(
        tr('{name} only has {money} in it.', {
          'name': jar.name,
          'money': rm(book.saved(jar)),
        }),
      );
    }
    out ? takeOut(jar, sen, wallet) : pour(jar, sen, wallet);
    final left = jar.target - book.saved(jar);
    final values = {
      'name': jar.name,
      'money': rm(sen),
      'left': rm(max(0, left)),
      'saved': rm(book.saved(jar)),
    };
    return _Answer(
      out
          ? tr(
              'Okay, took {money} out of {name}. {saved} still in there.',
              values,
            )
          : left <= 0
          ? tr('Woohoo, {name} is full! You saved {saved}!', values)
          : tr('Nice! {money} into {name}. {left} to go.', values),
    );
  }

  // Questions.

  /// The question about [name] when it is no category.
  _Answer _unknown(String name) => _Answer(
    tr('I don’t have a “{text}” category. Which one do you mean?', {
      'text': name,
    }),
    want: Want.budget,
  );

  String get _toGo => switch (daysLeft(now)) {
    0 => tr('and today is the last day'),
    1 => tr('with 1 day to go'),
    final n => tr('with {count} days to go', {'count': n}),
  };

  /// "Am I over budget?"
  _Answer _over() {
    final over = [
      for (final b in book.planned)
        if (book.left(b, month) < 0) b,
    ]..sort((a, b) => book.left(a, month).compareTo(book.left(b, month)));
    final left = book.leftTotal(month);
    return _Answer(
      over.isNotEmpty
          ? over.take(4).map(_standing).join('\n')
          : left < 0
          ? tr('You’re {money} over your budgets this month.', {
              'money': rm(-left),
            })
          : tr('No, nothing is over. You have {money} left, {days}.', {
              'money': rm(left),
              'days': _toGo,
            }),
    );
  }

  /// "How much can I spend a day?"
  _Answer _daily() {
    final left = book.leftTotal(month);
    final days = daysLeft(now) + 1;
    return _Answer(
      tr(
        'That’s about {money} a day until the month ends. You have {left} left in all.',
        {'money': rm(left ~/ days ~/ 100 * 100), 'left': rm(left)},
      ),
    );
  }

  _Answer _left(Order o) {
    if (book.planned.isNotEmpty) {
      if (o[Say.over] != null) return _over();
      if (o[Say.daily] != null && book.leftTotal(month) > 0) return _daily();
    }
    final budget =
        book.budget(o[Say.budget]) ??
        (o[Say.unknown] == null
            ? null
            : book.budget(parseBudget(o[Say.unknown]!, book.budgets)));
    if (budget == null && o[Say.unknown] != null) {
      return _unknown(o[Say.unknown]!);
    }
    if (budget != null) {
      final spent = rm(book.spent(budget.id, month));
      if (budget.monthly == 0) {
        return _Answer(
          tr(
            'No monthly budget for {name} yet. You’ve spent {money} on it this month. Send an amount to set one.',
            {'name': budget.name, 'money': spent},
          ),
          want: Want.monthly,
          order: Order(Do.setBudget, {Say.budget: budget.id}),
        );
      }
      final left = book.left(budget, month);
      return _Answer(
        left < 0
            ? tr('{name} is {money} over this month.', {
                'name': budget.name,
                'money': rm(-left),
              })
            : tr('{name} has {money} left of {plan}, {days}.', {
                'name': budget.name,
                'money': rm(left),
                'plan': rm(budget.monthly),
                'days': _toGo,
              }),
      );
    }
    if (book.planned.isEmpty) {
      return _Answer(
        tr('You have no budgets yet, so I can’t tell. Try “Food budget 600”.'),
      );
    }
    final left = book.leftTotal(month);
    // The one to look out for.
    final low = book.planned.where((b) => b.id != billsBudget).toList()
      ..sort(
        (a, b) => (book.left(a, month) / a.monthly).compareTo(
          book.left(b, month) / b.monthly,
        ),
      );
    final warn =
        low.isNotEmpty && book.left(low.first, month) * 5 <= low.first.monthly
        ? ' ${_standing(low.first)}'
        : '';
    return _Answer(
      left < 0
          ? '${tr('You’re {money} over your budgets this month.', {'money': rm(-left)})}$warn'
          : '${tr('You have {money} left, {days}.', {'money': rm(left), 'days': _toGo})}$warn',
    );
  }

  _Answer _afford(Order o) {
    final budget = book.budget(o[Say.budget]);
    final sen = o.sen!;
    if (budget == null) {
      return _Answer(
        tr('Which category would it come from?'),
        want: Want.budget,
      );
    }
    if (budget.monthly == 0) {
      return _left(o).asking(Order(Do.setBudget, {Say.budget: budget.id}));
    }
    final after = book.left(budget, month) - sen;
    final values = {'name': budget.name, 'money': rm(after.abs())};
    return _Answer(
      after < 0
          ? tr('Hmm, that would put {name} over by {money}.', values)
          : tr('Yes! {name} would still have {money} left.', values),
    );
  }

  /// What the days from [from] to [until] are called.
  String _when(String from, String until) => from == until
      ? dayName(from, now)
      : from == '$month-01' && until == today
      ? tr('This month')
      : from.endsWith('-01') &&
            until.substring(0, 7) == from.substring(0, 7) &&
            parseDay(until).add(const Duration(days: 1, hours: 2)).day == 1
      ? tr(months[parseDay(from).month - 1])
      : '${dayName(from, now)} – ${dayName(until, now)}';

  /// Money that came in. It is the person's own, also when a family is open.
  _Answer _earned(Order o) {
    final from = o[Say.from]!, until = o[Say.until]!;
    final came = [
      for (final e in personal.entries)
        if (e.kind == Kind.income &&
            e.day.compareTo(from) >= 0 &&
            e.day.compareTo(until) <= 0)
          e,
    ]..sort((a, b) => b.sen.compareTo(a.sen));
    final when = _when(from, until);
    if (came.isEmpty) {
      return _Answer(
        tr('{when}: no money in yet. Got some? Type “Salary 5000”.', {
          'when': when,
        }),
      );
    }
    final more = came.length - 4;
    return _Answer(
      [
        tr('{when}: {money} came in.', {
          'when': when,
          'money': rm(came.fold(0, (sum, e) => sum + e.sen)),
        }),
        for (final e in came.take(4)) '${nameOf(e)} ${amount(e.sen)}',
        if (more > 0) tr('and {count} more', {'count': more}),
      ].join('\n'),
    );
  }

  _Answer _spent(Order o) {
    if (o[Say.most] == Say.before) {
      final last = _mine.where((e) => e.kind == Kind.spend).firstOrNull;
      return _Answer(
        last == null
            ? tr('Nothing written down yet.')
            : tr('The last one is {item}, {day}.', {
                'item': _called(last),
                'day': dayName(last.day, now).toLowerCase(),
              }),
      );
    }
    final from = o[Say.from]!, until = o[Say.until]!;
    var budget = book.budget(o[Say.budget]);
    final when = _when(from, until);
    var spends = [
      for (final e in book.entries)
        if (e.kind == Kind.spend &&
            e.day.compareTo(from) >= 0 &&
            e.day.compareTo(until) <= 0)
          e,
    ];
    var about = budget?.name;
    if (o[Say.unknown] case final word? when budget == null) {
      // "How much on grab?" goes by the names of the spends first.
      final like = word.toLowerCase();
      final named = spends
          .where((e) => ' ${e.label.toLowerCase()} '.contains(' $like '))
          .toList();
      if (named.isNotEmpty) {
        spends = named;
        about = '“$word”';
      } else {
        budget = book.budget(parseBudget(word, book.budgets));
        if (budget == null) return _unknown(word);
        about = budget.name;
      }
    }
    if (budget != null) {
      spends = spends.where((e) => e.budget == budget!.id).toList();
    }
    if (spends.isEmpty) {
      // Grab is only one of the things in Transport.
      if (o[Say.unknown] case final word? when o[Say.budget] == null) {
        about = '“$word”';
      }
      return _Answer(
        about == null
            ? tr('{when}: nothing spent.', {'when': when})
            : tr('{when}: nothing spent on {name}.', {
                'when': when,
                'name': about,
              }),
      );
    }
    if (o[Say.most] == Say.budget && about == null) {
      final sums = <String?, int>{};
      for (final e in spends) {
        sums[e.budget] = (sums[e.budget] ?? 0) + e.sen;
      }
      final top = sums.entries.reduce((a, b) => b.value > a.value ? b : a);
      return _Answer(
        tr('{when}: most went to {name}, {money}.', {
          'when': when,
          'name': book.budget(top.key)?.name ?? '',
          'money': rm(top.value),
        }),
      );
    }
    if (o[Say.most] != null) {
      final top = spends.reduce((a, b) => b.sen > a.sen ? b : a);
      final values = {
        'when': when,
        'item': _called(top),
        'day': dayName(top.day, now),
      };
      return _Answer(
        from == until
            ? tr('{when}: the biggest one is {item}.', values)
            : tr('{when}: the biggest one is {item}, {day}.', values),
      );
    }
    final values = {
      'when': when,
      'money': rm(spends.fold(0, (sum, e) => sum + e.sen)),
      'name': about ?? '',
    };
    final total = about == null
        ? tr('{when}: {money} spent.', values)
        : tr('{when}: {money} spent on {name}.', values);
    // A few by name, or else the categories that took the most.
    final List<(String, int)> parts;
    if (spends.length <= 4 || about != null) {
      parts = [for (final e in spends) (e.label, e.sen)];
    } else {
      final sums = <String, int>{};
      for (final e in spends) {
        final name = book.budget(e.budget)?.name ?? '';
        sums[name] = (sums[name] ?? 0) + e.sen;
      }
      parts = [for (final MapEntry(:key, :value) in sums.entries) (key, value)];
    }
    parts.sort((a, b) => b.$2.compareTo(a.$2));
    if (parts.length == 1 && parts.single.$1 == about) return _Answer(total);
    final more = parts.length - 4;
    return _Answer(
      [
        total,
        for (final (name, sen) in parts.take(4)) '$name ${amount(sen)}',
        if (more > 0) tr('and {count} more', {'count': more}),
      ].join('\n'),
    );
  }

  _Answer _wallets(Order o) {
    if (o[Say.unknown] case final name?) {
      return _Answer(
        tr(
          'You don’t have a wallet for “{text}” yet. Type “New wallet {text}” to add it.',
          {'text': name.length < 5 ? name.toUpperCase() : titled(name)},
        ),
      );
    }
    final one = personal.wallet(o[Say.wallet]);
    if (hidden) {
      return _Answer(
        tr('Your wallet amounts are hidden. Tap the eye in Wallets first.'),
      );
    }
    String line(Wallet w) => w.later
        ? tr('You owe {name} {money} now.', {
            'name': w.name,
            'money': rm(personal.owedOn(w)),
          })
        : tr('{name} has {money}.', {
            'name': w.name,
            'money': rm(personal.balance(w.id)),
          });
    return _Answer(
      one != null
          ? line(one)
          : [
              tr('{money} in all your wallets.', {
                'money': rm(personal.allWallets),
              }),
              if (personal.wallets.length > 1)
                for (final w in personal.wallets.take(8)) line(w),
            ].join('\n'),
      wallets: true,
    );
  }

  _Answer _owed(Order o) {
    final person = o[Say.person];
    final both = o[Say.mine] == Say.sure;
    String line(Debt d) => d.owedToMe
        ? tr('{who} owes you {money}.', {
            'who': d.person,
            'money': rm(personal.owed(d)),
          })
        : tr('You owe {who} {money}.', {
            'who': d.person,
            'money': rm(personal.owed(d)),
          });
    final debts = [
      for (final d in personal.openDebts)
        if (person != null
            ? d.person.toLowerCase() == person.toLowerCase()
            : both || d.owedToMe == (o[Say.mine] == null))
          d,
    ];
    final later = [
      if (person == null && o[Say.mine] != null && !hidden)
        for (final w in personal.wallets)
          if (personal.owedOn(w) > 0)
            tr('You owe {who} {money}.', {
              'who': w.name,
              'money': rm(personal.owedOn(w)),
            }),
    ];
    if (debts.isEmpty && later.isEmpty) {
      return _Answer(
        person != null
            ? tr('Nothing open with {who}.', {'who': person})
            : both
            ? '${tr('Nobody owes you anything.')} ${tr('You don’t owe anyone.')}'
            : o[Say.mine] == null
            ? tr('Nobody owes you anything.')
            : tr('You don’t owe anyone.'),
      );
    }
    return _Answer(
      [...debts.take(8).map(line), ...later].join('\n'),
      wallets: later.isNotEmpty,
    );
  }

  _Answer _bills() {
    final open = [
      for (final b in book.keepsBills ? book.bills : const <Bill>[])
        if (!book.billPaid(b, month))
          if (book
                  .spends(lastMonthOf(now))
                  .where((e) => e.bill == b.id)
                  .lastOrNull
              case final last?)
            (b.name, last.sen),
    ];
    return _Answer(
      open.isEmpty
          ? tr('No bills left to pay this month, as far as I know.')
          : [
              tr('Still to pay, going by last month:'),
              for (final (name, sen) in open.take(8)) '$name ${amount(sen)}',
            ].join('\n'),
    );
  }

  static String lastMonthOf(DateTime now) =>
      Book.monthOf(DateTime(now.year, now.month - 1));

  _Answer _saved(Order o) {
    final jars = [
      for (final j in book.openJars)
        if (o[Say.jar] == null || j.id == o[Say.jar]) j,
    ];
    return _Answer(
      jars.isEmpty
          ? tr('No savings yet. Try “New goal Holiday 2000”.')
          : [
              for (final j in jars.take(8))
                o[Say.jar] != null && book.saved(j) < j.target
                    ? tr('{name}: {saved} of {money}, so {rest} to go.', {
                        'name': j.name,
                        'saved': rm(book.saved(j)),
                        'money': rm(j.target),
                        'rest': rm(j.target - book.saved(j)),
                      })
                    : tr('{name}: {saved} of {money}.', {
                        'name': j.name,
                        'saved': rm(book.saved(j)),
                        'money': rm(j.target),
                      }),
            ].join('\n'),
    );
  }
}

extension on _Answer {
  _Answer asking(Order order) =>
      _Answer(text, want: want, order: order, wallets: wallets);
}
