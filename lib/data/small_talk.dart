import 'language.dart';

/// Things people say that ask for nothing and spend nothing. [name] is saved.
enum Talk {
  /// Someone may be in danger. This comes before everything else.
  hurt,
  howAreYou,

  /// "I'm good, you?"
  amGood,
  tired,
  broke,
  overspent,
  hungry,
  bored,
  praise,
  love,
  upset,
  bye,
  night,
  here,

  /// "I don't get it."
  lost,

  /// "Who made you?"
  maker,

  /// "Any tips?"
  tips,

  /// "I managed to save!"
  proud,
  sad,

  /// "I'm new here"
  fresh,

  /// "Can I ask something?"
  ask,

  /// "Hmm", "idk"
  thinking,

  /// "Can I buy shoes?", without a price.
  price,

  /// "I earn 5000"
  earns,

  /// A number that is a time, an age or a count.
  noMoney,

  /// "Limit lunch to 10 a day". Budgets are for a month.
  daily;

  /// The answers, which take turns.
  List<String> get replies => switch (this) {
    Talk.hurt => [
      tr(
        'I’m really sorry you’re going through this. I’m only a budget app, but you don’t have to carry it alone. Please talk to someone you trust, or call Befrienders at 03-7627 2929, any time, day or night. If you’re in danger now, call 999.',
      ),
    ],
    Talk.howAreYou => [
      tr('I’m good, thanks for asking! Hope your day is going well too.'),
      tr('Doing great, thank you! Hope you are too.'),
      tr('All good here, and ready when you are. Thanks for asking!'),
    ],
    Talk.amGood => [
      tr('Glad to hear it! I’m here whenever you spend something.'),
      tr('Happy to hear that! Have a good one.'),
    ],
    Talk.tired => [
      tr('Sounds like a long day. Take it easy, your budget can wait.'),
      tr('Hope you get some rest soon. I’ll be here later too.'),
    ],
    Talk.broke => [
      tr('That’s a hard spot to be in. One small step at a time, okay?'),
      tr('It happens to a lot of us. Let’s take it one day at a time.'),
    ],
    Talk.overspent => [
      tr('It happens! Noticing it is already a good step.'),
      tr('Don’t be too hard on yourself. The next few days still count.'),
    ],
    Talk.hungry => [
      tr('Go get something nice! Tell me what it costs after.'),
      tr('Time to eat, then! I’ll keep count for you.'),
    ],
    Talk.bored => [
      tr(
        'I’m not much of an entertainer, sorry. We could look at your spends, though.',
      ),
    ],
    Talk.praise => [
      tr('Aw, thank you! That’s nice to hear.'),
      tr('Thank you! You’re doing the hard part, though.'),
    ],
    Talk.love => [
      tr('Aw, that’s sweet! I’m always here for you and your budget.'),
    ],
    Talk.upset => [
      tr(
        'Sorry about that. If something went wrong, you can type “Undo”, or tell us with “Report a bug” in Settings.',
      ),
      tr(
        'I’m sorry I let you down. Tell us what happened with “Report a bug” in Settings, so it can be fixed.',
      ),
    ],
    Talk.bye => [tr('Bye! Talk to you soon.'), tr('See you! Take care.')],
    Talk.night => [tr('Good night! Rest well.')],
    Talk.here => [tr('Yes, I’m here! What do you need?')],
    Talk.lost => [
      tr(
        'No worries, it’s simple! Type what you bought and the price, like “Lunch 18”. I’ll do the counting.',
      ),
    ],
    Talk.maker => [
      tr(
        'I was made by zulhisyamsofi. You can read more about me in Settings.',
      ),
    ],
    Talk.tips => [
      tr(
        'One that works for many people: put a little aside on payday, before you spend anything. Start small, like “New goal Holiday 500”.',
      ),
      tr(
        'Try a small limit for the category you use most, like “Food budget 600”. I’ll tell you when it runs low.',
      ),
    ],
    Talk.proud => [
      tr('That’s something to be proud of! Keep it up.'),
      tr('Well done! Small steps like that add up.'),
    ],
    Talk.sad => [
      tr('I’m sorry it’s a rough one. Be kind to yourself today.'),
      tr('Sorry to hear that. I hope it gets lighter soon.'),
    ],
    Talk.fresh => [
      tr(
        'Welcome! Just type what you buy and the price, like “Lunch 18”, and I’ll keep count.',
      ),
    ],
    Talk.ask => [tr('Sure, ask away! Money questions are what I’m best at.')],
    Talk.thinking => [
      tr('No rush, take your time.'),
      tr('That’s okay. I’m here when you know.'),
    ],
    Talk.price => [
      tr(
        'How much is it? Ask me with the price, like “Can I afford shoes 200?”, and I’ll check.',
      ),
    ],
    Talk.earns => [
      tr(
        'Nice! I haven’t added it yet. When the money comes in, type it like “Salary 5000”.',
      ),
    ],
    Talk.daily => [
      tr(
        'I only keep budgets for a whole month, so I changed nothing. To set one, type “Food budget 300”.',
      ),
    ],
    Talk.noMoney => [
      tr(
        'I don’t think that number is money, so I saved nothing. If you did spend it, type it with RM, like “Dinner RM 8”.',
      ),
    ],
  };
}

RegExp _re(String pattern) =>
    RegExp(pattern, caseSensitive: false, unicode: true);

/// How people type on a phone, by the word they mean. Only for reading: what
/// is saved stays as it was typed.
const _short = {
  ...{'wat': 'what', 'wht': 'what', 'wut': 'what', 'whut': 'what'},
  ...{
    'wats': 'whats',
    'whts': 'whats',
    'u': 'you',
    'uu': 'you',
    'ya’ll': 'you',
  },
  ...{
    'ur': 'your',
    'tenkiu': 'thank you',
    'tengkiu': 'thank you',
    'nite': 'night',
    'r': 'are',
    'ru': 'are you',
    'hw': 'how',
    'hows': 'how is',
  },
  ...{
    'hv': 'have',
    'hav': 'have',
    'cn': 'can',
    'cud': 'could',
    'shud': 'should',
  },
  ...{
    'abt': 'about',
    'mch': 'much',
    'mny': 'many',
    'lft': 'left',
    'bal': 'balance',
  },
  ...{'spnd': 'spend', 'spnt': 'spent', 'tdy': 'today', 'tday': 'today'},
  ...{
    '2day': 'today',
    'ystd': 'yesterday',
    'ytd': 'yesterday',
    'ystrday': 'yesterday',
  },
  ...{'yest': 'yesterday', 'wk': 'week', 'mth': 'month', 'mnth': 'month'},
  ...{
    'tht': 'that',
    'dat': 'that',
    'dis': 'this',
    'udo': 'undo',
    'lst': 'last',
  },
  ...{'dun': "don't", 'dont': "don't", 'cant': "can't", 'didnt': "didn't"},
  ...{
    'im': "i'm",
    'ive': "i've",
    'youre': "you're",
    'wher': 'where',
    'wen': 'when',
  },
  ...{
    'gimme': 'give me',
    'lemme': 'let me',
    'wanna': 'want to',
    'rn': 'right now',
  },
  ...{
    'brp': 'berapa',
    'brape': 'berapa',
    'brapa': 'berapa',
    'berape': 'berapa',
  },
  ...{'bape': 'berapa', 'bapa': 'berapa', 'brpe': 'berapa', 'mcm': 'macam'},
  ...{'mcmana': 'macam mana', 'cmne': 'macam mana', 'cmna': 'macam mana'},
  ...{'camne': 'macam mana', 'camna': 'macam mana', 'cemana': 'macam mana'},
  ...{
    'nk': 'nak',
    'tk': 'tak',
    'x': 'tak',
    'ape': 'apa',
    'ko': 'kau',
    'kow': 'kau',
  },
  ...{'ak': 'aku', 'sy': 'saya', 'hbis': 'habis', 'abis': 'habis', 'dh': 'dah'},
  ...{'blanja': 'belanja', 'bln': 'bulan', 'ari': 'hari', 'smlm': 'semalam'},
  ...{
    'lg': 'lagi',
    'utk': 'untuk',
    'dkt': 'dekat',
    'bli': 'beli',
    'dlm': 'dalam',
  },
  ...{
    'yg': 'yang',
    'skrg': 'sekarang',
    'skang': 'sekarang',
    'sbb': 'sebab',
    'tgk': 'tengok',
    'duet': 'duit',
    'tggl': 'tinggal',
  },
  ...{'tmbh': 'tambah', 'pdm': 'padam', 'bole': 'boleh', 'bleh': 'boleh'},
  ...{'blh': 'boleh', 'buleh': 'boleh', 'je': '', 'jer': '', 'ngan': 'dengan'},
};

/// Words that lead to something being done or answered. A longer word that is
/// one slip away from one of these is read as it.
final _wanted = [
  ...['undo', 'delete', 'remove', 'cancel', 'change', 'rename', 'category'],
  ...['budget', 'wallet', 'balance', 'spend', 'spent', 'spending', 'history'],
  ...['yesterday', 'today', 'month', 'afford', 'savings', 'owes', 'income'],
  ...['padam', 'tukar', 'kategori', 'dompet', 'berapa', 'belanja', 'hutang'],
  ...['tabung', 'semalam', 'tinggal', 'settings', 'language', 'backup'],
];

/// Words that are close to one of [_wanted] and mean something else.
const _real = {
  ...{'spending', 'spends', 'spend', 'chance', 'charge', 'changed', 'changes'},
  ...{'charger', 'moth', 'mouth', 'months', 'budgets', 'wallets', 'budge'},
  ...{'spine', 'send', 'sent', 'space', 'speed', 'scent', 'belated', 'remote'},
  ...{'removed', 'deleted', 'deletes', 'renamed', 'canceled', 'cancels'},
  ...{'balanced', 'balances', 'saving', 'incomes', 'belanda', 'pagam'},
};

/// Whether [typed] is [word] with one slip: a letter that is missing, doubled,
/// wrong or swapped with its neighbour. The first letter has to be right.
bool oneSlip(String typed, String word) {
  if (typed == word || typed[0] != word[0]) return false;
  final a = typed, b = word;
  if ((a.length - b.length).abs() > 1) return false;
  var i = 0;
  while (i < a.length && i < b.length && a[i] == b[i]) {
    i++;
  }
  if (a.length == b.length) {
    return a.substring(i + 1) == b.substring(i + 1) ||
        i + 1 < a.length &&
            a[i] == b[i + 1] &&
            a[i + 1] == b[i] &&
            a.substring(i + 2) == b.substring(i + 2);
  }
  return a.length < b.length
      ? a.substring(i) == b.substring(i + 1)
      : a.substring(i + 1) == b.substring(i);
}

final _opening = _re(
  r"^(?:(?:hi+|hey+|hello+|helo+|hye|hai+|yo|salam|ok(?:ay)?|so|eh+|weh+|wei+|bro|boss|bot|um+|hmm+|well|and|then|btw|"
  r'budget buddy|buddy|tadi(?= (?:guna|pakai|bayar))|(?:good )?morning|assalamualaikum)[\s,]+)+(?=\S)',
);
final _closing = _re(
  r'(?:[\s,]+(?:ah|la|lah|leh|lor|meh|sia|eh|bro|boss|sis|dude|man|please|pls|plz|kan|pun|(?<!(?:hari|bulan|minggu|malam|tahun) )(?:ni|tu)|then|now|actually|sebenarnya|again|lol|haha|ya|jugak|mate|awak))+$',
);

/// [said] in plain words, without what only makes it friendly. Null when that
/// changes nothing.
String? plainly(String said) {
  final words = [
    for (final word in said.split(' '))
      () {
        // "Banyak2"
        if (RegExp(r'^[a-z]{4,}2$', caseSensitive: false).hasMatch(word)) {
          return word.substring(0, word.length - 1);
        }
        final low = word.toLowerCase();
        if (_short[low] case final meant?) return meant;
        if (low.length < 4 || _real.contains(low) || _wanted.contains(low)) {
          return word;
        }
        return _wanted.where((w) => oneSlip(low, w)).firstOrNull ?? word;
      }(),
  ];
  var plain = words.where((w) => w.isNotEmpty).join(' ');
  plain = plain.replaceFirst(_opening, '').replaceFirst(_closing, '');
  return plain.isEmpty || plain == said ? null : plain;
}

const _im = r"(?:(?:i'm|i am|am|im|i feel|feeling|aku|saya|ak|sy)\s+)?";
const _very =
    r'(?:(?:so|very|really|damn|super|quite|too|a bit|kinda|still|always|all|dah|memang|rasa|tengah) )*';
const _after =
    r'(?:[\s,]+(?:today|now|already|again|la+h?|lor|sia|bro|gila|sangat|betul|je|ni|dah|hari ni|hari ini|bulan ni|this month|this week|lol|haha+|man|really|lately|nya|semua|thanks|thank you|tq))*';
const _bot =
    r'(?:(?:this|the|your|ur|app|apps|bot|you|u|it|ni|kau|ko) )*(?:app|apps|bot|you|u|this|it|aplikasi|kau|ko|awak)(?: ni)?';

RegExp _whole(String pattern) => _re('^(?:$pattern)\$');

final _talks = <(Talk, RegExp)>[
  (
    Talk.howAreYou,
    _whole(
      r"how(?:'s| is| are|s| r)? (?:you|u|things|life|everything|it going|(?:you|u|your|ur) (?:doing|feeling|day|been))(?: (?:doing|going|feeling))?|"
      r"how (?:have |hv )?(?:you|u) been|what'?s (?:up|new|good)|wass?u+p+|w[ha]?at'?s? up|sup(?:\?| bro| man)|"
      r"(?:are |r )?(?:you|u) (?:ok(?:ay)?|good|fine|alright|well)\?|how do you do|"
      r'apa (?:khabar|kabar|cerita|cite)|(?:awak|kau|ko|you|u) (?:ok|okay|sihat|apa khabar)(?: ke| tak)?\??|sihat(?: ke| tak)?\??|khabar baik\?|'
      r"(?:and |what about |how about )?(?:you|u)\?",
    ),
  ),
  (
    Talk.amGood,
    _whole(
      "$_im$_very(?:good|great|fine|okay|well|alright|happy|excited|baik|sihat|gembira|doing (?:good|great|fine|well|okay|ok))"
      r"(?:[\s,]+(?:thanks|thank you|thx|tq))?(?:[\s,]+(?:and |how about |what about )?(?:you|u|awak|kau)\??)|"
      "(?:i'm|i am|im|aku|saya|doing|i feel|feeling|khabar) $_very(?:good|great|fine|ok|okay|well|alright|happy|excited|baik|sihat|gembira)|"
      '(?:not bad|not too bad|khabar baik|baik|alhamdulillah)',
    ),
  ),
  (
    Talk.tired,
    _whole(
      '$_im$_very(?:tired|exhausted|sleepy|burnt? ?out|stress(?:ed)?(?: out)?|sick|unwell|worried|anxious|penat|letih|risau|sakit|demam|serabut|tension|ngantuk|mengantuk|bad|busy|sibuk)(?:nya)?'
      r'(?: (?:with|about|of|pasal|dengan) (?:money|work|life|everything|duit|kerja))?|'
      r'(?:it was |had |what )?(?:a )?(?:long|bad|rough|tough|hard|tiring) day',
    ),
  ),
  (
    Talk.sad,
    _whole(
      '$_im$_very(?:sad|down|lonely|upset|heartbroken|depressed|depress|sedih|kecewa|sunyi)(?:nya)?|[\u{1f494}\u{1f62d}\u{1f622}\u{1f61e}\u{1f614}\u{1f97a}\u{2639}\u{fe0f}\\s]+',
    ),
  ),
  (
    Talk.proud,
    _whole(
      r"(?:i'm |i am |so |aku |saya )*(?:proud|bangga)(?: (?:of|aku|saya|dengan|that|sebab|i)\b.*)?|"
      r'(?:i |aku |saya )?(?:did it|managed to save|berjaya (?:simpan|jimat|berjimat|menabung))(?: .*)?|yay i saved.*',
    ),
  ),
  (
    Talk.tips,
    _whole(
      r'(?:any |ada |bagi |give me |some |got any )*(?:saving |savings |money |budget(?:ing)? )*(?:tips?|advice|nasihat|petua)(?: (?:for|to|untuk|on) .*)?(?: tak| ke)?|'
      r'(?:so )?what (?:do|should|can) i do(?: now)?|(?:macam mana|how)(?: do i| to| can i| nak| aku nak)* (?:save(?: more)?(?: money)|jimat|berjimat|spend less)',
    ),
  ),
  (
    Talk.fresh,
    _whole(
      r"(?:i'm |i am |im |aku |saya )*(?:new here|new to this(?: app)?|a new user|new user|baru (?:sini|kat sini|di sini|guna|start|mula|download|install)(?: app)?(?: ni)?|first time(?: here| using this)?)",
    ),
  ),
  (
    Talk.broke,
    _whole(
      '$_im$_very(?:broke|poor|pokai|kopak|sengkek|miskin|kering|out of money)|'
      r"(?:i )?(?:have |got |i've |ada )?(?:no|zero) (?:more )?money(?: left)?|(?:i )?(?:don't|dont) have (?:any |enough )?money|"
      r"(?:it's |its )?(?:so |very )?(?:hard|difficult|tough) (?:to|nak) (?:save|budget)(?: money)?|susah(?:nya)?(?: (?:betul|gila))? nak (?:save|simpan|jimat|berjimat|menabung)(?: duit)?|"
      r'(?:(?:stress|penat|risau|pening) (?:la )?)?duit (?:tak|x) (?:cukup|sampai)(?: .*)?|not enough money|'
      r'(?:duit|poket) (?:(?:aku|saya) )?(?:dah |semua )?(?:habis|takde|tak ada|kering)|(?:takde|tak ada|xde) duit|habis duit',
    ),
  ),
  (
    Talk.overspent,
    _whole(
      r"(?:i think )?(?:i |i've |i have |we )?(?:spent|spend|spending|used|wasted|am spending) (?:way |far |so )?(?:too |so )much(?: money)?(?: (?:on|for) [\p{L} ]+)?|"
      r"(?:i )?(?:overspent|overspend|over ?spending)|i'm (?:overspending|over budget)|(?:aku |saya )?(?:terlebih|terover|over) (?:spend|belanja|guna)|"
      r'(?:aku |saya )?(?:boros|membazir)|(?:aku |saya )?(?:belanja|guna) (?:banyak sangat|terlalu banyak)',
    ),
  ),
  (
    Talk.hungry,
    _whole(
      '$_im$_very(?:hungry|starving|thirsty|lapar|kebulur|dahaga|haus)(?:nya)?',
    ),
  ),
  (Talk.bored, _whole('$_im$_very(?:bored|boring|bosan|boring)(?:nya)?')),
  (
    Talk.love,
    _whole(
      '(?:i |we |aku |saya )?(?:really )?(?:love|luv|sayang|suka|miss|rindu) (?:you|u|ya|kau|awak|ko)(?: so much| too)?',
    ),
  ),
  (
    Talk.praise,
    _whole(
      "(?:(?:you|u)(?:'re|re| are| r)|kau|awak|this|this app is|app ni) $_very(?:a |an |the |my )*(?:cute|smart|clever|awesome|great|amazing|good|nice|cool|funny|helpful|useful|kind|sweet|best|genius|friend|life ?saver|pandai|bagus|comel|baik|terbaik)(?: (?:bot|app|friend|one))?|"
      '$_very(?:good|great|nice|best|cool|awesome|amazing|smart|clever|helpful|useful|cute|love(?:ly)?|terbaik|bagus|mantap) (?:$_bot|work|bot|one)|'
      r"(?:wow |so |really |your |you're )+(?:smart|clever|helpful|funny|cute|kind|sweet|pandai)|(?:good|great|nice) (?:job|work)(?: (?:bot|app|bro))?|(?:pandai|kelakar|lawak|comel|bagus)(?: (?:la|gila|betul))? (?:kau|awak|ko)|"
      '(?:i |we |aku |saya )?(?:really )?(?:love|like|enjoy|suka) (?:using )?$_bot|(?:best|bagus|mantap|terbaik)(?: gila)? (?:la )?(?:app|apps|bot)(?: ni)?|(?:app|apps) ni (?:best|bagus|terbaik|mantap)|'
      r'so (?:cool|cute|smart|nice|good|helpful|useful|easy)|(?:very |so )(?:good|nice|useful|helpful)',
    ),
  ),
  (
    Talk.upset,
    _whole(
      "(?:(?:you|u)(?:'re|re| are| r)|kau|awak|this is|this app is|app ni) (?:memang )?$_very(?:a |an )*(?:stupid|dumb|useless|bad|wrong|slow|annoying|terrible|horrible|trash|rubbish|idiot|bodoh|bengap|teruk|lembap|lembab|menyusahkan|sampah)(?: (?:bot|app|one))?|"
      '(?:stupid|dumb|useless|bad|trash|worst|lousy|bodoh|bengap|teruk|lembab)(?: (?:$_bot))?|'
      '(?:i |aku |saya )?(?:really )?(?:hate|benci|dislike) $_bot|$_bot (?:sucks?|is (?:bad|wrong|broken|trash)|teruk|bodoh)|'
      r"(?:that's|thats|that is|it's|its|you're|your|you are) (?:wrong|not right|incorrect|not what i (?:said|meant|asked))|(?:asyik|selalu|always|keep) (?:salah|wrong|silap|error)|(?:wtf|wth|fuck(?: you| u| off)?|shit|ffs|babi|sial|celaka|damn it)",
    ),
  ),
  (
    Talk.night,
    _whole(
      r"(?:good ?night|gn|nite|nitey|gudnite|selamat malam)(?: (?:bot|all|everyone))?|(?:going to|i'm going to|off to|nak|jom) (?:sleep|bed|tido|tidur)",
    ),
  ),
  (
    Talk.bye,
    _whole(
      r'(?:good ?)?bye+(?: ?bye+)?(?: for now)?|babai|(?:see|c|cya|cu) (?:you|u|ya)(?: (?:later|soon|tomorrow|again|next time))*|cya|'
      r'(?:talk|speak) (?:to you )?(?:later|soon|tomorrow)|jumpa (?:lagi|esok|nanti)|(?:ok )?(?:gtg|got to go|ttyl)|bye[\s,]+(?:talk|see) .{0,16}|selamat tinggal',
    ),
  ),
  (
    Talk.here,
    _whole(
      r"(?:are |r )?(?:you|u)(?: still)? there|(?:is )?any ?(?:one|body)(?: there| here| home)?|test(?:ing)?(?: (?:test(?:ing)?|1 ?2 ?3|123))*|ping|"
      r"(?:hello+ )?ada (?:orang|sesiapa)(?: tak)?|can you (?:hear|see|read) (?:me|this)|knock[ ,]*knock|tok tok|(?:you|u) awake",
    ),
  ),
  (
    Talk.lost,
    _whole(
      r"(?:i |i'm |sorry |sorry i )?(?:still )?(?:don't|dont|do not|didn't|didnt|can't|cannot) (?:really )?(?:understand|get)(?: (?:it|this|you|that|anything))?|(?:i'm |i am |so )*(?:confused|lost|confusing)|(?:this|it|the app|app ni)(?: is|'s)? (?:so |very |quite |a bit )?(?:confusing|hard to use|complicated|susah|mengelirukan)|(?:an )?example|contoh|(?:give|show) me (?:an )?example|(?:can|could) (?:you|u) (?:show|teach|explain)(?: (?:me|it))*(?: how)?|"
      r"(?:what|huh)(?: huh)?|\?+|what do (?:you|u) mean|(?:i'm )?not sure (?:how|what) .*|i (?:don't|dont) know (?:how|what) .*|teach me|show me how|"
      r'(?:aku |saya )?(?:tak|x|kurang) (?:faham|paham|phm|fhm)|(?:aku |saya )?(?:confuse|keliru|pening)|apa(?: (?:ni|tu|maksud(?:nya)?(?: (?:kau|awak|tu))?))|ajar (?:aku|saya)|'
      r'(?:how )?(?:this|it|the app) works?|(?:macam mana|how) (?:nak |to )?(?:guna|mula|start|pakai)(?: (?:app|this))?(?: ni)?',
    ),
  ),
  (
    Talk.maker,
    _whole(
      r"who (?:made|make|built|created|developed|owns) (?:you|u|this|it|the app|this app)|(?:who|whos|who's|who is) (?:is )?(?:your|the) (?:maker|creator|developer|owner|boss)|siapa (?:yang )?(?:buat|cipta) (?:kau|awak|app ni|ni)",
    ),
  ),
  (
    Talk.ask,
    _whole(
      r"(?:can|may|could) i ask(?: (?:you|u))?(?: (?:something|a question|smth|sth))?|i (?:have|got|want to ask)(?: (?:a|some|one))? (?:question|questions|something)|quick question|(?:i )?want to ask(?: something)?|"
      r'(?:aku |saya )?(?:nak|boleh|boleh aku|boleh saya) tanya(?: (?:sikit|something|satu|soalan|benda))*|ada soalan',
    ),
  ),
  (
    Talk.thinking,
    _whole(
      r"h+m+|\.{2,}|hmm+ (?:ok|okay)|uh+|um+|er+|idk|i ?don't know|dunno|(?:i'm )?not sure|maybe|perhaps|let me think|wait|hold on|one sec(?:ond)?|entah(?:lah)?|"
      r'(?:tak|x) (?:tahu|tau|sure|pasti)|mungkin|kejap|sekejap|jap|tunggu(?: kejap| jap)?',
    ),
  ),
  (
    Talk.price,
    _whole(
      r"(?:can|could|should) i (?:still )?(?:buy|afford|get) (?!it$|that$)[\p{L}' \-]{2,40}|(?:boleh|mampu)(?: ke| tak| kah)?(?: aku| saya)?(?: nak)? (?:beli|afford)(?: [\p{L}' \-]{2,40})?",
    ),
  ),
  // Said alone these are only a sigh.
  (
    Talk.tired,
    _whole(
      r'(?:aduh+|aduhai|haih+|haiz+|haish+|sigh+|ugh+|argh+|hais+|adoi+|penat|letih)',
    ),
  ),
];

final _hurts = _re(
  r"\b(?:suicid(?:e(?! squad)|al)|(?:want|going|gonna|ready|better) (?:to )?(?:die|be dead)|wanna die|wish i (?:was|were) dead|kill(?:ing)? myself|end(?:ing)? my (?:own )?life|"
  r"(?:hurt|harm|cut)(?:ing|ting)? myself|self[ -]?harm|(?:don't|dont|do not) want to (?:live|be alive|exist)|no reason to live|"
  r'bunuh diri|(?:nak|rasa nak|nk|ingin) mati(?! (?:lapar|penat|gelak|ketawa|kelaparan))|(?:tak|x) (?:nak|mahu) hidup(?: lagi)?|cederakan diri)\b',
);

/// Whether someone may be in danger. "Suicide Squad tickets 40" is a movie.
bool soundsHurt(String said) => _hurts.hasMatch(said);

/// The small talk in [said], which has no `’` and no dot at its end but keeps
/// its question mark. Null when it is something else.
Talk? readTalk(String said) {
  // "I'm broke" with a crying face and "banyak2"
  final words = said
      .replaceAll(_picture, ' ')
      .replaceAll(RegExp(r'(?<=\p{L}{3})2(?=\s|$)', unicode: true), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (words.isNotEmpty) said = words;
  if (_tail.firstMatch(said) case final m?) {
    said = said.substring(0, m.start) + (m[0]!.contains('?') ? '?' : '');
  }
  final bare = said.replaceAll('?', '').trim();
  for (final text in {said, bare, bare.replaceFirst(_ending, '').trim()}) {
    for (final (talk, pattern) in _talks) {
      if (pattern.hasMatch(text)) return talk;
    }
  }
  return null;
}

final _ending = _re('$_after\$');
final _tail = _re(r'[\s.!?~]+$');

/// Only a nod: "okie", "hahaha", or emojis and nothing else.
bool justNods(String said) =>
    _nods.hasMatch(said.replaceFirst(_tail, '')) || _pictures.hasMatch(said);

const _nod =
    r'(?:o+k+(?:ay+|ey|ie|i|e)?|ok(?:ok)+|k+|yes+|yea+h*|yep+|yup+|ya+|sure|nah+|no+|nope|ha(?:ha)+h?|hehe+|lol+|lmao+|rofl|haha+|omg+|wow+|woah|whoa|yay+|nice+|cool+|great|good|noted?|alright|'
    r'got it|i see|oh|ah+|right|true|correct|betul(?: tu)?|thanks|then|thank you|baik(?:lah)?|takpe|okla|la+h?|lor|best|power|fine|welcome|my bad|sorry|cheers|okey|okie|dokey|joking|gurau|just kidding|jk|xde hal|takde hal|orait|roger|interesting|really|damn|oops+|100%|10\/10)';
final _nods = _re('^$_nod(?:[\\s,.!]+$_nod){0,3}\$');
final _picture = _re(
  r'[\p{Extended_Pictographic}\p{Emoji_Modifier}\u{fe0f}\u{200d}]+',
);
final _pictures = _re(
  r'^(?=.*\p{Extended_Pictographic})[\p{Extended_Pictographic}\p{Emoji_Modifier}\u{fe0f}\u{200d}\s]+$',
);

const _noun =
    r"(?!(?:left|only|in|cash|ringgit|bucks|dollars|rm|sen|je|sahaja|lagi|dalam|kat|di|dekat|duit|tinggal|from|for|to|now|today|on|at|budget|saved|baki)\b)\p{L}{2,}";
const _count =
    r'(?:min(?:ute)?s?|minit|h(?:ou)?rs?|jam|sec(?:ond)?s?|saat|days?|hari|weeks?|minggu|months?|years?|tahun|yrs?|y\/?o|degrees?|percent|km|kg|kilo|grams?|cm|times|kali|people|persons?|orang|pax|steps|pages|darjah|%|biji|cawan|cups?|bungkus|pinggan|gelas|seaters?|keping|botol|bottles?|packs?|pcs|pieces?|pek|paket|plates?|helai|ekor|batang|bowls?|mangkuk|slices?|gb|mb|tb)';
final _number = _re(r'(?<![\p{L}\d.,])\d[\d,]*(?:\.\d+)?(?![\d%])');
final _notMoney = [
  // A time.
  _re(
    r'^(?!.*\b(?:paid|spent|spend|cost|price|bought|each|bayar|beli)\b).*\b(?:at|by|until|till|before|after|around) (?:1[0-2]|[1-9])(?: ?(?:am|pm|o.?clock))?$',
  ),
  _re(r'\b(?:pukul|kol|pkl) \d{1,2}(?: (?:pagi|petang|malam|tengah hari))?\b'),
  // An age.
  _re(
    r"^(?:i'm|i am|im|he's|she's|he is|she is|we're|i turned|i'm turning|i turn|turning|umur (?:aku|saya|dia)|aku|saya) (?:dah |already |umur )?\d{1,2}(?: (?:already|now|this year|tahun|years? old|tahun ni))?$",
  ),
  _re(r'\b(?:years?|months?|weeks?|days?|tahun|bulan) old\b'),
  // How many, how long, how far.
  _re('(?:^|\\s)\\d[\\d,.]* ?$_count(?=\\s|\$)'),
  _re(
    "^(?:i|we|they|he|she|there|aku|saya|kami|kita|dia)(?:'ve)? ?(?:have|has|are|is|got|ada)(?: got)? (?:about |only |like )?\\d{1,3} $_noun",
  ),
  // Which one.
  _re(
    r'(?:^|\s)(?:gate|table|seat|platform|meja|unit|block|blok|floor|tingkat|aras|level|lvl|terminal|zone|zon|lane|lorong|pump|exit|hall|dewan|row|baris|bilik|size|saiz|iphone|ipad|galaxy|pixel|windows|'
    r'episode|ep|season|musim|chapter|bab|year|std|standard|darjah|tahun|form|tingkatan|jam|due(?: on)?) (?:no\.? |number )?#?\d{1,2}(?=\s|$)',
  ),
  _re(
    r'(?:^|\s)(?:lot|bilik|hotel room|route|pin|otp|password|kata laluan) (?:no\.? |number )?#?\d+$|^(?:room|top) \d+ \p{L}|\b(?:month|bulan) (?:1[0-2]|[1-9])$',
  ),
  // "Bus no 12", but "oh no 20" puts an amount right.
  _re(
    r'(?<!(?:^|\s)(?:oh|eh|ah|uh|err?|actually|sorry|wait)) (?:no\.?|number|nombor|nmbr) #?\d+(?=\s|$)|^(?:no\.?|number|nombor) \d+ (?:bus|bas|taxi|teksi|grab|train|lrt|mrt)$',
  ),
  _re(
    r'^(?:bus|bas|rapid ?kl|rapid) \d{3}$|\bflight [a-z]{2} ?\d+$|\bron ?9[57]$|^(?:99 speed ?mart|7[ -]eleven)$',
  ),
  // For how many. "Bought lunch for 8" was paid.
  _re(
    r'^(?!.*\b(?:paid|spent|spend|cost|price|bought|got|pay|bayar|beli)\b).*\b(?:breakfast|brunch|lunch|dinner|supper|sarapan|makan|bbq|buffet|steamboat|table|meja|taxi|grab|movie|tickets?|tiket|room|bilik)\b.* ?\b(?:for|untuk) (?:10|[2-9])$',
  ),
  // "Lunch in 10"
  _re(r'^(?!.*\b(?:paid|spent|spend|bought|bayar|beli)\b).*\bin \d{1,2}$'),
  // A date.
  _re(
    r'^(?:today|hari ni|hari ini|esok|tomorrow|lusa)(?: is| tu)?(?: the)? \d{1,2}(?:hb|st|nd|rd|th)?$',
  ),
  _re(
    r'^(?:my|the|our|his|her|birthday|hari jadi|exam|wedding)\b.*\b(?:is|on|pada) (?:the )?\d{1,2}(?:st|nd|rd|th|hb)? (?:of )?(?:jan|feb|mar|mac|apr|may|mei|jun|jul|aug|ogo|ogos|sep|sept|oct|okt|nov|dec|dis)[a-z]*$',
  ),
  _re(
    r'^(?:give me|wait|test|testing|me|chapter) \d{1,3}$|^(?:2 much|4 real|4 ever|2 good)$',
  ),
];
final _pay = _re(
  r'(?:^|\s)(?:rm\s*\d|\d[\d,.]*\s*(?:rm|ringgit|myr|bucks|hengg?[ei]t|sen)\b)',
);
final _earns = _re(
  r"^(?:i |we |my |our |aku |saya )?(?:earn|make|am paid|get paid|earning|salary is|gaji (?:aku|saya|is)?|pendapatan (?:aku|saya))\s*(?:about |around |is |only |sebulan )?(?:rm ?)?\d[\d,.]*k?(?: ?(?:rm|ringgit))?(?: (?:a|per|every|each|/) ?(?:month|week|year)| monthly| sebulan)?$",
);

final _daily = _re(
  r"\b(?:limits?|had|max(?:imum)?|cap|under|below|less than|(?:no|not) more than|more than|lebih|kurang(?:kan)?|jangan|reduce|cut|budget|bajet)\b.*\d.*\b(?:(?:a|per|each|every) (?:day|week|meal|trip)|daily|weekly|sehari|seminggu|setiap (?:hari|minggu))\b|"
  r"\b(?:daily|weekly) (?:limit|budget|bajet|cap)\b.*\d|"
  r"^(?:don't|dont|do not|never|jangan) (?:let me )?(?:spend|spent|belanja|guna|makan|beli|buy|use)\b.*\d",
);

/// A limit for a day or a week, or a wish to spend less, such as "Limit lunch
/// to 10 a day". Nothing was bought.
bool wantsDaily(String said) => _daily.hasMatch(said);

/// A sentence whose number was not spent, such as "Meeting at 3".
Talk? readNumber(String said) {
  if (_earns.hasMatch(said) &&
      _re(r'\b(?:i|we|my|our|aku|saya)\b').hasMatch(said)) {
    return Talk.earns;
  }
  if (_pay.hasMatch(said)) return null;
  // "Parking 2 hours 5" was paid.
  if (_number.allMatches(said).length != 1) return null;
  return _notMoney.any((r) => r.hasMatch(said)) ? Talk.noMoney : null;
}
