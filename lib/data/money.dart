/// Amounts are whole sen (1 RM = 100 sen), so adding never loses a cent.
library;

const maxSen = 99999999999;

final _number = RegExp(
  r'^(rm)?((?:\d{1,3}(?:,\d{3})+)|\d+)(?:\.(\d{1,2}))?(?:rm)?$',
  caseSensitive: false,
);

/// Reads "18", "1,250.50" or "RM12.5". Returns null for anything else.
int? parseSen(String text) {
  // "89,90" is 89.90: a comma for thousands has three digits after it.
  final match = _number.firstMatch(
    text
        .trim()
        .replaceAll(' ', '')
        .replaceFirstMapped(
          RegExp(r'^((?:rm)?\d+),(\d{2})(?=\D|$)', caseSensitive: false),
          (m) => '${m[1]}.${m[2]}',
        ),
  );
  if (match == null) return null;
  final whole = match[2]!.replaceAll(',', '');
  if (whole.length > 9) return null;
  final sen =
      int.parse(whole) * 100 + int.parse((match[3] ?? '').padRight(2, '0'));
  return sen > maxSen ? null : sen;
}

/// "1,250" or "1,250.50". Cents show only when there are some.
String amount(int sen) {
  final value = sen.abs();
  final whole = (value ~/ 100).toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+$)'),
    (_) => ',',
  );
  final cents = value % 100;
  return '${sen < 0 ? '−' : ''}$whole'
      '${cents == 0 ? '' : '.${cents.toString().padLeft(2, '0')}'}';
}

String rm(int sen) => sen < 0 ? '−RM ${amount(-sen)}' : 'RM ${amount(sen)}';
