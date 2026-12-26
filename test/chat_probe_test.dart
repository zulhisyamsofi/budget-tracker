// Test harness: sends messages from chat-test/input.json to Chat, on this
// computer only, and writes what happened to chat-test/output.json.
import 'dart:convert';
import 'dart:io';

import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/orders.dart';
import 'package:budget_tracker/data/replies.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('probe', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final input = jsonDecode(File('chat-test/input.json').readAsStringSync());
    final out = <Object>[];
    for (final talk in input as List) {
      var now = DateTime(2026, 12, 23, 14); // A Wednesday.
      language = talk['language'] == 'ms' ? Language.ms : Language.en;
      final c = Controller(
        Store(NativeDatabase.memory()),
        clock: () => now = now.add(const Duration(milliseconds: 1)),
      );
      await c.load();
      c.setUp([(name: 'Maybank', sen: 100000), (name: 'Cash', sen: 5000)]);
      c.saveBudgets({'eating': 60000, 'transport': 20000, 'groceries': 40000});
      final turns = <Object>[];
      for (final text in talk['messages'] as List) {
        now = now.add(const Duration(seconds: 5));
        String show(Entry e) =>
            '${e.kind.name}: ${c.nameOf(e)} RM ${e.sen / 100} '
            '[${c.book.budget(e.budget)?.name ?? '-'}] ${e.day}';
        List<String> all() => [
          for (final e in c.book.entries) show(e),
          for (final b in c.book.budgets)
            'budget: ${b.name} RM ${b.monthly / 100} a month',
          for (final w in c.wallets) 'wallet: ${w.name}',
          for (final j in c.personal.jars) 'savings jar: ${j.name}',
        ];
        final before = all();
        final notes = {for (final n in c.notes) n.id};
        c.say(text as String);
        final after = all();
        final note = c.notes.where((n) => !notes.contains(n.id)).lastOrNull;
        final saved = [...after];
        for (final e in before) {
          saved.remove(e);
        }
        final gone = [...before];
        for (final e in after) {
          gone.remove(e);
        }
        final waiting = c.waiting.lastOrNull;
        String asked() {
          final own = c.readWaitingOwn(waiting!);
          if (waiting.fixes) return 'asks which category it should be';
          if (own != null) return 'asks (money): ${own.ask?.name}';
          final read = c.readWaiting(waiting);
          return read.missing == Missing.amount && read.talk
              ? notUnderstood
              : 'asks for: ${read.missing?.name}';
        }

        final spend = c.book.entries.lastOrNull;
        turns.add({
          'message': text,
          'reply': note != null && note.reply.isNotEmpty
              ? note.reply
              : waiting != null
              ? asked()
              : saved.isNotEmpty && spend!.budget != null
              ? replyTo(c.book, c.book.budget(spend.budget)!, spend).text
              : saved.isNotEmpty
              ? '(saved, shown as a money record)'
              : '(no reply)',
          if (saved.isNotEmpty) 'saved_or_changed': saved,
          if (gone.isNotEmpty) 'removed_or_changed_from': gone,
          if (c.waiting.isNotEmpty)
            'still_waiting_on': [for (final w in c.waiting) w.text],
        });
      }
      out.add({'id': talk['id'], 'turns': turns});
    }
    File(
      'chat-test/output.json',
    ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(out));
  });
}
