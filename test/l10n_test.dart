import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pcbuilder/l10n/tr.dart';
import 'package:pcbuilder/l10n/translations.dart';

void main() {
  tearDown(() => currentLanguage = AppLanguage.en);

  test('English stays as written, Russian and Kazakh come from the table', () {
    expect(tr('Catalog'), 'Catalog');
    currentLanguage = AppLanguage.ru;
    expect(tr('My Build'), 'Моя сборка');
    currentLanguage = AppLanguage.kk;
    expect(tr('My Build'), 'Менің жинағым');
  });

  test('a text without a translation stays English, never empty', () {
    currentLanguage = AppLanguage.ru;
    expect(tr('AMD Ryzen 5 7600'), 'AMD Ryzen 5 7600');
    expect(tr(''), '');
  });

  test('values are put into templates', () {
    currentLanguage = AppLanguage.ru;
    expect(tr('Step {0} of 5', [2]), 'Шаг 2 из 5');
  });

  test('messages with numbers and several sentences', () {
    currentLanguage = AppLanguage.ru;
    expect(tr('Server error (HTTP 503). Please try again later.'), 'Ошибка сервера (HTTP 503). Попробуйте позже.');
    expect(tr('Delivered. The courier is on the way.'), 'Доставлено. Курьер в пути.');
  });

  test('compatibility messages are made in the chosen language', () {
    currentLanguage = AppLanguage.kk;
    expect(tr('Choose a PSU of at least {0} W.', [750]), 'Кемінде 750 Вт қуат блогын таңдаңыз.');
  });

  test('every translation has both languages and the same placeholders', () {
    final placeholder = RegExp(r'\{\d\}');
    for (final MapEntry(key: english, value: texts) in translations.entries) {
      expect(texts, hasLength(2), reason: english);
      final expected = placeholder.allMatches(english).map((m) => m[0]).toSet();
      for (final text in texts) {
        expect(text.trim(), isNotEmpty, reason: english);
        expect(placeholder.allMatches(text).map((m) => m[0]).toSet(), expected, reason: english);
      }
    }
  });

  test('the phone language is used when it is supported', () {
    expect(AppLanguage.ofDevice(const Locale('kk', 'KZ')), AppLanguage.kk);
    expect(AppLanguage.ofDevice(const Locale('de')), AppLanguage.en);
  });
}
