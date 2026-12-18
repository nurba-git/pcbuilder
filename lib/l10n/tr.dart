import 'package:flutter/widgets.dart';

import 'translations.dart';

/// Languages of the interface.
///
/// The code and the database are written in English. Russian and Kazakh
/// come from one table, translations.dart: an English text is the key, and
/// a text without a translation simply stays English.
enum AppLanguage {
  en('English'),
  ru('Русский'),
  kk('Қазақша');

  const AppLanguage(this.label);

  /// Name of the language in that language, for the switch in the settings.
  final String label;

  Locale get locale => Locale(name);

  static AppLanguage? parse(String? value) => values.where((l) => l.name == value).firstOrNull;

  /// The phone's language when the app has it, otherwise English.
  static AppLanguage ofDevice(Locale device) => parse(device.languageCode) ?? en;
}

/// The language shown right now. LanguageProvider sets it before every
/// build of the app, so plain functions (validators, dates) can use it too.
AppLanguage currentLanguage = AppLanguage.en;

/// Translates [english]. {0}, {1}… are replaced by [args]:
/// `tr('Stage {0} of {1}', [2, 6])` → "Этап 2 из 6".
String tr(String english, [List<Object?> args = const []]) {
  var text = translate(english, currentLanguage);
  for (var i = 0; i < args.length; i++) {
    text = text.replaceAll('{$i}', '${args[i] ?? ''}');
  }
  return text;
}

String translate(String english, AppLanguage language) {
  if (language == AppLanguage.en || english.trim().isEmpty) return english;
  final column = language.index - 1; // 0 = Russian, 1 = Kazakh
  final exact = translations[english];
  if (exact != null) return exact[column];

  // Messages of the server contain numbers: "3 test(s) failed …".
  for (final (pattern, texts) in phrases) {
    final match = RegExp(pattern).firstMatch(english);
    if (match != null) {
      return texts[column].replaceAllMapped(
        RegExp(r'\{(\d)\}'),
        (g) => translate(match.group(int.parse(g[1]!)) ?? '', language),
      );
    }
  }

  // The server joins several reasons into one message.
  final sentences = english.split(RegExp(r'(?<=[.!?])\s+'));
  if (sentences.length > 1) return sentences.map((s) => translate(s, language)).join(' ');
  return english;
}

/// A [Text] that shows its English text in the chosen language.
class TrText extends StatelessWidget {
  const TrText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.softWrap,
    this.overflow,
    this.maxLines,
    this.semanticsLabel,
  });

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final bool? softWrap;
  final TextOverflow? overflow;
  final int? maxLines;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    Localizations.maybeLocaleOf(context); // rebuild when the language changes
    return Text(
      tr(data),
      style: style,
      textAlign: textAlign,
      softWrap: softWrap,
      overflow: overflow,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel == null ? null : tr(semanticsLabel!),
    );
  }
}
