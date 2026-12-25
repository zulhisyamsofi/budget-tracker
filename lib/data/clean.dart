/// Characters that show nothing but can break the screen or make a name look
/// like another one: control characters, spaces without width, marks that turn
/// the reading direction, and halves of an emoji. The joiners inside emojis and
/// some scripts are not among them.
final _hidden = RegExp(
  r'[\u0000-\u001F\u007F-\u009F\u00AD\u200B\u200E\u200F\u2028-\u202E'
  r'\u2060-\u2064\u2066-\u206F\uFEFF\u{D800}-\u{DFFF}]',
  unicode: true,
);
final _breaks = RegExp(r'[\t\n\r\u0085\u2028\u2029]+');

/// Far above what a field lets anyone type, also in emojis of many parts.
const _most = 1000;

/// Names and messages as they may be shown and saved, wherever they came from:
/// typed, pasted, in a file, or sent by a family member's phone. Everything
/// else stays as it is, because nothing in the app ever runs a text.
String cleanText(String text) {
  var clean = text;
  if (clean.length > _most) {
    clean = clean.substring(0, _most);
  }
  return clean.contains(_hidden)
      ? clean.replaceAll(_breaks, ' ').replaceAll(_hidden, '')
      : clean;
}
