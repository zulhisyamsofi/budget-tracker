import 'models.dart';
import 'table_file.dart';

/// The apps whose exported files can be read.
enum OldApp {
  spendee('Spendee'),
  moneyManager('Money Manager');

  const OldApp(this.title);
  final String title;
}

enum OldKind { spend, income, move }

/// One record as the other app had it.
class OldRecord {
  const OldRecord({
    required this.kind,
    required this.cents,
    required this.currency,
    required this.when,
    required this.wallet,
    this.to = '',
    this.category = '',
    this.name = '',
  });
  final OldKind kind;

  /// In hundredths of [currency].
  final int cents;

  /// Such as MYR, in capitals.
  final String currency;
  final DateTime when;
  final String wallet;

  /// The wallet that a move went into.
  final String to;

  /// Empty on a move.
  final String category;
  final String name;
}

/// Everything read from the files of one app.
class OldRecords {
  const OldRecords({
    required this.app,
    required this.records,
    required this.unread,
    required this.halves,
    required this.later,
    required this.unsureDates,
  });
  final OldApp app;

  /// Oldest first.
  final List<OldRecord> records;

  /// Rows with no date, amount or wallet, or of an unknown kind.
  final int unread;

  /// Moves whose other wallet is not in the files.
  final int halves;

  /// Dated after today, such as a payment that was planned.
  final int later;

  /// Every date could be day first or month first, such as 03/04/2026.
  final bool unsureDates;
}

const ringgit = 'MYR';

String _fold(String text) =>
    text.toLowerCase().replaceAll(RegExp(r'[\s._\-:()]'), '');

/// Where each heading is, for the headings of one app.
class _Heads {
  _Heads(List<String> row) : _names = [for (final c in row) _fold(c)];
  final List<String> _names;

  int? of(List<String> names) {
    for (final name in names) {
      final i = _names.indexOf(name);
      if (i >= 0) return i;
    }
    return null;
  }
}

/// Which column is which. Null for what the file does not have.
class _Layout {
  const _Layout(
    this.app, {
    required this.date,
    required this.wallet,
    required this.type,
    required this.category,
    required this.amount,
    this.time,
    this.sub,
    this.note,
    this.currency,
    this.mainCurrency,
    this.ownAmount,
  });
  final OldApp app;
  final int date, wallet, type, category, amount;
  final int? time, sub, note, currency;

  /// Money Manager has a column for the main currency, with its code as the
  /// heading, and the amount as it was paid in another one.
  final String? mainCurrency;
  final int? ownAmount;
}

/// Money Manager writes its headings in the language it is set to. These are
/// English, Malay and Indonesian.
_Layout? _layout(List<String> row) {
  final h = _Heads(row);
  final type = h.of(const [
    'type',
    'income/expense',
    'income/expenses',
    'pendapatan/perbelanjaan',
    'pendapatan/pengeluaran',
    'pemasukan/pengeluaran',
  ]);
  if (type == null) return null;
  if ((
        h.of(const ['date']),
        h.of(const ['wallet']),
        h.of(const ['categoryname']),
        h.of(const ['amount']),
      )
      case (final date?, final wallet?, final category?, final amount?)) {
    return _Layout(
      OldApp.spendee,
      date: date,
      wallet: wallet,
      type: type,
      category: category,
      amount: amount,
      note: h.of(const ['note']),
      currency: h.of(const ['currency']),
    );
  }
  final code = row.indexWhere(
    (c) => RegExp(r'^([A-Z]{3}|RM)$').hasMatch(c.trim()),
  );
  final own = h.of(const ['amount', 'jumlah', 'amaun']);
  if ((
        h.of(const ['date', 'period', 'tarikh', 'tanggal', 'periode']),
        h.of(const ['account', 'accounts', 'akaun', 'akun', 'aset']),
        h.of(const ['category', 'kategori']),
        code >= 0 ? code : own,
      )
      case (final date?, final wallet?, final category?, final amount?)) {
    return _Layout(
      OldApp.moneyManager,
      date: date,
      time: h.of(const ['time', 'masa', 'waktu']),
      wallet: wallet,
      type: type,
      category: category,
      amount: amount,
      sub: h.of(const ['subcategory', 'subkategori']),
      note: h.of(const ['note', 'nota', 'catatan']),
      currency: h.of(const ['currency', 'matawang', 'matauang']),
      mainCurrency: code >= 0 ? _code(row[code]) : null,
      ownAmount: own,
    );
  }
  return null;
}

String _code(String text) {
  final code = text.trim().toUpperCase();
  return code == 'RM' || code.isEmpty ? ringgit : code;
}

final _digits = RegExp(r'^\d*$');

/// 1,234,567 with the same mark all the way.
final _thousands = RegExp(r"^[1-9]\d{0,2}([.,\s'])\d{3}(?:\1\d{3})*$");

/// Hundredths, from "-1,234.50", "RM 12" or "12,5". Null when it is no amount.
int? readCents(String text) {
  var t = text.trim().replaceAll('−', '-');
  final minus = t.contains('-') || t.startsWith('(');
  t = t.replaceAll(RegExp(r'^[^\d.,]+|[^\d.,]+$'), '');
  if (!RegExp(r"^[\d.,\s']*\d[\d.,\s']*$").hasMatch(t)) {
    // Excel writes a very small or large number as 1.2E3.
    final value = double.tryParse(text.trim());
    if (value == null || !value.isFinite || value.abs() > 999999999) {
      return null;
    }
    return (value * 100).round();
  }
  final comma = t.lastIndexOf(','), dot = t.lastIndexOf('.');
  int point;
  if (comma >= 0 && dot >= 0) {
    point = comma > dot ? comma : dot;
  } else if (comma >= 0) {
    // 1,250 is a thousand. 12,50 is twelve and a half.
    point = t.indexOf(',') == comma && t.length - comma <= 3 ? comma : -1;
  } else {
    point = t.indexOf('.') == dot ? dot : -1;
  }
  final grouped = point < 0 ? t : t.substring(0, point);
  final part = point < 0 ? '' : t.substring(point + 1);
  // "1,2,3" or "1234,567" is a mistake in the file, and guessing would add an
  // amount that nobody spent.
  if (!_digits.hasMatch(grouped) && !_thousands.hasMatch(grouped) ||
      !_digits.hasMatch(part)) {
    return null;
  }
  final whole = grouped.replaceAll(RegExp(r'\D'), '');
  if (whole.length > 9) return null;
  final thousandths = int.parse(part.padRight(3, '0').substring(0, 3));
  final cents = int.parse('0$whole') * 100 + (thousandths + 5) ~/ 10;
  return minus ? -cents : cents;
}

final _dateParts = RegExp(
  r'^(\d{1,4})[-/. ](\d{1,2})[-/. ](\d{1,4})(?:\D+(\d{1,2}):(\d{2})(?::(\d{2}))?)?',
);

bool _isTime(String hour, String minute, String? second) =>
    int.parse(hour) < 24 &&
    int.parse(minute) < 60 &&
    int.parse(second ?? '0') < 60;

/// [text] as a moment, or null. [dayFirst] is for dates such as 03/04/2026.
DateTime? readMoment(String text, {required bool dayFirst}) {
  final t = text.trim();
  // Excel counts days from the end of 1899.
  if (double.tryParse(t) case final days? when days > 20000 && days < 80000) {
    final seconds = ((days - days.floor()) * 86400).round();
    return DateTime(1899, 12, 30 + days.floor(), 0, 0, seconds);
  }
  // With the world's time it has to become the time here. With any other
  // difference it is already the day the person saw.
  if (RegExp(r'^\d{4}-\d\d-\d\d[T ].*(Z|[+-]00:?00)$').hasMatch(t)) {
    // It would read 29 February 2025 as 1 March.
    final clock = RegExp(r'[T ](\d\d):(\d\d)(?::(\d\d))?').firstMatch(t);
    if (!isDay(t.substring(0, 10)) ||
        clock != null && !_isTime(clock[1]!, clock[2]!, clock[3])) {
      return null;
    }
    return DateTime.tryParse(t)?.toLocal();
  }
  final m = _dateParts.firstMatch(t);
  if (m == null) return null;
  final a = int.parse(m[1]!), b = int.parse(m[2]!), c = int.parse(m[3]!);
  final yearFirst = m[1]!.length == 4;
  final year = yearFirst
      ? a
      : c < 100
      ? 2000 + c
      : c;
  final month = yearFirst || dayFirst ? b : a;
  final day = yearFirst
      ? c
      : dayFirst
      ? a
      : b;
  var hour = int.parse(m[4] ?? '0');
  final low = t.toLowerCase();
  if (low.endsWith('pm') && hour < 12) hour += 12;
  if (low.endsWith('am') && hour == 12) hour = 0;
  if (m[4] != null && !_isTime('$hour', m[5]!, m[6])) return null;
  final at = DateTime(
    year,
    month,
    day,
    hour,
    int.parse(m[5] ?? '0'),
    int.parse(m[6] ?? '0'),
  );
  final real =
      at.year == year && at.month == month && at.day == day && year > 1990;
  return real ? at : null;
}

/// Whether the day comes first. Null when no date in the column tells.
bool? _dayFirst(Iterable<String> dates) {
  for (final text in dates) {
    final m = _dateParts.firstMatch(text.trim());
    if (m == null || m[1]!.length == 4) continue;
    if (int.parse(m[1]!) > 12) return true;
    if (int.parse(m[2]!) > 12) return false;
  }
  return null;
}

enum _Type { spend, income, out, into }

_Type? _type(String text) => switch (_fold(text)) {
  'expense' ||
  'expenses' ||
  'exp' ||
  'perbelanjaan' ||
  'belanja' ||
  'pengeluaran' => _Type.spend,
  'income' || 'pendapatan' || 'pemasukan' => _Type.income,
  'outgoingtransfer' ||
  'transferout' ||
  'transferkeluar' ||
  'pindahankeluar' => _Type.out,
  'incomingtransfer' ||
  'transferin' ||
  'transfermasuk' ||
  'pindahanmasuk' => _Type.into,
  _ => null,
};

/// "🍜 Food" is "Food". Apps differ in the emojis they can draw.
String _words(String text) {
  final t = text.trim().replaceFirst(
    RegExp(r'^[^\p{L}\p{N}]+', unicode: true),
    '',
  );
  return t.isEmpty ? text.trim() : t;
}

typedef _Leg = ({
  bool out,
  int cents,
  String currency,
  DateTime when,
  String wallet,
  String name,
});

/// Reads the files of one app. Null when no sheet in them has its headings.
OldRecords? readOldApp(
  Iterable<Rows> sheets, {
  required DateTime now,
  bool? dayFirst,
}) {
  final tables = <(_Layout, Rows)>[];
  for (final rows in sheets) {
    // Some start with a title.
    for (var i = 0; i < rows.length && i < 10; i++) {
      final layout = _layout(rows[i]);
      if (layout == null) continue;
      // All from the same app: the first file decides.
      if (tables.isEmpty || tables.first.$1.app == layout.app) {
        tables.add((layout, rows.sublist(i + 1)));
      }
      break;
    }
  }
  if (tables.isEmpty) return null;
  final app = tables.first.$1.app;

  String cell(List<String> row, int? i) =>
      i == null || i >= row.length ? '' : row[i].trim();
  final dates = [
    for (final (l, rows) in tables)
      for (final row in rows) cell(row, l.date),
  ];
  final told = _dayFirst(dates);
  final unsure =
      told == null &&
      dates.any((d) {
        final m = _dateParts.firstMatch(d);
        return m != null && m[1]!.length < 4 && m[1] != m[2];
      });
  final first = told ?? dayFirst ?? true;

  final records = <OldRecord>[];
  final legs = <_Leg>[];
  final outs = <OldRecord>[], ins = <OldRecord>[];
  var unread = 0, later = 0;
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  for (final (l, rows) in tables) {
    // Without a time, the order in the file is all there is. Most apps put
    // the newest first.
    final read = <(int, List<String>, DateTime?)>[
      for (final (i, row) in rows.indexed)
        (
          i,
          row,
          readMoment(
            l.time == null
                ? cell(row, l.date)
                : '${cell(row, l.date)} ${cell(row, l.time)}',
            dayFirst: first,
          ),
        ),
    ];
    final days = [for (final (_, _, at) in read) ?at];
    if (days.length > 1 && days.first.isAfter(days.last)) {
      read.setAll(0, read.reversed.toList());
    }
    for (final (_, row, at) in read) {
      final type = _type(cell(row, l.type));
      final wallet = cell(row, l.wallet);
      final category = _words(cell(row, l.category));
      var currency = l.mainCurrency ?? _code(cell(row, l.currency));
      var cents = readCents(cell(row, l.amount));
      // Paid in ringgit, while the app counted in another currency.
      if (currency != ringgit &&
          l.ownAmount != null &&
          l.currency != null &&
          _code(cell(row, l.currency)) == ringgit &&
          cell(row, l.currency).isNotEmpty) {
        cents = readCents(cell(row, l.ownAmount));
        currency = ringgit;
      }
      if (type == null ||
          at == null ||
          wallet.isEmpty ||
          cents == null ||
          cents == 0) {
        unread++;
        continue;
      }
      if (!at.isBefore(tomorrow)) {
        later++;
        continue;
      }
      final note = cell(row, l.note).replaceAll(RegExp(r'\s+'), ' ');
      if (type == _Type.out || type == _Type.into) {
        final out = type == _Type.out;
        if (app == OldApp.moneyManager) {
          // The other wallet stands where the category would.
          final other = cell(row, l.category);
          if (other.isEmpty || other == wallet) {
            unread++;
            continue;
          }
          final move = OldRecord(
            kind: OldKind.move,
            cents: cents.abs(),
            currency: currency,
            when: at,
            wallet: out ? wallet : other,
            to: out ? other : wallet,
            name: note,
          );
          (out ? outs : ins).add(move);
        } else {
          legs.add((
            out: out,
            cents: cents.abs(),
            currency: currency,
            when: at,
            wallet: wallet,
            name: note,
          ));
        }
        continue;
      }
      final sub = _words(cell(row, l.sub));
      var kind = type == _Type.spend ? OldKind.spend : OldKind.income;
      // Money Manager writes a refund as a spend below zero. Spendee puts a
      // minus on every spend.
      if (app == OldApp.moneyManager && cents < 0) {
        kind = kind == OldKind.spend ? OldKind.income : OldKind.spend;
      }
      records.add(
        OldRecord(
          kind: kind,
          cents: cents.abs(),
          currency: currency,
          when: at,
          wallet: wallet,
          category: category,
          name: note.isNotEmpty
              ? note
              : sub.isNotEmpty
              ? sub
              : category,
        ),
      );
    }
  }
  records.addAll(_once(outs, ins));
  final halves = _pair(records, legs);
  final order = {for (final (i, r) in records.indexed) r: i};
  records.sort((a, b) {
    final when = a.when.compareTo(b.when);
    return when != 0 ? when : order[a]!.compareTo(order[b]!);
  });
  return OldRecords(
    app: app,
    records: records,
    unread: unread,
    halves: halves,
    later: later,
    unsureDates: unsure,
  );
}

/// Money Manager may write a move on both wallets. One that came in and has a
/// twin that went out is the same move.
List<OldRecord> _once(List<OldRecord> outs, List<OldRecord> ins) {
  String key(OldRecord r) =>
      '${r.wallet}\n${r.to}\n${r.cents}\n${r.when.toIso8601String()}';
  final twins = <String, int>{};
  for (final r in outs) {
    twins[key(r)] = (twins[key(r)] ?? 0) + 1;
  }
  return [
    ...outs,
    for (final r in ins)
      if ((twins[key(r)] = (twins[key(r)] ?? 0) - 1) < 0) r,
  ];
}

/// Joins what left one wallet to what came into another, and gives back how
/// many had no other half.
int _pair(List<OldRecord> records, List<_Leg> legs) {
  final into = [
    for (final l in legs)
      if (!l.out) l,
  ];
  final used = <int>{};
  var pairs = 0;
  final outs = [
    for (final l in legs)
      if (l.out) l,
  ];
  int? find(_Leg out) {
    int? best;
    Duration? least;
    for (final (i, l) in into.indexed) {
      if (used.contains(i) || l.wallet == out.wallet) continue;
      final apart = l.when.difference(out.when).abs();
      final same = l.currency == out.currency;
      if (same ? l.cents != out.cents : apart > const Duration(minutes: 1)) {
        continue;
      }
      if (apart > const Duration(days: 1)) continue;
      if (least == null || apart < least) {
        best = i;
        least = apart;
      }
    }
    return best;
  }

  for (final out in outs) {
    final i = find(out);
    if (i == null) continue;
    used.add(i);
    pairs++;
    final l = into[i];
    // Between two currencies, the side in ringgit is the exact one.
    final side = l.currency == ringgit ? l : out;
    records.add(
      OldRecord(
        kind: OldKind.move,
        cents: side.cents,
        currency: side.currency,
        when: out.when,
        wallet: out.wallet,
        to: l.wallet,
        name: out.name.isNotEmpty ? out.name : l.name,
      ),
    );
  }
  return legs.length - 2 * pairs;
}
