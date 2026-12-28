import 'package:intl_messages/intl_messages.dart';
import 'package:test/test.dart';

void main() {
  group('IntlLocale', () {
    setUp(() => IntlLocale.setDefaultLocale('pt_BR'));

    test('code: language and region', () {
      var locale = IntlLocale.code(' PT-br ');
      expect(locale.language, equals('pt'));
      expect(locale.region, equals('BR'));
      expect(locale.hasRegion, isTrue);
      expect(locale.code, equals('pt_BR'));
      expect(locale.buildCode(delimiter: '-'), equals('pt-BR'));
      expect(locale.toString(), equals('IntlLocale{pt_BR}'));

      expect(IntlLocale.code('en').hasRegion, isFalse);
      expect(IntlLocale.code('en').buildCode(delimiter: '-'), equals('en'));
      expect(() => IntlLocale.code(''), throwsArgumentError);
      expect(() => IntlLocale.langReg(' '), throwsArgumentError);
    });

    test('from an object', () {
      const expected = <Object, String>{
        'fr-ca': 'fr_CA',
        ['fr']: 'fr',
        ['fr', 'CA']: 'fr_CA',
        {'language': 'fr', 'region': 'CA'}: 'fr_CA',
        {'lang': 'fr', 'reg': 'CA'}: 'fr_CA',
        {'lang': 'fr'}: 'fr',
        // Without a language: the default locale.
        <String>[]: 'pt_BR',
        <String, String>{}: 'pt_BR',
        {'lang': ''}: 'pt_BR',
        {'region': 'CA'}: 'pt_BR',
      };

      for (var e in expected.entries) {
        expect(IntlLocale(e.key).code, equals(e.value), reason: '${e.key}');
      }

      expect(IntlLocale(null).code, equals('pt_BR'));

      var locale = IntlLocale('fr');
      expect(IntlLocale(locale), same(locale));
    });

    test('IntlLocale.from: `null` if not a locale', () {
      var locale = IntlLocale('fr');
      expect(IntlLocale.from(locale), same(locale));
      expect(IntlLocale.from(' fr_CA ')?.code, equals('fr_CA'));
      expect(IntlLocale.from('i18n/msgs-fr.intl')?.code, equals('fr'));

      expect(IntlLocale.from(null), isNull);
      expect(IntlLocale.from(''), isNull);
      expect(IntlLocale.from(123), isNull);
      expect(IntlLocale.from('i18n/messages.intl'), isNull);
    });

    test('isKnownLocale', () {
      expect(IntlLocale.isKnownLocale('en'), isTrue);
      expect(IntlLocale.isKnownLocale('EN', 'us'), isTrue);
      expect(IntlLocale.isKnownLocale('en', 'XX'), isFalse);
      expect(IntlLocale.isKnownLocale('xx'), isFalse);
      expect(IntlLocale.isKnownLocale(null), isFalse);
    });

    test('== and hashCode', () {
      expect(IntlLocale('pt-br'), equals(IntlLocale('pt_BR')));
      expect(
        IntlLocale('pt-br').hashCode,
        equals(IntlLocale('pt_BR').hashCode),
      );
      expect(IntlLocale('pt'), isNot(equals(IntlLocale('pt_BR'))));
    });

    test('compareTo: the order of `allLocalesCodes`', () {
      var locales = ['pt_BR', 'fr', 'en_US', 'pt', 'en'].map(IntlLocale.new);
      var codes = (locales.toList()..sort()).map((l) => l.code).toList();

      var allCodes = allLocalesCodes();
      expect(codes, equals(allCodes.where(codes.contains)));
      expect(codes.take(2), equals(['en', 'en_US']));

      expect(IntlLocale('fr').compareTo(IntlLocale('fr')), equals(0));
      // An unknown region has the position of its language:
      expect(IntlLocale('en_XX').compareTo(IntlLocale('fr')), isNegative);
      // Unknown languages are the first ones:
      expect(IntlLocale('xx').compareTo(IntlLocale('en')), isNegative);
    });
  });

  group('IntlFallbackLanguage', () {
    test('default', () {
      expect(IntlFallbackLanguage().defaultFallback, equals('en'));
      expect(IntlFallbackLanguage(' ').defaultFallback, equals('en'));
      expect(IntlFallbackLanguage(' ES ').defaultFallback, equals('es'));
    });

    test('getDefined: only if explicitly defined', () {
      var implicit = IntlFallbackLanguage();
      expect(implicit.get('pt'), equals('en'));
      expect(implicit.getDefined('pt'), isNull);
      expect(IntlFallbackLanguage(' ').getDefined('pt'), isNull);

      implicit.set('PT', 'ES');
      expect(implicit.getDefined('pt'), equals('es'));
      expect(implicit.getDefined('fr'), isNull);

      expect(IntlFallbackLanguage('en').getDefined('pt'), equals('en'));
    });

    test('set, remove and clear', () {
      var fallback = IntlFallbackLanguage('es')
        ..set('de', 'en')
        ..set('it', 'fr');

      expect(fallback.fallbacks, equals({'de': 'en', 'it': 'fr'}));

      expect(fallback.remove(' DE '), equals('en'));
      expect(fallback.remove('de'), isNull);
      expect(fallback.get('de'), equals('es'));
      expect(fallback.get('it'), equals('fr'));

      fallback.clear();
      expect(fallback.fallbacks, isEmpty);
      expect(fallback.get('it'), equals('es'));
    });
  });
}
