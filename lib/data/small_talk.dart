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
  daily,

  /// "She paid for lunch 15"
  treated,

  /// "Save 10 a day"
  habit,

  /// "Happy new year"
  wish,

  /// "Have you eaten?"
  eaten,

  /// "Wish me luck"
  cheer,

  /// "I got a raise", "I paid off my debt"
  goodNews,

  /// "Everything is so expensive now"
  pricey,

  /// "My salary is late"
  latePay,

  /// "I regret buying that"
  regret,

  /// "Why so slow"
  slow,

  /// "Planning to buy shoes 90"
  plan,

  /// "I'm so angry"
  angry;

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
    Talk.treated => [
      tr(
        'It sounds like someone else paid, so I saved nothing. If you’ll pay them back, type it like “Owe Ali 15”.',
      ),
    ],
    Talk.habit => [
      tr(
        'I can’t save by myself yet, but you can add to a jar any time. Try “Save 10 for Holiday”.',
      ),
    ],
    Talk.wish => [tr('Thank you! Wishing you all the best too.')],
    Talk.eaten => [
      tr('I live on numbers, so I’m full! Hope you’ve had something nice.'),
    ],
    Talk.cheer => [
      tr('You’ve got this! I’m on your side.'),
      tr('Good luck! I believe in you.'),
    ],
    Talk.goodNews => [
      tr('That’s wonderful news! I’m so happy for you.'),
      tr('Congrats! You deserve it.'),
    ],
    Talk.pricey => [
      tr('I know, everything adds up these days. We’ll keep an eye on it.'),
    ],
    Talk.latePay => [
      tr('Waiting for your pay is never fun. I hope it comes in soon.'),
    ],
    Talk.regret => [
      tr('We’ve all been there. One spend doesn’t undo your good work.'),
      tr('Be gentle with yourself. Writing it down already helps.'),
    ],
    Talk.slow => [
      tr(
        'Sorry for the wait! Closing the app and opening it again often helps. If it stays slow, tell us with “Report a bug” in Settings.',
      ),
    ],
    Talk.plan => [
      tr(
        'Sounds like nothing is paid yet, so I saved nothing. Once you buy it, just type it, like “Shoes 90”.',
      ),
    ],
    Talk.angry => [
      tr(
        'I can tell you’re upset. If it was something I got wrong, type “Undo”, and I’ll take it back.',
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

/// "Tunggu jap", also while something is asked
bool pauses(String said) => _re(
  r'^(?:(?:tunggu|tggu|wait|hold on)(?: (?:jap|kejap|sekejap|sat|dulu|ya|a (?:sec|moment|minute|while|bit)|first))+|give me a (?:sec(?:ond)?|moment|minute))$',
).hasMatch(said.replaceFirst(RegExp(r'[\s.!?~]+$'), ''));

final _talks = <(Talk, RegExp)>[
  (
    Talk.here,
    _whole(
      r'(?:is )?(?:any ?(?:one|body)|sesiapa|ada orang)(?: (?:is|still|there|here|awake|home|around|up|in here|kat sini|tak|ada))+',
    ),
  ),
  (
    Talk.praise,
    _whole(
      r'(?:pa+du+|cun|ngam|perfect|mantap|terbaik|gempak|lawa)(?: (?:pa+du+|cun|ngam|perfect|mantap|terbaik|gempak|gila|sangat|betul|la|lah|bro|boss))*',
    ),
  ),
  (
    Talk.amGood,
    _whole(
      r'(?:fuh+|phew|haih|ah|wah)? ?(?:lega|relieved|what a relief)(?:nya)?(?: (?:la|gila|betul|sangat|rasa))*',
    ),
  ),
  (
    Talk.goodNews,
    _whole(
      r'(?:yay+ |finally |akhirnya )?(?:my |the )?(?:pay ?raise|raise|promotion|increment|pay rise|new job|kenaikan gaji)(?: (?:just|finally|has|is|dah))* (?:came through|went through|approved|in|here|lulus|dapat|masuk)(?: (?:ya+y+|wo+hoo+|omg|today|la))*',
    ),
  ),
  (
    Talk.proud,
    _whole(
      r'(?:yay+ |finally |akhirnya |i.?m |i am |aku |saya )*(?:under|below|within|bawah|dalam) (?:my |the )?(?:budget|bajet)(?: (?:la|lah|this month|bulan ni|now|yay+))*',
    ),
  ),
  (
    Talk.broke,
    _whole(
      r"(?:(?:i.?m|so|feeling|i feel|aku|saya|rasa) )*(?:anxious|worried|nervous|scared|risau|takut|cuak)\b[^\d]*\b(?:bank|balance|duit|gaji|payday|money|bil|bills?|account|akaun)\b[^\d]*",
    ),
  ),
  (
    Talk.upset,
    _whole(
      r'(?:pls |please )?(?:stop|quit) (?:getting|making|messing|counting)\b[^\d]*\b(?:wrong|mistakes?|up|errors?)(?: (?:pls|please|la|can))*|(?:asyik|selalu) (?:kira|catat) (?:salah|silap)[^\d]*',
    ),
  ),
  (
    Talk.pricey,
    _whole(
      r"(?:that.?s|thats|that is|it.?s|wah|wow|omg|this is)? ?(?:way |just )?(?:too much|a lot|so much|too pricey|banyaknya|mahalnya)(?: (?:huh|eh|right|kan|sia|lah|la|for (?:a |one )?\p{L}+))+|(?:that.?s|thats) (?:way )?too much",
    ),
  ),
  (
    Talk.angry,
    _whole(
      '$_im$_very(?:angry|mad|furious|pissed(?: off)?|marah|geram|bengang|bengong|panas hati|naik angin)(?:nya)?(?: (?:betul|gila|sangat|la|ni|now|dengan kau|at you|with you))*',
    ),
  ),
  (
    Talk.wish,
    _whole(
      r"(?:happy|merry|selamat|blessed) (?:new year|tahun baru(?: cina)?|christmas|xmas|krismas|hari (?:raya(?: aidil\w+| haji)?|merdeka|natal|deepavali|malaysia)|raya|eid|cny|chinese new year|deepavali|diwali|holidays?|weekend|friday|monday|birthday|hari jadi|berpuasa|ramadan|merdeka)(?: (?:to )?(?:you|u|me|kau|awak|all|semua|everyone))?|"
      r'(?:nice|good|great) to meet (?:you|u)|(?:congrats|congratulations|tahniah)',
    ),
  ),
  (
    Talk.eaten,
    _whole(
      r'(?:(?:kau|awak|you|u|ko) )?(?:dah|sudah) (?:makan|sarapan|lunch|dinner|minum|breakfast)(?: (?:ke|belum|blom|kau|awak))*\??|(?:have |did )?(?:you|u) (?:eaten|ate|eat)(?: yet| already| lunch| dinner| breakfast)?\??',
    ),
  ),
  (
    Talk.cheer,
    _whole(
      r"(?:wish|give) me luck|(?:doakan|doa untuk) (?:aku|saya)|semangat|i can do (?:it|this)|(?:aku |saya )?(?:boleh|mesti boleh) (?:buat )?(?:ni|punya)|(?:motivate|encourage) me|bagi (?:aku )?semangat|(?:i'm |i am )?(?:trying|cuba) (?:my best|hard)",
    ),
  ),
  (
    Talk.goodNews,
    _whole(
      r"(?:yay |finally |akhirnya )?(?:i |i've |we |aku |saya )?(?:just |dah |baru )*(?:got |get |dapat |been )?(?:a |the |my )*(?:promoted|promotion|raise|pay rise|new job|naik (?:gaji|pangkat)|kerja baru)|"
      r'(?:yay |finally |akhirnya )?(?:i |we |aku |saya )?(?:just |have |dah |baru )*(?:paid off|cleared|finished paying|(?:dah )?habis bayar|langsaikan) (?:(?:all|semua|my|the|our) )*(?:debts?|loans?|hutang|car loan|credit card|kad kredit)(?: (?:aku|saya|already|dah))?|(?:i am |im |i.m )?debt[ -]free|(?:dah )?bebas hutang',
    ),
  ),
  (
    Talk.pricey,
    _whole(
      r"(?:life|everything|food|makan|makanan|barang|petrol|minyak|harga(?: barang)?|things?|groceries|kopi|rent|sewa|semua(?:nya)?|it|that|that's|it's|this|kos sara hidup|cost of living)(?: is| are|'s| ni| tu| barang)?(?: (?:so|very|too|getting|really|dah|makin|sangat|semakin|more|all|now))* (?:expensive|mahal|pricey|naik|high|costly)(?:nya)?(?: (?:now|these days|nowadays|sekarang|gila|betul|sangat|la|lagi|giler|kan))*|"
      r'(?:so|too|very|damn) (?:expensive|pricey|costly)|mahal(?:nya)?(?: (?:gila|betul|sangat|giler|doh))?',
    ),
  ),
  (
    Talk.latePay,
    _whole(
      r"(?:my |the |our )?(?:salary|pay|gaji)(?: (?:aku|saya|ni|bulan ni|is|this month|asyik|selalu|always|still|masih|again))* (?:late|lambat|delayed|lewat|(?:belum|tak|x|not|hasn't|didn't|masih belum)(?: (?:yet|in|come|been|masuk|dapat|keluar|paid))+)(?: (?:late|lambat|lagi|masuk|again|in|yet|come|this month|bulan ni|sangat|betul|sedih|stress|geram|haih|aduh|sad|pulak|la))*|"
      r"(?:still )?(?:waiting for|tunggu) (?:my )?(?:salary|gaji|pay)(?: (?:masuk|lagi))*|(?:tak|x|belum|not) (?:dapat |masuk )?gaji(?: lagi)?|(?:haven't|not) (?:been |gotten )?paid yet",
    ),
  ),
  (
    Talk.regret,
    _whole(
      r"(?:i |aku |saya )?(?:really |feel |rasa |so |very )*(?:regret|menyesal|nyesal|guilty|bersalah|bad)(?: (?:about |for |after )?(?:buy(?:ing)?|bought|beli|spend(?:ing)?|belanja|shopping)\b[^\d]*)?(?: (?:la|now|sekarang))?|(?:shouldn't|should not|tak patut) (?:have )?(?:bought|buy|beli|spent)\b[^\d]*",
    ),
  ),
  (
    Talk.slow,
    _whole(
      r"(?:why |kenapa |asal |apsal )?(?:is |are )?(?:it |this |the |you |u |app |apps |ni |kau )*(?:is |are |so |very |too |a bit |app )*(?:slow|lag|lagging|laggy|lambat|lembab|hang|hanging|frozen|stuck|sangkut)(?:nya)?(?: (?:one|la|sangat|gila|betul|ni|app ni|today|app|the app))*",
    ),
  ),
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
      r'(?:so |very |damn )?(?:happy|excited|gembira|terharu|lega|relieved)(?: (?:gila|sangat|betul|today|hari ni|la|now))*|'
      "(?:i'm|i am|im|aku|saya|doing|i feel|feeling|khabar) $_very(?:good|great|fine|ok|okay|well|alright|happy|excited|baik|sihat|gembira)|"
      '(?:not bad|not too bad|khabar baik|baik|alhamdulillah)',
    ),
  ),
  (
    Talk.tired,
    _whole(
      '$_im$_very(?:tired|exhausted|sleepy|burnt? ?out|stress(?:ed)?(?: out)?|sick|unwell|worried|anxious|penat|letih|risau|sakit|demam|serabut|tension|ngantuk|mengantuk|bad|busy|sibuk)(?:nya)?'
      r'(?: (?:with|about|of|pasal|dengan|bayar|sebab)? ?(?:my |all |the )*(?:money|work|life|everything|bills?|debts?|expenses|duit|kerja|bil|hutang|kepala)(?: (?:banyak|menimbun|la|everywhere))?)?|(?:pening|sakit) (?:kepala|otak)(?: (?:fikir )?(?:bil|duit|hutang|kerja)\b[^\d]*)?|'
      r'(?:it was |had |what )?(?:a )?(?:long|bad|rough|tough|hard|tiring) day',
    ),
  ),
  (
    Talk.sad,
    _whole(
      '$_im$_very(?:sad|down|lonely|upset|heartbroken|depressed|depress|angry|mad|annoyed|frustrated|scared|afraid|takut|marah|geram|bengang|menangis|crying|sedih|kecewa|sunyi)(?:nya)?(?: (?:betul|gila|sangat|la))*(?: (?:aku|saya))?|:-?[(\\[]+|'
      r"(?:i |i've |aku |saya |just )*(?:got |get |kena |lost |been )+(?:fired|laid off|retrenched|buang(?: kerja)?|my job|the job)|(?:hilang|takde) kerja|"
      '[\u{1f494}\u{1f62d}\u{1f622}\u{1f61e}\u{1f614}\u{1f97a}\u{1f972}\u{1f63f}\u{1f979}\u{1fae0}\u{2639}\u{fe0f}\\s]+',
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
      r'(?:duit|poket) (?:(?:aku|saya) )?(?:dah |semua )?(?:habis|takde|tak ada|kering)|(?:takde|tak ada|xde) duit|habis duit|(?:my )?(?:duit|wang|gaji|money)(?: (?:aku|saya|i))?(?: (?:is|just|asyik|selalu|always|dah|cepat|all))* (?:terbang|lari|hilang|lesap|cair|habis|flies|flying|flew|gone|disappears?|vanish(?:es|ed)?|runs? away)(?: (?:lagi|again|away|mana|ke mana|entah|sekejap|je|cepat|sangat|gila|already))*|(?:takut|risau) (?:duit )?(?:tak|x) cukup(?: duit)?',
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
      r"(?:wow |so |really |your |you're )+(?:smart|clever|helpful|funny|cute|kind|sweet|pandai)|(?:good|great|nice) (?:job|work)(?: (?:bot|app|bro))?|(?:pandai|bijak|terer|hebat|power|smart|clever|kelakar|lawak|comel|bagus)(?: (?:la|gila|betul|jugak|juga|juak|sangat))* (?:kau|awak|ko)(?: ni)?|(?:pandai|bijak|terer|hebat|smart|clever|genius|cerdik)(?: (?:la|gila|betul|sangat|jugak|juga))*|"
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
      r"(?:hello+ )?ada (?:orang|sesiapa)(?: tak)?|can you (?:hear|see|read) (?:me|this)|knock[ ,]*knock|tok tok|oi+|hoi+|o+i+ (?:weh|bot|bro)|hey (?:you|u|bot)|(?:you|u) awake",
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

/// [said] without its emojis, unless it is nothing else.
String withoutPictures(String said) {
  final words = said
      .replaceAll(_picture, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return words.isEmpty ? said : words;
}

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
    _nods.hasMatch(said.replaceFirst(_tail, '')) ||
    _pictures.hasMatch(said) ||
    _smiles.hasMatch(said);

/// ":)" and "<3"
final _smiles = _re(r'^(?:[:;=]-?[)\]dp3]+|<3+|\^_*\^|[\s])+$');

const _nod =
    r'(?:o+k+(?:ay+|ey|ie|i|e)?|ok(?:ok)+|k+|yes+|yea+h*|yep+|yup+|ya+|sure|nah+|no+|nope|ha(?:ha)+h?|hehe+|lol+|lmao+|rofl|haha+|omg+|wow+|woah|whoa|yay+|nice+|cool+|great|good|noted?|alright|'
    r'got it|i see|oh|ah+|right|true|correct|betul(?: tu)?|thanks|then|thank you|baik(?:lah)?|takpe|okla|la+h?|lor|best|power|fine|welcome|my bad|sorry|cheers|okey|okie|dokey|settled?|beres|siap|done|gotcha|understood|understand|(?:dah )?faham(?: dah)?|cantik|padu|hebat|wah+|gila|giler|seriously|serious|serius|tak apa|no worries|no problem|it.?s (?:ok|okay|fine)|not now|later|nanti|got you|congrats|xd+|ngam|setel|fuyoh+|fuh+|perghh*|pergh|walao|walaweh|alamak|withdrawal|pengeluaran|joking|gurau|just kidding|jk|xde hal|takde hal|orait|roger|interesting|really|damn|oops+|100%|10\/10)';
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
    r'(?:min(?:ute)?s?|minit|h(?:ou)?rs?|jam|sec(?:ond)?s?|saat|(?:more )?days?|hari(?! (?:ni|ini|tu|itu|isnin|selasa|rabu|khamis|jumaat|sabtu|ahad)\b)|weeks?|minggu(?! (?:ni|ini|lepas|lalu)\b)|months?|years?|tahun|yrs?|y\/?o|degrees?|percent|km|kg|kilo|grams?|cm|times|kali|people|persons?|orang|pax|friends?|kawan|members?|colleagues?|guests?|kids|children|budak|adults?|dewasa|ahli|steps|pages|darjah|%|biji|cawan|cups?|bungkus|pinggan|gelas|seaters?|keping|botol|bottles?|packs?|pcs|pieces?|pek|paket|plates?|helai|ekor|batang|bowls?|mangkuk|slices?|gb|mb|tb)';
final _number = _re(r'(?<![\p{L}\d.,])\d[\d,]*(?:\.\d+)?(?![\d%])');
final _notMoney = [
  // "My train leaves 0745"
  _re(r'(?<![\d.,])0\d{3}(?!\d)'),
  _re(
    r'\b(?:leaves?|departs?|departing|arrives?|arriving|boarding|bertolak|tiba)(?: (?:at|pukul|jam))? \d{3,4}$',
  ),
  // "Grab car no JQD 8320"
  _re(
    r'\b(?:car|kereta|grab|taxi|teksi|driver|motor|van|bas|bus)\b.*\b(?:no\.?|number|nombor|plate) [a-z]{1,3} ?\d{1,4} ?[a-z]?$',
  ),
  // An age
  _re(r'^umur\b\D*\d{1,2}$'),
  _re(
    r"^(?:(?:my|our|the|little|big|first|second|sulung|bongsu|kedua) )*(?:boy|girl|son|daughter|baby|kid|child|twins?|anak|adik|abang|kakak|mak|abah|ayah|mum|mom|dad|nenek|atuk|cucu|husband|wife|suami|isteri)\b\D{0,24}\b(?:is|turns?|turned|turning|baru|dah|genap|masuk|umur) \d{1,2}(?: (?:today|now|already|this year|tomorrow|soon|hari ni|esok|tahun ni|dah|bulan))?$",
  ),
  // A number plate
  _re(r'\b(?:plate|plat)\b.*\b[a-z]{1,3} ?\d{1,4}(?: [a-z])?(?: tu| ni)?$'),
  // A time.
  _re(
    r'^(?!.*\b(?:paid|spent|spend|cost|price|bought|each|bayar|beli)\b).*\b(?:at|by|until|till|before|after|around) (?:1[0-2]|[1-9])(?: ?(?:am|pm|o.?clock))?$',
  ),
  _re(r'\b(?:pukul|kol|pkl) \d{1,2}(?: (?:pagi|petang|malam|tengah hari))?\b'),
  // Numbers that belong to a person or a thing
  _re(
    r'^(?:(?:my|no|nombor|number|aku|saya|kereta|car|motor|the) )*(?:plate|plat|passport|pasport|ic|postcode|poskod|address|alamat|temperature|suhu|weight|berat|height|tinggi)(?: (?:number|no|nombor|is|aku|saya|kereta|car|\p{L}{1,3}))* \p{L}{0,3}\d+$|'
    r'\b(?:phone|telefon|tel|hp) (?:number|no|nombor)\b.*\d|(?<!\d)01\d{8,9}(?!\d)',
  ),
  _re(
    r'^(?:my |the )?(?:birthday|bday|hari jadi|tarikh|date|anniversary)\b.* \d{1,2}(?:st|nd|rd|th|hb|(?: of)? (?:jan|feb|mar|mac|apr|may|mei|jun|jul|aug|ogo|sep|oct|okt|nov|dec|dis)[a-z]*)$|^(?:tarikh|date) \d{1,2}$|^(?:year|tahun) 20\d\d$|^umur \d{1,2}$|'
    r'^(?:one|the other|satu lagi|another one|he|she|dia|anak)(?: (?:is|tu))? \d{1,2}$',
  ),
  // A time or a date
  _re(
    r'(?:^|\s)(?:1[0-2]|[1-9])(?:[:.]\d\d)? ?(?:pagi|petang|malam|tengah ?hari|subuh)\b(?! (?:tadi|ni|ini|semalam|esok))',
  ),
  _re(
    r'^(?:gaji|salary|bil|bills?|sewa|rent|loan|exam|meeting|due|payday)\b.*\b\d{1,2}(?:hb|st|nd|rd|th)$',
  ),
  _re(
    r'\b(?:nombor|number) (?:rumah|house|bilik|kereta|kad|telefon|akaun|account|pekerja|matrik) \d+$',
  ),
  _re(r'\b(?:with|dengan|dgn|sama) \d{1,2} \p{L}{2,}'),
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

/// "She paid for lunch 15": somebody else's money.
bool someoneElsePaid(String said) => _re(
  r'^(?:he|she|they|dia|diorang)(?: (?:has|just|dah|sudah|yang|already))* (?:paid|pays|bayar|bayarkan|belanja|treated|bought)(?! (?:me back|back|balik|me (?:rm ?)?\d|aku (?:rm ?)?\d|saya (?:rm ?)?\d|(?:rm ?)?\d)).*\d|'
  // "Kawan belanja lunch 12", "Ali treated me lunch 12"
  '^$_someone (?:paid|bayar|bayarkan|belanja|treated)(?: (?:for|me|us|aku|saya|kami))* (?!(?:back|balik|me|us|aku|saya|kami|for|rm)\\b|\\d).*\\d|'
  r'^[a-z]+ (?:treated (?:me|us)|belanja (?:aku|saya|kami))\b(?! (?:rm ?)?\d).*\d',
).hasMatch(said);

/// "Kawan bayar", right after a spend was written down.
bool someonePaidThat(String said) => _re(
  '^(?:(?:eh|oh|oops|alamak|sorry|salah|no|actually|sebenarnya)[, ]+)*(?:$_someone|he|she|they|dia|diorang) (?:paid|bayar|bayarkan|belanja|treated)(?: (?:for|me|us|it|that|aku|saya|kami|tu))*\$',
).hasMatch(said);

const _someone =
    '(?:my |a )?(?:friends?|kawan|member|bro|boss|bos|mak|mama|mum|mom|ibu|abah|ayah|papa|dad|father|mother|nenek|atuk|abang|kakak|kak|adik|brother|sister|company|office|ofis|client)(?: (?:aku|saya|tu|dah|just|has))*';

/// "Save RM 10 a day" or "RM 10 sehari", a habit rather than a record.
bool wantsHabit(String said) => _re(
  r'^(?:(?:i |i want to |aku |saya |nak |aku nak |can i )*(?:save|saving|simpan|menabung|tabung) )?(?:rm ?)?\d[\d.,]*(?: ?(?:rm|ringgit))? (?:(?:a|per|each|every|setiap) (?:day|week|month|hari|minggu|bulan)|daily|weekly|monthly|sehari|seminggu|sebulan)$',
).hasMatch(said);

/// A sentence whose number was not spent, such as "Meeting at 3".
Talk? readNumber(String said) {
  if (_earns.hasMatch(said) &&
      _re(r'\b(?:i|we|my|our|aku|saya)\b').hasMatch(said)) {
    return Talk.earns;
  }
  if (_pay.hasMatch(said)) return null;
  // "Tomorrow 9am", "sale 50% off", "salary on the 28th"
  if (_re(
    r'^\D*\d{1,3}(?:[:.]\d\d)? ?(?:am|pm|%)(?: off| discount| diskaun)?$|'
    r'^(?:gaji|salary|sewa|rent|bil|bills?|exam|meeting|payday)\b\D*\d{1,2}(?:hb|st|nd|rd|th)$|^buy \d free \d$',
  ).hasMatch(said)) {
    return Talk.noMoney;
  }
  // "Appointment at 10:30"
  if (_re(
    r'^\D*(?<!\d)[012]?\d:[0-5]\d(?: ?(?:am|pm|pagi|petang|malam))?$',
  ).hasMatch(said)) {
    return Talk.noMoney;
  }
  // "Parking 2 hours 5" was paid.
  if (_number.allMatches(said).length != 1) return null;
  return _notMoney.any((r) => r.hasMatch(said)) ? Talk.noMoney : null;
}

final _guesses = <(Talk, RegExp)>[
  (Talk.night, _re(r'\b(?:tidur|tido|sleep|bedtime|nighty)\b')),
  (Talk.bye, _re(r'\b(?:take care|goodbye|bye|chow|chiao|jaga diri)\b')),
  (
    Talk.overspent,
    _re(
      r'\b(?:sp[ea]nd|spent|spending|belanja|shopping) (?:so|too|way too|terlalu|banyak|macam) ?(?:much|banyak|sangat|gila|air)?\b|\b(?:boros|membazir|overspen[dt])\b',
    ),
  ),
  (
    Talk.broke,
    _re(
      r'\b(?:koyak|broke|pokai|sengkek|kopak|duit (?:dah )?habis|habis duit|takde duit|tak ?ada duit|no money|tak cukup duit|dompet (?:nangis|kosong|menangis|kering))\b',
    ),
  ),
  (
    Talk.sad,
    _re(
      r"\b(?:nangis|menangis|cry(?:ing)?|sedih\w*|sad|kecewa|annoying|annoyed|angry|marah|geram|bengang|heart ?broken|break ?up|putus cinta|nervous|worried|scared|lonely|kena marah|sakit hati|i hate|rindu|miss (?:my|him|her|home)|homesick)\b",
    ),
  ),
  (
    Talk.tired,
    _re(
      r'\b(?:stress\w*|penat\w*|tired|letih\w*|exhausted|busy|sibuk|pening|burn(?:t|ed)? ?out|overtime|tak larat|serabut)\b',
    ),
  ),
  (
    Talk.tips,
    _re(
      r"\b(?:kurangkan (?:belanja|spending)|(?:spend|belanja) (?:less|kurang)|cut (?:down|my spending)|tak (?:pandai|reti) (?:simpan|jimat|save|urus)|(?:how|macam mana|cara|nak) .*(?:jimat|save money|urus duit|manage money))\b",
    ),
  ),
  (
    Talk.proud,
    _re(
      r'\b(?:jimat|berjimat|bangga|proud|berjaya|did (?:well|good|great)|saved (?:some|more|a lot|so much|money))\b',
    ),
  ),
  (
    Talk.upset,
    _re(
      r'\b(?:kau|awak|you|u|app|bot)\b.*\b(?:bodoh|teruk|useless|bad|stupid|dumb|worst|sucks?|lembab|rubbish|sampah|salah|wrong)\b',
    ),
  ),
  (
    Talk.praise,
    _re(
      r'\b(?:kau|awak|you|u|app|bot)\b.*\b(?:baik|best|terbaik|bagus|good|great|awesome|amazing|helpful|comel|cute|pandai|smart|funny|lawak|nice|cool|hebat|love)\b|\b(?:bagus|terbaik|best|power|mantap|padu|gempak) (?:betul |la |gila )*(?:app|bot|kau)\b',
    ),
  ),
  (
    Talk.cheer,
    _re(
      r'\b(?:exams?|interview|test esok|temuduga|spm|presentation|doakan|good luck|wish me)\b',
    ),
  ),
  (
    Talk.lost,
    _re(
      r'\b(?:ajar|teach|show me|tunjuk(?:kan)?)\b.*\b(?:aku|saya|me|guna|how)\b|\b(?:how|macam mana|cara)\b.*\b(?:use you|use this|guna|start|mula)\b|\b(?:what (?:should|do) i do|apa patut|buat dulu|tak (?:tahu|tau) (?:nak|macam|cara))\b',
    ),
  ),
  (
    Talk.here,
    _re(
      r"^(?:i.?m back|im back|(?:aku|saya) (?:dah )?balik|(?:you|u) there\b.*|ada tak)",
    ),
  ),
  (Talk.howAreYou, _re(r'^(?:ape? ?cer(?:ita)?|apa cer|what.?s up|how.?s)\b')),
];
final _notSo = _re(
  r"\b(?:not|tak|x|bukan|never|no longer|don't|didn't|isn't)\s+(?:so |very |that |too )?$",
);

/// The small talk that [said] is most likely about, going by one telling word.
/// Only for what nothing else could read.
Talk? guessTalk(String said) {
  if (RegExp(r'\d').hasMatch(said)) return null;
  for (final (talk, pattern) in _guesses) {
    final m = pattern.firstMatch(said);
    // "Not sad" is not sad.
    if (m != null && !_notSo.hasMatch(said.substring(0, m.start))) return talk;
  }
  return null;
}

/// Whether [said] is a wish or a question to the app that has nothing to do
/// with money. Only for what nothing else could read.
bool chatsOff(String said) =>
    !RegExp(r'\d').hasMatch(said) &&
    _re(
      r'^(?:kau|awak|you|u|korang|do you|can you|could you|will you|would you|boleh (?:tak )?(?:kau|awak)|tolong|please|pls|marry|kiss|cerita|tell|sing|dance|let.?s|jom|apa maksud|maksud|meaning of|define|explain|kenapa|why|bila|when|siapa|who)\b.*\s\S',
    ).hasMatch(said);
