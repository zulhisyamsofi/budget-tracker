import 'package:budget_tracker/data/chat.dart';
import 'package:budget_tracker/data/controller.dart';
import 'package:budget_tracker/data/guide.dart';
import 'package:budget_tracker/data/language.dart';
import 'package:budget_tracker/data/models.dart';
import 'package:budget_tracker/data/order_parser.dart';
import 'package:budget_tracker/data/orders.dart';
import 'package:budget_tracker/data/store.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'usual.dart';

/// Questions about the app, the way people may type them. A new answer needs
/// a few here.
const questions = {
  Guide.addCategory: [
    'How do I add more categories?',
    'how to add category',
    'how do i create my own category',
    'Can I make a new category?',
    'where do I add categories',
    'how many categories can I have?',
    'where can I see all my categories',
    'macam mana nak tambah kategori?',
    'camne nak buat kategori baru',
    'boleh tambah kategori sendiri tak?',
  ],
  Guide.removeCategory: [
    'how do I delete a category?',
    'macam mana nak buang kategori',
  ],
  Guide.renameCategory: [
    'how do I rename a category?',
    'can I change the category name',
  ],
  Guide.moveCategory: [
    'how do I change the category of a spend?',
    'why is the category wrong',
    'it picked the wrong category, how do I change the category?',
  ],
  Guide.editCategories: [
    'how do I edit my categories?',
    'where do I change categories',
  ],
  Guide.editSpend: [
    'How do I edit my spendings?',
    'how to edit spending',
    'How can I change an expense?',
    'can I edit a transaction',
    'how do I fix a mistake',
    'how do i change the amount?',
    'how to change the date of a spend',
    'I made a mistake, how do I fix it?',
    'what if I typed something wrong?',
    'can i edit past spendings',
    'macam mana nak edit spending',
    'macam mana nak ubah rekod',
  ],
  Guide.deleteSpend: [
    'how do I delete a spend?',
    'how to remove an expense',
    'how do I undo?',
    'can I delete a message',
    'macam mana nak padam rekod',
    'how can I delete lunch',
  ],
  Guide.erase: [
    'how do I delete everything?',
    'how do I delete all my data',
    'can I reset the app',
    'macam mana nak padam semua',
  ],
  Guide.history: [
    'How can I see my past spendings?',
    'Where is the history screen?',
    "where's my history",
    'where can I see old expenses',
    'how do I see all my spendings',
    'how do I view previous months',
    'can I search my spends',
    'how do I find an old transaction',
    'past spendings',
    'show my past expenses',
    'history',
    'show history',
    'mana sejarah?',
    'macam mana nak tengok belanja lama',
  ],
  Guide.family: [
    'How do I set up a family?',
    'how do i create a family',
    'how to share with my wife',
    'can I share with my wife?',
    'Can I use this with my husband?',
    'how do I invite my partner',
    'how can I add a family member',
    'where is the family page',
    'how does the family budget work',
    'set up family',
    'create a family',
    'invite my wife',
    'macam mana nak buat keluarga',
    'macam mana nak jemput isteri',
  ],
  Guide.join: [
    'how do I join a family?',
    'I have an invite, what do I do?',
    'where do I enter the invite code',
  ],
  Guide.leaveFamily: [
    'how do I leave the family?',
    'macam mana nak keluar dari keluarga',
  ],
  Guide.removeMember: [
    'how do I remove a family member',
    'how to kick out a member',
  ],
  Guide.familySees: [
    'can my family see my wallets?',
    'what can my wife see',
    'can my husband see my spending?',
    'family boleh nampak dompet aku ke',
  ],
  Guide.savings: [
    'How do I add a savings?',
    'how to add savings',
    'how do I create a savings goal',
    'how do I start saving money',
    'where are my savings',
    'how do savings work?',
    'can I have a jar for a trip? how to make a jar',
    'macam mana nak tambah tabung',
    'camne nak simpan duit',
  ],
  Guide.fillSavings: [
    'how do I add money to my savings?',
    'how to put money in a jar',
    'macam mana nak isi tabung',
  ],
  Guide.takeSavings: [
    'how do I take money out of my savings?',
    'can I withdraw from my jar',
  ],
  Guide.editSavings: [
    'how do I edit my savings goal?',
    'how do I delete a jar',
  ],
  Guide.addWallet: [
    'how to add wallet',
    'how do I add a bank account?',
    'can I have more wallets',
    'where are my wallets',
    'macam mana nak tambah dompet',
  ],
  Guide.fixWallet: [
    'why is my balance wrong?',
    'how do I change my wallet balance',
    'how do I delete a wallet',
    'how do I edit my wallet',
    'why is my bank negative',
  ],
  Guide.otherWallet: [
    'how do I choose which wallet?',
    'how do I pay with another wallet',
    'can I change the wallet',
  ],
  Guide.moveMoney: [
    'how do I transfer money between wallets?',
    'how do I record an atm withdrawal, I want to withdraw cash',
    'macam mana nak pindah duit',
  ],
  Guide.walletDay: [
    'how can I see my wallet balance yesterday',
    'can I see my past balance',
  ],
  Guide.hide: [
    'how do I hide my balance?',
    'can I hide the amounts',
    'macam mana nak sorok jumlah',
  ],
  Guide.income: [
    'how do i record my salary?',
    'how do I add salary?',
    'how do I add income',
    'where do I put my bonus',
    'macam mana nak masukkan gaji',
  ],
  Guide.lend: [
    'how do I record money I lent?',
    'how do I add a debt',
    'how do I track what I owe',
    'macam mana nak rekod hutang',
  ],
  Guide.settle: [
    'how do I mark a debt as paid?',
    'what if Ali paid me back',
    'how do I pay back a loan',
  ],
  Guide.split: [
    'how do I split a bill?',
    'can I share the bill with friends',
    'how to split dinner',
  ],
  Guide.payLater: [
    'what is pay later?',
    'how do I add my credit card',
    'how do I pay my shopee paylater bill',
  ],
  Guide.budget: [
    'how do I set a budget?',
    'how do I change my budget',
    'can I set a limit',
    'where do I edit budgets',
    'macam mana nak tukar bajet',
  ],
  Guide.newMonth: [
    'when does the budget reset?',
    'what happens when the month ends?',
    'does it roll over',
    'what happens to my leftover budget',
    'can I start the budget on payday',
    'bila bajet reset',
  ],
  Guide.bigNumber: [
    'what is the big number',
    'what does the number at the top mean',
  ],
  Guide.bills: [
    'can you remind me of my bills?',
    'how do I add a recurring bill',
    'do you send notifications',
    'how do I add a subscription',
    'how do bills work',
  ],
  Guide.otherDay: [
    'how do I add a spend from yesterday?',
    'I forgot to add lunch, how do I add it',
    'can I record an old expense',
    'how do I add past spendings',
  ],
  Guide.addSpend: [
    'how do I add a spend?',
    'how do I record an expense',
    'macam mana nak rekod belanja',
  ],
  Guide.backup: [
    'how do I back up my data?',
    'do you have a backup',
    'what if I lose my data',
    'macam mana nak backup',
  ],
  Guide.newPhone: [
    'I lost my phone',
    'what happens if I change my phone',
    'how do I restore my data',
    'telefon hilang macam mana',
  ],
  Guide.export: [
    'can I export to excel?',
    'how do I export my data',
    'export my data',
  ],
  Guide.import: ['can I import from spendee', 'how do I move from another app'],
  Guide.bank: [
    'do you connect to my bank?',
    'can you connect to my bank account',
    'can I link maybank',
  ],
  Guide.account: [
    'do I need to sign up?',
    'do I need an account',
    'how do I log in',
  ],
  Guide.lock: ['can I set a pin?', 'can I lock the app', 'is there a password'],
  Guide.language: [
    'where can I change the language',
    'how do I change to malay',
    'change language',
    'tukar bahasa',
    'can you speak malay',
  ],
  Guide.currency: ['can I use dollars', 'can I change the currency?'],
  Guide.look: [
    'how do i change the theme',
    'is there a dark mode?',
    'can I change the colour',
    'turn on dark mode',
    'change theme',
  ],
  Guide.photo: ['can I scan a receipt?', 'can I add photos'],
  Guide.safe: [
    'is my data safe?',
    'where is my data stored',
    'is this secure',
    'who can see my data',
  ],
  Guide.offline: [
    'does it work offline?',
    'do I need internet',
    'does this need wifi',
  ],
  Guide.free: [
    'is this app free?',
    'is it free',
    'how much does this app cost?',
    'are there ads',
  ],
  Guide.who: ['who are you?', 'are you a bot', 'are you ai?', 'siapa kau'],
  Guide.tour: [
    'how does this app work?',
    'how do I use this app',
    'is there a tutorial',
    'macam mana nak guna app ni',
  ],
  Guide.settings: [
    "where's my settings",
    'where are the settings',
    'settings',
    'mana tetapan',
  ],
  Guide.update: ['how do I update the app?', 'is there a new version'],
  Guide.report: ['how do I report a bug?', 'how do I contact support'],
};

void main() {
  late Controller c;
  var now = DateTime(2026);
  Future<void> start() async {
    // A Wednesday.
    now = DateTime(2026, 12, 23, 14);
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    c = Controller(
      Store(NativeDatabase.memory()),
      clock: () => now = now.add(const Duration(milliseconds: 1)),
    );
    await c.load();
    c.setUpUsual([(name: 'Maybank', sen: 100000), (name: 'Cash', sen: 5000)]);
    c.saveBudgets({'eating': 55000, 'transport': 20000});
  }

  setUp(start);
  tearDown(() => language = Language.en);

  void say(String text) {
    now = now.add(const Duration(seconds: 2));
    c.say(text);
  }

  String said() => c.notes.last.reply;
  void tap(String label) {
    now = now.add(const Duration(seconds: 2));
    final note = c.notes.last;
    final t = c.tries(note).firstWhere((x) => x.label == label);
    c.choose(note, t.label, t.facts);
  }

  test('every question gets its own answer, and changes nothing', () {
    say('Lunch 18');
    final before = c.personal.items.whereType<Entry>().length;
    final wrong = <String>[];
    for (final g in Guide.values) {
      expect(questions[g], isNotNull, reason: g.name);
      for (final q in questions[g]!) {
        // With a spend to put right, this one is about that.
        if (g == Guide.moveCategory) {
          expect(readGuide(q.replaceAll('?', '')), g, reason: q);
          continue;
        }
        say(q);
        final note = c.notes.last;
        final got = note.said != q
            ? 'no answer'
            : note.order!.what != Do.guide
            ? note.order!.what.name
            : note.order![Say.guide];
        if (got != g.name) wrong.add('$q: $got, not ${g.name}');
      }
    }
    expect(wrong, isEmpty, reason: wrong.join('\n'));
    expect(c.waiting, isEmpty);
    expect(c.personal.items.whereType<Entry>().length, before);
  });

  test('no spend or request is taken for a question', () {
    say('Lunch 18');
    for (final text in [
      ...['Lunch', 'Flowers', 'Savings', 'Family dinner', 'Family lunch 80'],
      ...['How to train your dragon 20', 'Whatsapp 5', 'Canteen', 'Isetan'],
      ...['Wheremart 20', 'What burger 15', 'Data plan', 'Phone case 30'],
      ...['Nak lemak 5', 'Phone bill', 'Phone 300', 'Doa selamat 50'],
      ...['Backup drive 200', 'Family mart 12', 'Settings 20', 'New phone 900'],
      ...['Can drinks 5', 'Bank fee', 'Museum history book', 'Isi minyak'],
    ]) {
      expect(readGuide(text), isNull, reason: text);
      expect(surelyAsks(text) && !text.contains(RegExp(r'\d')), isFalse);
    }
    void does(String text, Do what) {
      say(text);
      expect(c.notes.last.order?.what, what, reason: text);
    }

    does('how much is left?', Do.left);
    does('how much did I spent yesterday?', Do.spent);
    does('how much have I saved?', Do.saved);
    does('who owes me?', Do.owed);
    does('how much does Ali owe me?', Do.owed);
    does('how can I see how much I spent yesterday?', Do.spent);
    does('what bills are left?', Do.bills);
    does("what's my balance in cash", Do.wallets);
    does('what can you do?', Do.help);
    does('can you delete lunch?', Do.remove);
    does('add a category', Do.newCategory);
  });

  test('off topic, it says a kind no, another way each time', () {
    final heard = <String>[];
    for (final text in [
      "what's the weather today?",
      'why is the sky blue?',
      'when did I last go to Japan?',
      'can I fly to the moon?',
      'tell me a joke',
      'who won the match last night?',
      'what time is it?',
      'which phone is the best?',
      'write me a poem',
      'siapa menang bola semalam?',
    ]) {
      say(text);
      expect(c.notes.last.said, text);
      expect(offTopic, contains(said()), reason: text);
      expect(c.waiting, isEmpty);
      heard.add(said());
    }
    expect(heard.take(5).toSet(), hasLength(5));
    expect(heard.skip(5), heard.take(5));
    final only = c.tries(c.notes.last).single;
    expect(only.label, 'What can I ask?');
    expect(c.placeOf(only.facts), Spot.questions);
    language = Language.ms;
    expect(offTopic.toSet(), hasLength(5));
    say('why is the sky blue?');
    expect(offTopic, contains(said()));
  });

  test('about the app, it only says that it doesn’t know', () {
    for (final text in [
      'why does the chat scroll down?',
      'does the app have a widget?',
    ]) {
      say(text);
      expect(said(), contains('don’t know that one'), reason: text);
      final only = c.tries(c.notes.last).single;
      expect(c.placeOf(only.facts), Spot.questions);
    }
  });

  test('what else there is to ask is on a page of its own', () {
    for (final text in [
      ...['what else can I ask?', 'What can I ask', 'questions', 'faq'],
      ...['what can I ask you?', 'show me the questions', 'Q&A'],
      ...['boleh tanya apa?', 'apa lagi boleh aku tanya?', 'soalan'],
    ]) {
      say(text);
      final only = c.tries(c.notes.last).single;
      expect(only.label, 'Take me there', reason: text);
      expect(c.placeOf(only.facts), Spot.questions, reason: text);
      expect(c.waiting, isEmpty);
    }
    say('what can you do?');
    final more = c.tries(c.notes.last).last;
    expect(more.label, 'What else can I ask?');
    expect(c.placeOf(more.facts), Spot.questions);
  });

  test('the page has every question once, and the chat knows them all', () {
    final all = [for (final t in guideTopics) ...t.guides];
    expect(all, hasLength(Guide.values.length));
    expect(all.toSet(), Guide.values.toSet());
    for (final l in Language.values) {
      language = l;
      final wrong = [
        for (final g in all)
          if (readGuide(g.question.replaceAll('?', '')) case final got
              when got != g)
            '${g.question}: ${got?.name}, not ${g.name}',
      ];
      expect(wrong, isEmpty, reason: wrong.join('\n'));
      expect({for (final g in all) g.question}, hasLength(all.length));
    }
  });

  test('looking for a question', () {
    expect(findGuides('receipt'), contains(Guide.photo));
    expect(findGuides('excel'), {Guide.export});
    expect(findGuides('how do I edit my spendings?').first, Guide.editSpend);
    expect(findGuides('PIN'), contains(Guide.lock));
    expect(findGuides('xyzzy'), isEmpty);
    expect(findGuides('savings').first.question, contains('savings'));
    language = Language.ms;
    expect(findGuides('resit'), contains(Guide.photo));
  });

  test('an answer leads on to doing it', () {
    say('How do I add more categories?');
    tap('New category');
    // A question in between is no name.
    say('How do I add categories?');
    expect(c.book.budgets.where((b) => b.name.contains('How')), isEmpty);
    tap('New category');
    say('Pets');
    expect(c.book.budgets.last.name, 'Pets');
    // Tapping a ready-made question or request is no answer to react to.
    expect(c.notes.where((n) => n.reaction != null), isEmpty);
    say('How do I add a savings?');
    tap('New savings goal');
    say('Japan');
    say('5000');
    expect(c.book.jars.single.target, 500000);
  });

  test('a wrong category is put right when there is a spend', () {
    say('How do I change the category?');
    expect(said(), contains('pick another category'));
    say('Lunch 18');
    say('How do I change the category?');
    expect(c.fixing(c.waiting.single)?.label, 'Lunch');
  });

  test('an open question stays open', () {
    say('Flowers 40');
    expect(c.waiting, hasLength(1));
    say('How do I edit my spendings?');
    expect(said(), contains('Hold the message'));
    expect(c.waiting, hasLength(1));
  });

  test('spends of any day, the biggest, and money in', () {
    void write(int day, String text) {
      now = DateTime(2026, 12, day, 12);
      say(text);
    }

    write(18, 'Lunch 11'); // A Friday.
    write(19, 'Dinner 90');
    write(20, 'Coffee 7');
    write(21, 'Petrol 50');
    write(22, 'Coffee 5');
    write(23, 'Lunch 18');
    void ask(String text, String answer) {
      say(text);
      expect(said(), contains(answer), reason: text);
      expect(c.waiting, isEmpty, reason: text);
    }

    ask('How much did I spent yesterday?', 'Yesterday: RM 5 spent');
    ask('how much did I spend 2 days ago?', '21 December: RM 50 spent');
    ask('how much did I spend last friday?', '18 December: RM 11 spent');
    ask('what did I spend on friday', '18 December: RM 11 spent');
    ask('how much did I spend on 19 December?', '19 December: RM 90 spent');
    ask('how much on 19/12', '19 December: RM 90 spent');
    ask(
      'how much did I spend last weekend?',
      '19 December – 20 December: RM 97',
    );
    ask(
      'how much did I spend in the last 3 days',
      '21 December – Today: RM 73',
    );
    ask('how much did I spend on coffee this week', 'RM 5 spent on “coffee”');
    ask('berapa aku spend 2 hari lepas', '21 December: RM 50');
    ask('semalam spend berapa?', 'Yesterday: RM 5');
    ask('how much did I spend this month?', 'This month: RM 181');
    ask(
      'which category did I spend the most on?',
      'most went to Eating out, RM 131',
    );
    ask(
      "what's the biggest thing I bought this month?",
      'biggest one is “Dinner”, RM 90, 19 December',
    );
    ask('how much did I earn this month?', 'no money in yet');
    say('Salary 5000 Maybank');
    ask('how much did I earn this month?', 'RM 5,000 came in.\nSalary 5,000');
    // Still a spend.
    say('Total petrol 50');
    expect(c.book.entries.last.sen, 5000);
  });

  test('in a family, it tells how to add someone', () {
    expect(Guide.family.answer(), contains('Start a family'));
    expect(Guide.family.answer(inFamily: true), contains('Invite someone'));
  });

  for (final l in Language.values) {
    test('every example in an answer works, in ${l.title}', () async {
      final labels = {
        for (final label in [
          ...['Erase everything', 'Restore a backup', 'Leave the family'],
          ...['Remove from the family', 'I have an invite', 'Pay bill'],
          ...['Invite someone', 'Start a family', 'All categories'],
          ...['Your family', 'Share with your family'],
          ...['Add a category', 'Edit all budgets', 'Take money out'],
          ...['Edit goal', 'Pour money in', 'Debt paid', 'See another day'],
          ...['Move money', 'Report a bug', 'Import from another app'],
        ])
          tr(label, const {}, l),
        'Import dari aplikasi lain',
      };
      language = l;
      final en = l == Language.en;
      final examples = {
        for (final g in Guide.values)
          for (final shared in [false, true])
            for (final m in RegExp(
              '“([^”]+)”',
            ).allMatches(g.answer(inFamily: shared)))
              if (!labels.contains(m[1])) m[1]!,
      };
      expect(examples.length, greaterThan(30));
      for (final example in examples) {
        await start();
        c
          ..saveWallet('TNG', opening: 10000)
          ..saveJar(en ? 'Holiday' : 'Cuti', 200000);
        say('New category ${tr('Pets')} 50');
        say(en ? 'Lent Ali 100 cash' : 'Pinjamkan Ali 100 tunai');
        say(en ? 'Borrowed 100 from Mei cash' : 'Pinjam 100 dari Mei tunai');
        say('Save 80 for ${en ? 'Holiday' : 'Cuti'}');
        say('Petrol 50');
        say(en ? 'Lunch 12' : 'Nasi lemak 12');
        expect(c.waiting, isEmpty);
        String state() => [
          for (final i in c.personal.items)
            if (i is! Setting) i.toJson(),
        ].toString();
        final before = state();
        say(example);
        final last = c.waiting.lastOrNull;
        expect(
          state() != before ||
              // It asks for what is still missing.
              c.notes.last.said == example &&
                  const {
                    Do.newWallet,
                    Do.newJar,
                    Do.newCategory,
                    Do.fix,
                  }.contains(c.notes.last.order?.what) ||
              last != null && c.readWaitingOwn(last) != null,
          isTrue,
          reason: '$example: ${c.notes.last.said}: ${c.notes.last.reply}',
        );
      }
    });
  }
}
