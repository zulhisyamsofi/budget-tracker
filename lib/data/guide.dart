import 'language.dart';

/// Where an answer in the chat can lead with a tap.
enum Spot {
  history,
  wallets,
  owed,
  savings,
  family,
  categories,
  budgets,
  backup,
  restore,
  import,
  language,
  settings,
  tour,
  about,
  questions,
  bug,
}

/// A question about the app that the chat can answer. [name] is saved.
enum Guide {
  // What is asked with the most telling words comes first: the first that
  // fits is the answer.
  erase([
    _delete,
    r'everything|all (?:my |the |of )*(?:data|records?|spend\w*)|'
        r'my data|semua|the app|this app|start over',
  ], go: Spot.settings),
  tour([
    r'tutorials?|walk ?through|guide|show me around|how to use|'
        r'(?:how (?:do|does|can|to) (?:i |we |you )?(?:use )?(?:it|this|this app|the app|this work)(?: work)?$)|'
        r'how (?:do|can|should) i (?:start|begin)$|get(?:ting)? started|'
        r'cara (?:guna|pakai)|(?:guna|pakai) (?:app|aplikasi)',
  ], go: Spot.tour),
  who([
    r'who are you|what are you|who is this|your name|siapa (?:kau|awak|ni|anda)|(?:kau|awak) (?:ni )?siapa|'
        r'are you (?:a |an )?(?:real|human|bot|robot|ai|person|chatgpt|claude)\b.*',
  ]),
  // What it can't do yet.
  photo([
    r'receipts?|photos?|pictures?|scan\w*|camera|voice|resit|gambar|suara',
  ]),
  export([
    r'exports?|exporting|excel|csv|spreadsheets?|google sheets?|pdf|print|eksport',
  ], go: Spot.backup),
  import([
    r'imports?|importing|spendee|money manager|(?:another|other|old|previous) (?:budget |money |expense )?apps?|'
        r'(?:app|aplikasi) lain',
  ], go: Spot.import),
  newPhone([
    r'(?:lost|lose|broke|new|change|changing|another|switch|different|second|two|other) (?:my |to |a |the |new |another )*(?:phones?|devices?|tablet)|'
        r'restor\w*|recover\w*|get (?:my )?(?:data|records) back|'
        r'(?:telefon|phone|fon) (?:baru|baharu|lain|hilang|rosak)|(?:hilang|tukar) (?:telefon|phone|fon)|pulihkan',
  ], go: Spot.restore),
  backup([
    r'back ?ups?|backing up|sandaran|save (?:all )?my (?:data|records)|'
        r'(?:lose|losing) (?:my |all )*(?:data|records)',
  ], go: Spot.backup),
  bank([
    r'connect\w*|link(?:ed|ing)?|sync\w*|log ?in to|sambung\w*|automatic(?:ally)?|auto',
    r'banks?|maybank|cimb|accounts?|akaun|cards?|tng|grab|transactions?|spend\w*|expenses?',
  ]),
  account([
    r'sign ?up|sign ?in|log ?in|log ?out|register|(?:need|make|create|have|need an) (?:an? )?(?:account|email)$|'
        r'daftar',
  ]),
  lock([
    r'(?:pin|pass ?code|password|finger ?print|face ?id|biometrics?)|'
        r'lock (?:the |this |my )*(?:app|it)|kunci (?:app|aplikasi)|kata laluan',
  ]),
  language([
    r'languages?|malay|melayu|english|inggeris|bahasa|chinese|tamil|mandarin',
  ], go: Spot.language),
  currency([
    r'currenc(?:y|ies)|dollars?|usd|sgd|euros?|baht|rupiah|mata wang|ringgit',
  ]),
  look([
    r'themes?|dark|light mode|colou?rs?|layouts?|grid|appearance|background|'
        r'warna|tema|gelap|paparan',
  ], go: Spot.settings),
  hide([
    r'hide|hiding|unhide|cover|secret|sorok\w*|sembunyi\w*',
    r'amounts?|balances?|wallets?|money|numbers?|jumlah|baki|duit|dompet|it',
  ], go: Spot.wallets),

  // Family.
  leaveFamily([_family, r'leave|leaving|quit|exit|keluar'], go: Spot.family),
  removeMember([
    r'famil(?:y|ies)|keluarga|members?|ahli',
    '$_delete|kick(?: out)?|keluarkan',
  ], go: Spot.family),
  familySees([
    '$_family|they|dia|she|he',
    r'see|sees|know|knows|private|privacy|visible|look at|nampak|tengok|tahu|peribadi',
  ]),
  join(
    [
      r'join\w*|accept|sertai|masuk|have|got|enter|use|ada|dapat',
      r'famil(?:y|ies)|keluarga|invit(?:e|es|ation|ations|ed)|jemputan',
    ],
    not: 'set ?up|start|create|make',
    go: Spot.family,
  ),
  // "Share the bill" is no family.
  split([
    r'split\w*|share|sharing|shared|divide|bahagi\w*|kongsi|belah',
    r'bills?|dinner|lunch|meals?|costs?|bil|makan|friends?|kawan|spend\w*|expenses?|it',
  ], not: _family),
  family([
    '$_family|invit(?:e|es|ing|ation)|jemput\\w*|together|someone|sama-sama',
    r'set\w*|start\w*|creat\w*|make|add\w*|invit\w*|shar\w*|join|use|using|work|works|find|open|go|see|'
        r'where|mana|get|have|buat|mula\w*|tambah|jemput\w*|kongsi|guna|budget|bajet|app|is',
  ], go: Spot.family),

  // Categories.
  removeCategory([_category, _delete], go: Spot.categories),
  renameCategory([_category, r'rename|name|nama'], go: Spot.categories),
  moveCategory([
    r'category|kategori|catagory',
    '$_edit|move|moving|wrong|salah|silap|pindah\\w*|pick|choose|different|another category|pilih',
  ], not: r'names?|nama|edit (?:semua )?kategori'),
  editCategories([_category, _edit], go: Spot.categories),
  addCategory(
    [
      _category,
      '$_add|own|custom|more|lagi|sendiri|limit|many|where|mana|see|find|view|tengok|have',
    ],
    run: 'newCategory',
    go: Spot.categories,
  ),

  // Savings.
  takeSavings([
    _savings,
    r'withdraw\w*|take|taking|use|using|spend|empty|remove money|get|keluar\w*|ambil|guna|kosongkan',
  ], go: Spot.savings),
  editSavings([_savings, '$_edit|$_delete|rename'], go: Spot.savings),
  fillSavings(
    [
      _savings,
      r'money|pour|put|fill|deposit|transfer|top ?up|(?:to|into) (?:my|the|a|it)|duit|isi|masuk\w*',
    ],
    not: 'start\\w*|sav(?:e|ing) money|simpan duit|set ?up|creat\\w*',
    go: Spot.savings,
  ),
  savings(
    [
      _savings,
      '$_add|save|work|works|use|where|mana|find|see|track|open|see|tengok|is|are|simpan|nak',
    ],
    run: 'newJar',
    go: Spot.savings,
  ),

  // Money owed and pay later.
  payLater([
    r'pay ?later|credit cards?|kad kredit|bnpl|atome|shopee ?pay ?later',
  ], go: Spot.wallets),
  settle([
    r'(?:pay|pays|paid|paying|bayar) (?:\w+ )?(?:back|balik)|settle\w*|langsai\w*|repay\w*|repaid|'
        '(?:$_delete|clear|close|bayar|pay|paid) (?:\\w+ )*(?:debts?|loans?|hutang)|'
        r'(?:debts?|loans?|hutang) (?:\w+ )*(?:paid|settled|done|cleared|bayar|dibayar|langsai)',
  ], go: Spot.owed),
  lend(
    [
      r'owes?|owed|owing|debts?|hutang|berhutang|lent|lend|lending|borrow\w*|loans?|pinjam\w*',
      '$_add|$_note|lend|lent|borrow\\w*|loans?|pinjam\\w*|see|find|where|mana|work|works|tengok',
    ],
    not: 'how much|berapa|^who|^siapa|siapa hutang|(?:see|tell|check|know) who',
    go: Spot.owed,
  ),

  // Wallets.
  walletDay([
    r'wallets?|balances?|dompet|baki',
    r'past|last|yesterday|another day|other day|before|previous|old|history|semalam|lepas|dulu|hari lain',
  ], go: Spot.wallets),
  otherWallet([
    r'wallets?|dompet|cash|tunai|paid (?:from|with|by)|bayar (?:guna|dari|dengan)',
    r'which|different|another|other|choose|pick|select|switch|chang\w*|from|with|use|using|paid|pay|lain|pilih|tukar\w*|guna|ubah',
  ], not: '$_add|balances?|amounts?|jumlah|baki|names?'),
  fixWallet([
    r'wallets?|balances?|dompet|baki|bank|cash|tunai|akaun|accounts?',
    '$_edit|$_delete|wrong|incorrect|negative|minus|below|not right|rename|salah|negatif|different|doesn.?t match|not match',
  ], go: Spot.wallets),
  moveMoney([
    r'mov(?:e|ing)|transfer\w*|withdr\w*|atm|pindah\w*|top ?up|keluarkan',
    r'money|cash|wallets?|banks?|duit|tunai|dompet|between|antara|atm|tng|e-?wallet|transfers?',
  ], go: Spot.wallets),
  addWallet(
    [
      r'wallets?|dompet|banks?|accounts?|akaun|cash|tunai|e-?wallets?|tng',
      '$_add|more|many|where|mana|find|see|open|tengok',
    ],
    run: 'newWallet',
    go: Spot.wallets,
  ),
  income(
    [
      r'salary|salaries|gaji|income|pendapatan|bonus|refunds?|allowance|elaun|payday|pay ?check|'
          r'money in|money i (?:got|get|receive|received)|duit masuk',
    ],
    not: r'reset|how much|berapa|budgets?|bajet',
    go: Spot.wallets,
  ),

  // Budgets.
  newMonth([
    r'reset\w*|new month|next month|month (?:ends?|is over|finish\w*|starts?)|end of (?:the )?month|rolls? ?over|'
        r'carr(?:y|ies)|left ?overs?|payday|gaji|1st|first of|hujung bulan|bulan (?:baru|depan|habis)|habis bulan',
  ]),
  budget([
    r'budgets?|bajet|budjet|limits?|had',
    '$_add|$_edit|$_delete|put|where|mana|see|find|work|works|naik\\w*|turun\\w*|letak|increase|raise|lower|more|tengok',
  ], go: Spot.budgets),
  bigNumber([
    r'(?:big |top |large )number|number (?:at|on) (?:the )?top|number (?:mean|above)|nombor (?:besar|kat atas)|'
        r'left for$|left for.* mean',
  ]),
  bills([
    r'recurring|subscriptions?|repeat\w*|remind\w*|notif\w*|due|ingatkan|peringatan|every month|monthly|setiap bulan|'
        r'(?:bills?|bil)',
  ], not: 'left|unpaid|still|belum|lagi'),

  // Spends.
  otherDay([
    '$_add|$_note|missed|forgot|lupa',
    r'yesterday|another day|other day|different day|past|old|older|earlier|previous|last (?:week|month|night)|'
        r'forgot|missed|semalam|hari lain|lepas|lupa|tertinggal|backdate|days? ago',
  ], not: 'how much|berapa|see|view|find|tengok|search'),
  editSpend(
    [
      '$_edit|wrong|mistake|salah|silap|typo',
      '$_spend|amounts?|prices?|dates?|day|messages?|chats?|names?|it|that|this|one|something|harga|jumlah|tarikh|tu|mistake|typo|typed|i made',
    ],
    not: 'app|settings|password|email',
    go: Spot.history,
  ),
  deleteSpend([
    _delete,
    '$_spend|messages?|chats?|it|that|this|last|undo|one|something|tu|yang|mesej',
  ], go: Spot.history),
  history(
    [
      'history|sejarah|histor\\w*|(?:$_old) (?:\\w+ )?(?:$_spend|chats?|messages?|months?|ones?|records?)|'
          '(?:$_spend|chats?|messages?|records?) (?:\\w+ )?(?:$_old|before)|'
          '(?:see|view|find|look at|check|show|open|search|look for|tengok|cari|(?<!macam |mcm )mana|where) (?:\\w+ )*(?:$_spend|records?|chats?|messages?)|'
          r'look back|search|cari|last month|bulan lepas',
    ],
    not: 'how much|berapa',
    go: Spot.history,
  ),
  addSpend(['$_add|$_note|use|start|key in', '$_spend|something|purchases?']),

  // The app itself.
  update([
    r'updat\w*|new(?:est)? version|latest version|versions?|kemas ?kini|versi',
  ], go: Spot.about),
  report([
    r'bugs?|problems?|report\w*|feedback|contact|support|not working|doesn.?t work|crash\w*|developer|suggest\w*|'
        r'masalah|lapor\w*|cadangan',
  ], go: Spot.bug),
  safe([
    r'safe|secure|private|privacy|stored?|stores|saved online|server|cloud|hack\w*|who can see|see my|'
        r'track me|(?:my |the )(?:data|information)|encrypt\w*|selamat|privasi|data (?:saya|aku)',
  ], go: Spot.about),
  offline([
    r'offline|internet|wi-?fi|without (?:data|connection)|(?:mobile )?data connection|line|online',
  ]),
  free([
    r'free|percuma|ads?|iklan|premium|subscribe|'
        r'(?:app|this|it) cost|(?:pay|bayar) (?:for |to use |untuk |ke )?(?:this|the|it|app|guna)',
  ]),
  settings([r'settings?|tetapan|setup'], go: Spot.settings);

  const Guide(this._all, {String not = '', this.run, this.go}) : _not = not;

  /// Lists of words. A question has one of each.
  final List<String> _all;

  /// Words that no question about this has.
  final String _not;

  /// The name of what can be done right here, see `Do`.
  final String? run;
  final Spot? go;

  static final _patterns = {
    for (final g in values)
      g: (
        all: [for (final words in g._all) _words(words)],
        not: g._not.isEmpty ? null : _words(g._not),
      ),
  };

  bool _fits(String said) {
    final (:all, :not) = _patterns[this]!;
    return all.every((r) => r.hasMatch(said)) &&
        !(not?.hasMatch(said) ?? false);
  }
}

RegExp _words(String words) =>
    RegExp('(?<![\\w-])(?:$words)(?![\\w-])', caseSensitive: false);

const _category = r'categor\w*|catagor\w*|cateogr\w*|categry|kategori';
const _spend =
    r'spend\w*|spent|expen[sc]\w*|records?|entr(?:y|ies)|transactions?|purchases?|belanja|perbelanjaan|'
    r'rekod|transaksi|lunch|dinner|coffee';
const _savings =
    r'savings?|jars?|goals?|tabung|simpanan|save (?:up|for|money)|nak simpan|simpan duit|menabung';
const _family =
    r'famil(?:y|ies)|wife|husband|spouse|partner|girlfriend|boyfriend|keluarga|isteri|suami|bini|laki|'
    r'household|kids?|parents?|mom|dad|other people|someone else|orang lain|members?|ahli';
const _add =
    r'add\w*|creat\w*|make|making|new|set ?up|setting up|set|start\w*|open|insert|put in|buat|tambah\w*|cipta|mula\w*';
const _edit =
    r'edit\w*|chang\w*|fix\w*|correct\w*|updat\w*|modify|adjust|tukar\w*|ubah|betulkan|edit';
const _delete =
    r'delet\w*|remov\w*|undo|cancel\w*|eras\w*|clear|reset|get rid of|padam\w*|buang\w*|hapus\w*|batal\w*';
const _note =
    r'record|recording|write|log|logging|enter|track|tracking|note|key in|put|input|insert|catat\w*|rekod|rekodkan|tulis|masuk\w*';
const _old =
    r'past|old|older|previous|earlier|all my|all|lama|lepas|dulu|semua';

RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false);

final _before = _re(
  r"^(?:(?:hi|hey|hello|hai|please|pls|tolong|bro|bot|eh|and|then|also|so|but|ok|okay|hmm+|um+|sorry|"
  r"i want to know|i wonder|tell me|just wondering|may i ask|excuse me|nak tanya|tanya)[\s,]+)+",
);

/// Starts like a question. "Can you delete lunch" is asked to be done.
final _asks = _re(
  r"^(?:how(?! (?:much|many)\b(?! (?:does (?:this app|the app|it|this) cost|(?:\w+ )?(?:categories|wallets|jars|people|members) can)))|how's|"
  r"where(?:'s|s)?|why|what(?:'s|s)?|when|who(?:'s|s)?|which|can (?:i|we|my|they|the|this|it|someone|others)|could i|"
  r'can (?:you|u) (?:connect|link|sync|read|scan|export|import|remind|work|see|speak|hear|track|automatically|split)|'
  r'is|are|am i|does|do (?:i|we|you|u|they|my)|did|will|should i|may i|'
  r"i (?:lost|forgot|have (?:a|an) (?:invite|question|problem)|can'?t|cannot|don'?t know|broke|changed|got a new)|"
  r'(?:macam|mcm) ?mana|camne|cemana|camana|macamana|bagaimana|(?:di|kat|dekat) ?mana|mana|kenapa|bila|apa|siapa|adakah|'
  r'boleh(?:kah| ke| tak)?|ada|cara|'
  r'(?:telefon|phone|fon) (?:(?:aku|saya|ni) )*(?:hilang|rosak)|'
  r'(?:my )?(?:family|keluarga|partner|wife|husband|isteri|suami) (?:(?:aku|saya) )?(?:boleh|can|nampak))\b|'
  // "App ni free ke?"
  r'^(?:kena|perlu|app|aplikasi|data|rekod)\b.* ke(?: (?:app |aplikasi )?(?:ni|guna))?$|'
  // "Credit card boleh?", "dark mode where"
  r'^(?:[\w-]+ ){1,3}(?:boleh(?: ke| tak)?|where|kat mana|di mana|mana|how)$|'
  // "It picked the wrong one, how do I change it?"
  r'^.*[,;] ?(?:how (?:do|can|to)|where|can i|what do|(?:macam|mcm) ?mana|camne)\b',
);

/// So clearly a question that it can't be a spend.
final _surely = _re(
  r"^(?:how(?:'s| (?:do|does|can|to|is|are|come|will|should))|where(?:'s|s| (?:is|are|can|do|does|did))|why|"
  r"what(?:'s|s| (?:is|are|does|do|happens|if|about|will|can))|when(?:'s| (?:do|does|is|will|did|can))|who(?:'s| \w+)|"
  r'can (?:i|we|my|they|it|this)|could i|do (?:i|you|u|we)|does|is (?:it|this|there|my|the)|are (?:you|there|my)|should i|'
  r'(?:macam|mcm) ?mana|camne|cemana|macamana|bagaimana|(?:di|kat|dekat) ?mana|kenapa|adakah|boleh ke|siapa \w+)\b',
);

/// Said without a question word.
final _bare = {
  Guide.family: _re(
    r"^(?:set ?up|start|create|make|new|add|invite|jemput|tambah|buat|mulakan)\s+(?:(?:a|an|my|our|the|new|satu)\s+)*"
    r'(?:family|keluarga|wife|husband|partner|spouse|member|isteri|suami|ahli)(?:\s+(?:budget|sharing|group|members?|bajet|baru))?$',
  ),
  Guide.join: _re(
    r'^(?:join|sertai)\s+(?:(?:a|my|the)\s+)*(?:family|keluarga)$',
  ),
  Guide.history: _re(
    r'^(?:(?:show|open|see|view|tunjuk|buka|tengok)\s+(?:me |the |my )*)?(?:history|sejarah|'
    r'(?:past|old|older|previous) (?:spend\w*|expenses?|records?|transactions?|months?)|(?:belanja|rekod) (?:lama|lepas))(?: (?:screen|page))?$',
  ),
  Guide.language: _re(
    r'^(?:in |dalam )?(?:english|malay|melayu|bahasa melayu|bahasa inggeris|inggeris|bm|bi)$|'
    r'^(?:change|switch|set|use|tukar|ubah|pakai|guna)\b.*\b(?:language|bahasa|malay|melayu|english|inggeris)$',
  ),
  Guide.look: _re(
    r'^(?:change|switch|turn|set|use|tukar|ubah|pakai)\b.*\b(?:dark(?: mode)?|light mode|theme|tema|colou?rs?|warna|layout)(?: on)?$',
  ),
  Guide.settings: _re(
    r'^(?:(?:open|go to|show|buka) )?(?:the |my )?(?:settings|tetapan)$',
  ),
  Guide.export: _re(r'^export(?: my (?:data|records|spendings?))?$'),
  Guide.backup: _re(r'^(?:back ?up|sandaran)(?: my (?:data|records))?$'),
  Guide.editCategories: _re(
    r'^(?:(?:show|see|view|list|tunjuk|tengok|senarai) )(?:me )?(?:all )?(?:my |the )?(?:categories|kategori)(?: (?:aku|saya))?$',
  ),
  Guide.split: _re(
    r'^split (?:(?:it|this|that|the bill|bill|lunch|dinner|equally|evenly|half) ?)+(?:(?:with|dengan) .+)?$|^bahagi dua(?: dengan .+)?$',
  ),
  Guide.newPhone: _re(
    r'^(?:i )?(?:lost|forgot|lupa|hilang) (?:my |the )?(?:backup )?(?:code|kod)$|^restore(?: my (?:data|records))?$',
  ),
  Guide.tour: _re(
    r'^(?:(?:please |can you )?(?:play |replay |show )?(?:me )?(?:the )?(?:tutorial|guide|walk ?through)(?: again)?|'
    r'(?:please |can you )?show me around(?: again)?|tunjuk(?:kan)? cara guna(?: lagi| semula)?)$',
  ),
};

/// The question about the app in [said]. Null when it is none.
Guide? readGuide(String said) {
  final text = said.replaceFirst(_before, '');
  for (final MapEntry(:key, :value) in _bare.entries) {
    if (value.hasMatch(text)) return key;
  }
  return _asks.hasMatch(text)
      ? Guide.values.where((g) => g._fits(text)).firstOrNull
      : null;
}

/// Whether [said] is a question for sure, also when nobody knows the answer.
bool surelyAsks(String said) {
  final text = said.replaceFirst(_before, '');
  return _surely.hasMatch(text) && text.split(' ').length > 2;
}

/// Talk that no budget app is for, also without a question word.
final _idle = _re(
  r"^(?:tell me (?:a|an|about|something)|sing|write (?:me )?(?:a|an)|translate|recommend|explain|play (?:me|some|a)|"
  r"let'?s (?:talk|chat)|call me|wake me|order (?:me|some|a)|book (?:me|a)|cerita(?:kan)?(?: (?:aku|kat aku))? (?:lawak|jenaka|kisah|sesuatu)|buat lawak|nyanyi)\b(?=.* )",
);

/// Other things that a chatbot is asked for.
final _elsewhere = RegExp(
  r'^(?:what(?: is|.s)? (?:the )?time(?: is it)?(?: now)?|pukul berapa(?: sekarang)?|(?:how is |hows )?(?:the )?weather\b.*|cuaca\b.*|(?:hari ni )?(?:nak )?hujan(?: ke| tak)?|'
  r'(?:boleh |can you )?translate\b.*|terjemah\w*\b.*|.+ in (?:french|english|malay|chinese|mandarin|tamil|japanese|korean|arabic|spanish)|'
  r'(?:nak |bagi |give me )?(?:nombor (?:toto|ekor|4d)|toto numbers?|4d numbers?|lottery numbers?)|'
  r'(?:order|book|call|find|get|play|buy|send) .+ (?:for me|pls|please|untuk aku|untuk saya)|(?:write|do|finish|buat) (?:me )?(?:my |a |an )(?:assignment|homework|essay|poem|resume|email|song|letter)|buat(?:kan)? (?:assignment|homework|kerja rumah)\b.*|'
  r'(?:jom|let.?s) (?:lepak|hang ?out|chill|chat|sembang|main)|knock knock joke|'
  r'(?:(?:nak |ada |bagi |cari |give me |find |any )*(?:resepi|resipi|recipes?)(?: (?:for|untuk|of))?|macam mana (?:nak )?masak|how (?:to|do i) (?:cook|bake)|(?:nak )?masak apa) ?.*|'
  r'(?:(?:tolong |boleh |can you |please )*(?:buat(?:kan)?|tulis(?:kan)?|karang(?:kan)?|write|compose|make|draft)(?: (?:me|aku|saya|satu|a|an|sikit|some))* (?:pantun|sajak|puisi|cerita|karangan|surat|lagu|caption|poems?|poetry|stor(?:y|ies)|essay|letter|email|songs?|jokes?|rap)\b.*)|'
  r'(?:solve|kira(?:kan)?) (?:this |my )?(?:math|maths|homework|soalan matematik)|(?:what is |what.?s |berapa )?\d+ ?[x*+/] ?\d+(?: ?=)? ?(?:berapa|equals?|\?)*|'
  r'(?:siapa|who is|who.?s|apa itu|what is a) (?!hutang|owe|yang|berhutang|kau|awak|you|this|that|your|my|the (?:maker|owner|developer))\p{L}+(?: \p{L}+)?|'
  r'(?:the |latest |any )?(?:news|berita)(?: (?:today|hari ni|hari ini|terkini|semasa))?|(?:play|pasang|mainkan|put on) (?:some )?(?:music|lagu|songs?|spotify|video|youtube)\b.*|'
  r'(?:set|pasang|buat) (?:an? )?(?:alarm|timer|jam loceng)\b.*|(?:remind me|ingatkan (?:aku|saya))(?!.*\b(?:bills?|bil|bayar|pay)\b).*|(?:open|buka) (?:whatsapp|youtube|tiktok|instagram|facebook|google|shopee|lazada|camera|maps?)|'
  r'(?:call|text|telefon|whatsapp) (?!it\b|that\b|the\b|this\b)\p{L}+|(?:send|hantar) (?:a )?(?:message|mesej|whatsapp|email)\b.*|'
  r'(?:cari|carikan|find|book|tempah) (?:me )?(?:a |an )?(?:cheap )?(?:tiket|tickets?|flights?|hotels?|restaurants?|kedai|jobs?|kerja)\b.*|'
  r'(?:where to|what to|where should i|what should i|nak|(?:aku |saya )?nak) (?:eat|makan|have for)(?: (?:apa|mana|kat mana|for))?(?: (?:lunch|dinner|breakfast|today|tonight|hari ni|malam ni|ni|ya|eh|now))*|(?:cadang(?:kan)?|recommend|suggest)(?: (?:me|a|some))* .+|'
  r'(?:(?:harga|price of|gold) )(?:emas|gold|bitcoin|btc|price|minyak|petrol|saham|rumah)\b.*|(?:usd|sgd|myr|rm|eur|gbp|idr|thb) (?:to|ke) (?:usd|sgd|myr|rm|eur|gbp|idr|thb)|(?:tolong |please )?(?:list|senarai(?:kan)?)\b.*\b(?:cafe|kafe|kedai|restoran|restaurants?|hotels?|places?|tempat)\b.*|(?:(?:lu|kau|awak|you|u|can you|boleh) )*(?:boleh )?(?:edit|crop|resize|touch up) (?:gambar|photos?|pictures?|pics?|images?|videos?)\b.*|teka(?: teki| ni| la| lah)?\b.*|(?:what.?s |what is |whats |berapa |kira )?\d+ (?:plus|minus|times|divided by|tambah|tolak|darab|bahagi|campur) \d+(?: (?:equals?|berapa|ah|eh|la|lah|ya))*|(?:kurs|kadar tukaran|exchange rate)\b.*|'
  r'(?:should i |patut ke (?:aku )?|boleh ke )?(?:invest|labur|trade|beli) (?:in |dalam )?(?:crypto|bitcoin|btc|saham|stocks?|forex|emas|gold)(?: (?:ok|okay|ke|tak|bagus|now))*|(?:which|what) (?:bank|phone|car|card) (?:is|to) (?:the )?(?:best|better|good|buy)\b.*)$',
  caseSensitive: false,
  unicode: true,
);
final _wonders = _re(
  r"^(?:what|who|whose|which|when|apa|siapa|bila)(?:'s|'re)? .* .*\?$",
);

/// Whether [text] asks for something that has nothing to do with money.
bool asksElsewhere(String text) {
  final said = text.trim().replaceFirst(RegExp(r'[?.!\s]+$'), '');
  // "Buy lunch 12 for me" is a spend.
  return _elsewhere.hasMatch(said) &&
      (!RegExp(r'\d').hasMatch(said) ||
          RegExp(
            r'\d ?[x*+/] ?\d|\d (?:plus|minus|times|divided by|tambah|tolak|darab|bahagi|campur) \d|\balarm\b|\btimer\b',
          ).hasMatch(said));
}

bool isElsewhere(String text) =>
    _elsewhere.hasMatch(text.trim().replaceFirst(RegExp(r'[?.!\s]+$'), ''));

/// Whether [text] only makes conversation, such as "Tell me a joke".
bool justTalks(String text) =>
    _idle.hasMatch(text.trim()) ||
    isElsewhere(text) ||
    _wonders.hasMatch(text.trim());

/// Words that this app has something to do with.
final _ours = _words(
  '$_category|$_spend|$_savings|$_family|'
  r'apps?|aplikasi|budgets?|bajet|wallets?|dompet|balances?|baki|bills?|bil|debts?|loans?|hutang|gaji|salary|'
  r'settings?|tetapan|back ?ups?|sandaran|buttons?|screens?|messages?|mesej|chats?|numbers?|nombor|records?',
);

/// Whether a question that nobody can answer is still about the app.
bool aboutApp(String said) => _ours.hasMatch(said);

/// A friendly no to a question about anything else. They take turns.
List<String> get offTopic => [
  tr(
    'Sorry, I can’t help with that one. I’m a budget app, not an AI chatbot. Happy to help with your spending, though.',
  ),
  tr(
    'I wish I could help with that. I only know about your budget and your spends.',
  ),
  tr('That one is beyond me, sorry. Ask me about your money any time.'),
  tr(
    'I’d love to help, but budgets are all I know. Want to see what I can answer?',
  ),
  tr(
    'Hmm, I’m not sure about that. I’m better with budgets, wallets and savings.',
  ),
];

/// Every question, as the page with all of them shows it.
List<({String title, List<Guide> guides})> get guideTopics => [
  (
    title: tr('Spends'),
    guides: const [
      Guide.addSpend,
      Guide.otherDay,
      Guide.editSpend,
      Guide.deleteSpend,
      Guide.history,
      Guide.split,
    ],
  ),
  (
    title: tr('Categories and budgets'),
    guides: const [
      Guide.addCategory,
      Guide.editCategories,
      Guide.moveCategory,
      Guide.renameCategory,
      Guide.removeCategory,
      Guide.budget,
      Guide.newMonth,
      Guide.bigNumber,
      Guide.bills,
    ],
  ),
  (
    title: tr('Wallets and money in'),
    guides: const [
      Guide.addWallet,
      Guide.fixWallet,
      Guide.otherWallet,
      Guide.moveMoney,
      Guide.walletDay,
      Guide.hide,
      Guide.income,
    ],
  ),
  (
    title: tr('Owed and pay later'),
    guides: const [Guide.lend, Guide.settle, Guide.payLater],
  ),
  (
    title: tr('Savings'),
    guides: const [
      Guide.savings,
      Guide.fillSavings,
      Guide.takeSavings,
      Guide.editSavings,
    ],
  ),
  (
    title: tr('Family'),
    guides: const [
      Guide.family,
      Guide.join,
      Guide.familySees,
      Guide.leaveFamily,
      Guide.removeMember,
    ],
  ),
  (
    title: tr('Backup and moving'),
    guides: const [
      Guide.backup,
      Guide.newPhone,
      Guide.import,
      Guide.export,
      Guide.erase,
    ],
  ),
  (
    title: tr('The app'),
    guides: const [
      Guide.tour,
      Guide.who,
      Guide.settings,
      Guide.language,
      Guide.look,
      Guide.currency,
      Guide.lock,
      Guide.account,
      Guide.bank,
      Guide.safe,
      Guide.offline,
      Guide.free,
      Guide.photo,
      Guide.update,
      Guide.report,
    ],
  ),
];

/// The questions that fit what someone is looking for.
Set<Guide> findGuides(String text, {bool inFamily = false}) {
  final words = text.toLowerCase().split(
    RegExp(r'[^\p{L}\p{N}]+', unicode: true),
  )..removeWhere((w) => w.isEmpty);
  final asked = readGuide(text.trim().replaceAll(RegExp(r'\?+$'), ''));
  bool has(String text) => words.every(text.toLowerCase().contains);
  return {
    ?asked,
    // The question itself says more than its answer.
    ...Guide.values.where((g) => has(g.question)),
    ...Guide.values.where(
      (g) => has('${g.question} ${g.answer(inFamily: inFamily)}'),
    ),
  };
}

extension GuideWords on Guide {
  /// The question, the way someone would ask it.
  String get question => switch (this) {
    Guide.addSpend => tr('How do I add a spend?'),
    Guide.otherDay => tr('How do I add a spend from yesterday?'),
    Guide.editSpend => tr('How do I edit a spend?'),
    Guide.deleteSpend => tr('How do I delete a spend?'),
    Guide.history => tr('Where are my past spends?'),
    Guide.split => tr('How do I split a bill?'),
    Guide.addCategory => tr('How do I add a category?'),
    Guide.editCategories => tr('How do I edit my categories?'),
    Guide.moveCategory => tr('How do I change the category of a spend?'),
    Guide.renameCategory => tr('How do I rename a category?'),
    Guide.removeCategory => tr('How do I delete a category?'),
    Guide.budget => tr('How do I set a budget?'),
    Guide.newMonth => tr('When does the budget reset?'),
    Guide.bigNumber => tr('What is the big number?'),
    Guide.bills => tr('Can you remind me of my bills?'),
    Guide.addWallet => tr('How do I add a wallet?'),
    Guide.fixWallet => tr('Why is my balance wrong?'),
    Guide.otherWallet => tr('How do I choose which wallet I paid from?'),
    Guide.moveMoney => tr('How do I move money between wallets?'),
    Guide.walletDay => tr('How can I see my wallet balance on another day?'),
    Guide.hide => tr('How do I hide my balance?'),
    Guide.income => tr('How do I add my salary?'),
    Guide.lend => tr('How do I record money I lent?'),
    Guide.settle => tr('How do I mark a debt as paid?'),
    Guide.payLater => tr('What is pay later?'),
    Guide.savings => tr('How do I start saving?'),
    Guide.fillSavings => tr('How do I add money to my savings?'),
    Guide.takeSavings => tr('How do I take money out of my savings?'),
    Guide.editSavings => tr('How do I edit my savings goal?'),
    Guide.family => tr('How do I set up a family?'),
    Guide.join => tr('How do I join a family?'),
    Guide.familySees => tr('What can my family see?'),
    Guide.leaveFamily => tr('How do I leave the family?'),
    Guide.removeMember => tr('How do I remove a family member?'),
    Guide.backup => tr('How do I back up?'),
    Guide.newPhone => tr('What if I lost my phone?'),
    Guide.import => tr('Can I import from Spendee?'),
    Guide.export => tr('Can I export to Excel?'),
    Guide.erase => tr('How do I delete everything?'),
    Guide.tour => tr('How does this app work?'),
    Guide.who => tr('Who are you?'),
    Guide.settings => tr('Where are my settings?'),
    Guide.language => tr('Where can I change the language?'),
    Guide.look => tr('How do I change the theme?'),
    Guide.currency => tr('Can I use dollars?'),
    Guide.lock => tr('Can I set a PIN?'),
    Guide.account => tr('Do I need to sign up?'),
    Guide.bank => tr('Do you connect to my bank?'),
    Guide.safe => tr('Is my data safe?'),
    Guide.offline => tr('Does it work offline?'),
    Guide.free => tr('Is this app free?'),
    Guide.photo => tr('Can I scan a receipt?'),
    Guide.update => tr('How do I update the app?'),
    Guide.report => tr('How do I report a bug?'),
  };

  /// [inFamily] is for someone who is in one.
  String answer({bool inFamily = false}) => switch (this) {
    Guide.erase => tr(
      'That’s at the very bottom of Settings: “Erase everything”. To remove just one, type “Delete lunch” in the chat.',
    ),
    Guide.tour => tr(
      'Just type what you spend, like “Lunch 18”, and I’ll keep count. Want me to show you around?',
    ),
    Guide.who => tr(
      'I’m your budget buddy! No AI and nobody typing back here. I work right on your phone, so I only know about your budget.',
    ),
    Guide.photo => tr(
      'Not yet, I can only read what you type. “Lunch 18” is pretty quick though!',
    ),
    Guide.export => tr(
      'There’s no Excel or CSV export yet. You can save all your records as a backup file though, in Automatic backup.',
    ),
    Guide.import => tr(
      'Yes! I can bring your records over from Spendee or Money Manager. It’s in Settings, under “Import from another app”.',
    ),
    Guide.newPhone => tr(
      'Got your backup code or a backup file? On the new phone, go to Settings and tap “Restore a backup”. Without one of those, I can’t bring your own records back.',
    ),
    Guide.backup => tr(
      'Turn on Automatic backup in Settings. It keeps a locked copy online, and gives you a code to bring everything back. Keep that code safe!',
    ),
    Guide.bank => tr(
      'I’m not connected to any bank, so I only know what you tell me. Just type it, like “Lunch 18”.',
    ),
    Guide.account => tr(
      'No account, email or password needed. Just start typing!',
    ),
    Guide.lock => tr(
      'I don’t have a lock of my own yet, so use the lock on your phone. To cover your wallet amounts, tap the eye in Wallets.',
    ),
    Guide.language => tr(
      'I speak English and Malay. You can switch in Settings, under Language.',
    ),
    Guide.currency => tr('Only ringgit for now.'),
    Guide.look => tr(
      'You can pick any colour for your messages, the replies and the background, and light or dark. It’s in Settings, under Appearance.',
    ),
    Guide.hide => tr(
      'Tap the eye in Wallets, and your wallet amounts are covered everywhere. Tap it again to show them.',
    ),
    Guide.leaveFamily => tr(
      'Open Settings, then “Your family”. Tap your own name, then “Leave the family”. What you added stays with you, as private.',
    ),
    Guide.removeMember => tr(
      'Only an owner can do that. Open Settings, then “Your family”. Tap their name, then “Remove from the family”. What they added stays.',
    ),
    Guide.familySees => tr(
      'They see the categories and savings you set to Shared, and what you spend in those, with your name. Never your wallets, or anything Private.',
    ),
    Guide.join => tr(
      'Copy the whole invite message you were sent. Then open Settings, “Share with your family”, tap “I have an invite” and paste it.',
    ),
    Guide.split => tr(
      'Type your own part as the spend, and the rest as a loan. Paid 90 and Ali owes you 40? Type “Dinner 50”, then “Lent Ali 40”.',
    ),
    Guide.family =>
      inFamily
          ? tr(
              'You’re already in one! To add someone, open Settings, then “Your family”, and tap “Invite someone”. Up to six of you can share.',
            )
          : tr(
              'Open Settings, “Share with your family”, and tap “Start a family”. Then send an invite to your partner or anyone else, up to six of you. You choose which categories you share.',
            ),
    Guide.removeCategory => tr(
      'Type “Delete category Pets”, or open “All categories” and hold it until the cross shows. What you spent there stays in your history.',
    ),
    Guide.renameCategory => tr('Type “Rename Pets to Cats”. Done!'),
    Guide.moveCategory => tr(
      'Hold the message and pick another category. Or type “Change lunch to Fun”.',
    ),
    Guide.editCategories => tr(
      'Open “All categories” above the chat and tap one to change its name or its monthly amount.',
    ),
    Guide.addCategory => tr(
      'Just type “New category Pets” and I’ll set it up.',
    ),
    Guide.takeSavings => tr(
      'Type “Take 50 from Holiday”, with the name of your jar. Or open the jar in Savings and tap “Take money out”.',
    ),
    Guide.editSavings => tr(
      'Open the jar in Savings and tap “Edit goal”. You can change it or remove it there. A jar with money in it has to be emptied first.',
    ),
    Guide.fillSavings => tr(
      'Type “Save 50 for Holiday”, with the name of your jar. Or open the jar in Savings and tap “Pour money in”.',
    ),
    Guide.savings => tr(
      'Type “New goal Holiday 2000” for a new jar, then “Save 50 for Holiday” to fill it. All your jars are in Savings, at the top.',
    ),
    Guide.payLater => tr(
      'Add it as a wallet, like “New wallet Shopee PayLater”. What you spend from it shows under Owed, and that’s where you tap “Pay bill” too.',
    ),
    Guide.settle => tr(
      'Type “Ali paid me back 50” or “Paid back Mei 30”. Or tap “Debt paid” in Owed.',
    ),
    Guide.lend => tr(
      'Type “Lent Ali 50” or “Borrowed 30 from Mei”, and I’ll remember it. Everything still open is in Owed, at the top.',
    ),
    Guide.walletDay => tr(
      'Open Wallets and tap “See another day”, then pick a date.',
    ),
    Guide.otherWallet => tr(
      'Add its name, like “Lunch 18 cash”. Already sent it? Hold the message and pick another wallet.',
    ),
    Guide.fixWallet => tr(
      'Open Wallets and tap the wallet. You can change its name, or type what is in it right now. That doesn’t count as spending.',
    ),
    Guide.moveMoney => tr(
      'Type “Withdrew 200 from Maybank” or “Maybank to TNG 50”. It doesn’t count as spending. “Move money” in Wallets works too.',
    ),
    Guide.addWallet => tr(
      'Type “New wallet TNG” and I’ll ask what is in it. All your wallets are in Wallets, at the top.',
    ),
    Guide.income => tr(
      'Type “Salary 5000” and it goes into your wallet. Add the wallet’s name to choose which one. “Bonus 300” and “Refund 50” work too.',
    ),
    Guide.newMonth => tr(
      'Budgets start fresh on the 1st of each month, and what was left doesn’t carry over. Your wallets, savings and past spends stay as they are.',
    ),
    Guide.budget => tr(
      'Type “Food budget 600” and it’s set. To see them all, open “All categories” above the chat and tap one to change it.',
    ),
    Guide.bigNumber => tr(
      'That’s what is left of all your budgets this month. Tap it to see your past spends.',
    ),
    Guide.bills => tr(
      'Write a bill once, like “Netflix bill 55”. From next month I’ll show it in the chat a few days before, and you tap it when it’s paid. I don’t send phone notifications.',
    ),
    Guide.otherDay => tr(
      'Add the day, like “Lunch 18 yesterday” or “Lunch 18 on 3 March”. Already sent it? Type “that was yesterday”.',
    ),
    Guide.editSpend => tr(
      'Hold the message, and you can change all of it. For the last one, “change it to 20” works too. Older ones are in your history.',
    ),
    Guide.deleteSpend => tr(
      'Type “undo” for the last one, or “delete lunch” for another. Holding the message works too.',
    ),
    Guide.history => tr(
      'Tap the big number at the top, and your spends open month by month. You can search them there too.',
    ),
    Guide.addSpend => tr(
      'Just type what it was and how much, like “Lunch 18”. More at once works too: “Lunch 18, petrol 50”.',
    ),
    Guide.update => tr(
      'On Android, a note at the top tells you when there’s a new version. On the web, it updates by itself.',
    ),
    Guide.report => tr(
      'Sorry if something broke! Write it down in “Report a bug” in Settings, with a screenshot if you have one. It goes straight to the developer.',
    ),
    Guide.safe => tr(
      'Your records stay on this phone. They only go online if you turn on backup or Family, and then they’re locked first. I also send anonymous analytics, which you can turn off in Settings.',
    ),
    Guide.offline => tr(
      'Yes, I work without internet. Only Family and Automatic backup wait until you’re online again.',
    ),
    Guide.free => tr('It’s free, with no ads.'),
    Guide.settings => tr('Tap the icon at the top right.'),
  };
}
