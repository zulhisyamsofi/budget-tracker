import 'malay.dart';

/// The languages of the app, each under its own title. English is the one in
/// the code. Another one needs a line here and its words in [_words].
enum Language {
  en('English'),
  ms('Bahasa Melayu');

  const Language(this.title);
  final String title;

  /// Null for one the app does not have.
  static Language? of(String? code) => values.asNameMap()[code];
}

const _words = {Language.ms: malay};

/// The language on screen. The app sets it from the person's settings.
var language = Language.en;

/// Says [english] in the language on screen. Each {name} in it is filled in
/// from [values].
String tr(
  String english, [
  Map<String, Object> values = const {},
  Language? to,
]) {
  final said = _words[to ?? language]?[english] ?? english;
  // In one go, because a name that someone typed may have a { in it.
  return values.isEmpty
      ? said
      : said.replaceAllMapped(
          RegExp(r'\{(\w+)\}'),
          (m) => '${values[m[1]] ?? m[0]}',
        );
}

/// [english] in every language, for reading what someone types.
Set<String> inEvery(String english) => {
  for (final l in Language.values) tr(english, const {}, l),
};
