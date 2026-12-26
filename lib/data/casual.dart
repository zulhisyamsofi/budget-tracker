RegExp _re(String pattern) =>
    RegExp(pattern, caseSensitive: false, unicode: true);

const _money =
    r'(?:rm\s*)?\d[\d,]*(?:\.\d{1,2})?k?(?:\s*(?:ringgit|rm|bucks))?';
const _end = r'(?: (?:eh|ah|la|lah|ya|je|now|then|sekarang|skrg|please|pls))*';

/// Everyday ways to say something, and the words that the chat knows for it.
final _ways = <(RegExp, String)>[
  (_re(r'(?<=^|\s)(?:yday|ystd|ystrdy)(?=\s|$)'), 'yesterday'),
  (_re(r'(?<=^|\s)(?:smlm|semlm)(?=\s|$)'), 'semalam'),
  // "Can you log that Leong owes me 92"
  (
    _re(
      r'^(?:(?:can|could|will) (?:you|u) |please |pls |tolong |boleh (?:tolong )?)+(?:log|record|note(?: down)?|add|catat(?:kan)?|rekod(?:kan)?)(?: that)?:? (?=.*\d)(?!.*\b(?:to|ke|budget|bajet|categor\w+|kategori|jar|tabung|wallet)\b)',
    ),
    '',
  ),
  (_re(r'^(?:log|record|note) that (?=.*\d)'), ''),
  (
    _re(r'(?<=\d) masuk (?=(?:bank|maybank|cimb|rhb|bsn|cash|tunai|tng)$)'),
    ' into ',
  ),
  // "Maybank to Cash 120 please"
  (_re(r'(?<=\d)[\s,]+(?:please|pls|plz|thanks|tq)$'), ''),
  (
    _re(r'^(?:cash|atm|duit|tunai) (?:withdrawal|withdrawn)(?=\s)'),
    'withdrawal',
  ),
  (
    _re(r'(?<=\b(?:hutang|berhutang|pinjam|owe|borrow(?:ed)?)) (?:dgn|ngan) '),
    ' dengan ',
  ),
  (
    _re(
      '^(?:advance|dahulukan)(?: (?:dulu|duit|money|cash))* (?:dekat|kat|kepada|to|untuk|for) (\\D+?) ($_money)'
      r"(?:,? (?:(?:dia|he|she|they)(?:'ll| will| akan| nak)? )?(?:bayar|pay|pays|return)(?: (?:me|back|aku|balik|nanti|later|soon|esok))*)?$",
    ),
    r'lent $1 $2',
  ),
  // "Start a rainy day pot of 700"
  (
    _re(
      '^(?:start|make|create|open|buat|set up) (?:(?:a|an|my|new|satu) )*(\\D+?) (?:pot|fund|jar|tabung) (?:(?:of|with|target|for|at|to) )*($_money)\$',
    ),
    r'new goal $1 $2',
  ),
  // Questions about loans
  (
    _re(
      r"^(?:who (?:do|must|should) (?:i|we) (?:still )?(?:need to |have to |got to )?(?:repay|pay back|pay|owe)|"
      r"(?:who.?s|who is|who) (?:left|still|next) (?:for me )?to (?:pay|repay|pay back)|(?:siapa|sapa) (?:lagi )?(?:yang )?(?:aku|saya) (?:kena|perlu|belum|nak) bayar(?: balik)?)"
      '$_end\\??\$',
    ),
    'who do i owe',
  ),
  (
    _re(
      '^(?:baki|balance|jumlah) (?:hutang|loan|debt) (?:(?:dengan|dgn|kat|dekat|of|for|with|to) )?(?!(?:aku|saya|ni|tu|semua|kereta|rumah|car|house)\\b)(\\p{L}+)$_end\\??\$',
    ),
    r'how much does $1 owe',
  ),
  // Questions about spends and what is left, with the question at the end
  (
    _re(
      "^(?:what.?s|what is|what was|whats|show(?: me)?)? ?(?:the |my )?(?:day.?s|today.?s?(?: punya)?|hari (?:ni|ini)(?: punya)?) (?:total|spending|jumlah)(?: (?:brp|berapa))?$_end\\??\$",
    ),
    'how much did i spend today',
  ),
  (
    _re(
      '^(?:my )?(?:total|jumlah) (?:so far|setakat ni|setakat ini)(?: (?:is )?(?:how much|brp|berapa))?$_end\\??\$',
    ),
    'how much did i spend this month',
  ),
  (
    _re('^did (?:i|we) spend (?:anything|something|any money)(?: at all)?'),
    'how much did i spend',
  ),
  (_re(r'^did (?:i|we) spend on '), 'how much did i spend on '),
  (
    _re('^how much (?:have|did) (?:i|we) use[d]? up'),
    'how much did i spend this month',
  ),
  (
    _re(
      r'^how much (?:more )?(?:can|could) (?:i|we) (?:still )?(?:spend|use) (?:on|for) (?=\D+$)(?!(?:today|now|this)\b)',
    ),
    'how much is left for ',
  ),
  (
    _re(
      '^(?:sum|total) of (?:all )?(?:my |the )?bills$_end\\??\$|^(?:bil|bills) (?:berapa|brp|how much) (?:semua|total|all)$_end\\??\$',
    ),
    'how much did i spend on bills',
  ),
  (
    _re(
      '^(?:dah |i |aku |saya )*(?:habis|spent|spend|belanja|guna) (?:berapa|brp|how much) (?:utk|untuk|for|on|kat|dekat) (?=\\D+\$)',
    ),
    'how much did i spend on ',
  ),
  (
    _re('^(\\D+?) (?:left|tinggal|baki) (?:how much|berapa|brp)$_end\\??\$'),
    r'how much is left for $1',
  ),
  (
    _re(
      '^(semalam|yesterday|hari ni|hari ini|today|bulan ni|bulan lepas|minggu ni|minggu lepas) (?:(?:aku|saya|i|dah|ada) )*(?:(?:habis|belanja|spend|spent|guna) (?:berapa|brp|how much|apa)|(?:beli|bought|buy) (?:apa|what))$_end\\??\$',
    ),
    r'how much did i spend $1',
  ),
  (
    _re(
      '^(?!(?:duit|aku|saya|i|bulan|minggu|hari)\\b)(\\D+?) (?:dah |sudah )?(?:habis|spent) (?:berapa|brp|how much)((?: (?:bulan|minggu|hari) (?:ni|ini|lepas))?)$_end\\??\$',
    ),
    r'how much did i spend on $1$2',
  ),
  // "Kalau beli kasut 200 boleh ke"
  (
    _re(
      '^(?:kalau|if) (?:(?:aku|saya|i|nak) )*(?:beli|buy) (\\D+?) ($_money),? (?:boleh|cukup|ok|okay|mampu)(?: (?:ke|tak|kah))*\\??\$',
    ),
    r'boleh beli $1 $2',
  ),
  (_re(r'(?<=\b(?:balance|baki)\b.*) (?:lepas|after|selepas) undo$'), ''),
  (
    _re(
      r'^(?:sapa|siapa|apa|what(?:.?s| is)) (?:nama|name) (?:hang|kau|awak|ko|mu|hampa|kamu)(?: ni)?$',
    ),
    'nama kau',
  ),
  // The answer to "what should I call it?", after something else was asked
  (
    _re(
      r'^nama (?:kategori|category)(?: (?:tu|itu|dia|nya|baru|is))+ (?!apa\b|mana\b|berapa\b)(?=\D+$)',
    ),
    'new category ',
  ),
];

/// [text] in the words that the chat knows, when it is one of the everyday
/// ways to say it.
String recast(String text) {
  var said = text.trim();
  if (said.contains('\n')) return text;
  final whole = said;
  for (final (way, words) in _ways) {
    said = said.replaceFirstMapped(
      way,
      (m) => words.replaceAllMapped(
        RegExp(r'\$(\d)'),
        (n) => m[int.parse(n[1]!)] ?? '',
      ),
    );
  }
  return said == whole ? text : said;
}

final _planned = _re(
  r'\b(?:i wish|if only|in my dreams|dalam mimpi|teringin|berangan|angan-angan|dreaming of|merancang)\b|'
  r'\b(?:planning|plan|plans) (?:to|nak|on|untuk)\b|'
  r'^(?:if|kalau|kalaulah|seandainya|suppose)\b|'
  r'\b(?:might|could|would|gonna|going to) (?:\w+ )?(?:buy|spend|get|pay|cost|order|treat)\b|'
  r'\b(?:nak|want to|wanna|will|akan|ingat nak) (?:\w+ )*(?:beli|buy|derma|isi|bayar|pay|get|makan|order|donate|topup|spend)\b.*\b(?:esok|tomorrow|lusa|nanti|next \w+|\w+ depan|later)\b|'
  r'\b(?:esok|tomorrow|lusa|nanti|next (?:week|month|payday)|(?:minggu|bulan) depan) (?:(?:i|we|aku|saya|kita|baru) )*(?:nak|want to|wanna|will|akan|plan)\b|'
  r'\b(?:in|dalam) (?:my |the |shopping )*(?:cart|troli|wish ?list)\b|'
  r'\b(?:survey|surveying|check|tengok|tgk)(?: je| dulu| only)* (?:harga|price)\b|\bwindow shopping\b|'
  r'^(?:i )?(?:just )?(?:saw|ternampak|nampak)\b.*\d.*\b(?:but|tapi|left it|tak beli|x beli|cantik|mahal)\b|'
  r"\b(?:didn't|did not|tak jadi|tak) (?:buy|beli|bayar)\b|\bleft it there\b",
);
final _done = _re(
  r'\b(?:bought|paid|spent|dah (?:beli|bayar)|baru (?:beli|bayar))\b',
);

/// More than a price: a limit, savings, a question or somebody's debt.
final _more = _re(
  r'\?|\b(?:save|saving|savings|simpan|kumpul|menabung|jar|tabung|goal|target|budget|bajet|limit|(?<!wish i could )afford|cukup|boleh|can i|should i|remind|ingatkan|owes?|hutang|salary|gaji|earn)\b',
);

/// "Planning to fill petrol 80 tomorrow" or "new phone 890 still in my cart": a
/// price that nobody paid yet.
bool onlyPlanned(String said) =>
    RegExp(r'\d').hasMatch(said) &&
    !_done.hasMatch(said) &&
    (_weighs.hasMatch(said) ||
        _planned.hasMatch(said) && !_more.hasMatch(said));

/// "The menu says lunch is 16, worth it?"
final _weighs = _re(
  r'^(?:the |dalam |kat )*menu (?:says|said|tulis|kata|cakap)\b|'
  r'\b(?:worth it|berbaloi(?: ke| tak)?|(?:mahal|murah|okay|ok) (?:ke|tak)|(?:expensive|cheap|pricey) or not|too expensive|good (?:price|deal))\s*\?+$',
);
