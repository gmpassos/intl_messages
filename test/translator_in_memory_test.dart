import 'package:test/test.dart';
import 'package:intl_messages/intl_messages.dart';

void main() {
  group('Translator', () {
    test('TranslatorInMemory', () {
      final log = <String>[];

      void logger(m) {
        log.add('$m');
        print('[Translator] $m');
      }

      var translator = TranslatorInMemory(logger: logger);

      translator.addAllTranslations({
        IntlLocale.code('pt'): {
          IntlLocale.code('en'): {
            'hello': {'Oi!': 'Hello!'},
            'howAreYou': {'Como vai você?': 'How are you?'},
          },
        },
        IntlLocale.code('en'): {
          IntlLocale.code('pt'): {
            'hello': {'Hello!': 'Oi!'},
            'howAreYou': {'How are you?': 'Como vai você?'},
          },
        },
      });

      expect(
        translator.translate(
          {'hello': 'Hello!', 'howAreYou': 'HOW are you?'},
          IntlLocale.code('en'),
          IntlLocale.code('pt'),
        ),
        equals({'hello': 'Oi!', 'howAreYou': 'Como vai você?'}),
      );

      expect(
        translator.translate(
          {'hello': 'OI!', 'howAreYou': 'Como vai você?'},
          IntlLocale.code('pt'),
          IntlLocale.code('en'),
        ),
        equals({'hello': 'Hello!', 'howAreYou': 'How are you?'}),
      );
    });

    test('TranslatorInMemory: keyNormalizer and clearTranslations', () {
      final en = IntlLocale('en');
      final pt = IntlLocale('pt');

      var translator = TranslatorInMemory(
        keyNormalizer: (key) => key.toLowerCase(),
      )..addTranslation(en, pt, 'HELLO', 'Hello!', 'Oi!');

      expect(translator.translateEntry(en, pt, 'hello', 'Hello!'), 'Oi!');
      expect(translator.translateEntry(en, pt, 'Hello', 'Hello!'), 'Oi!');

      translator.clearTranslations();
      expect(
        translator.translateEntry(en, pt, 'hello', 'Hello!'),
        isNot(equals('Oi!')),
      );
    });
  });
}
