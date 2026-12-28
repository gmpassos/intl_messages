import 'package:intl_messages/intl_messages.dart';
import 'package:test/test.dart';

void main() {
  final en = IntlLocale('en');
  final fr = IntlLocale('fr');
  final xx = IntlLocale('xx');

  setUp(() => IntlLocale.setDefaultLocale('pt'));

  test('msg: in the default locale', () {
    expect(IntlBasicDictionary.msg('help'), equals('ajuda'));
    expect(IntlBasicDictionary.msg(' HELP '), equals('ajuda'));
  });

  test('msg: unknown key or language', () {
    expect(IntlBasicDictionary.msg('', en), isNull);
    expect(IntlBasicDictionary.msg('unknown key', en), equals('unknown key'));
    expect(IntlBasicDictionary.msg('help', xx), equals('help'));
    expect(IntlBasicDictionary.msg('help', xx, xx), isNull);
    expect(IntlBasicDictionary.msgUpperCaseInitials('help', xx, xx), isNull);
  });

  test('buildMsg', () {
    expect(
      IntlBasicDictionary.buildMsg('last N days', ['7'], en),
      equals('last 7 days'),
    );
    // Without the value of the variable:
    expect(
      IntlBasicDictionary.buildMsg('last N days', [], en),
      equals('last  days'),
    );
    expect(IntlBasicDictionary.buildMsg('last N days', ['7'], xx, xx), isNull);
  });

  // November was in English.
  test('months in French', () {
    const months = [
      ('january', 'janvier'),
      ('february', 'février'),
      ('march', 'mars'),
      ('april', 'avril'),
      ('may', 'mai'),
      ('june', 'juin'),
      ('july', 'juillet'),
      ('august', 'août'),
      ('september', 'septembre'),
      ('october', 'octobre'),
      ('november', 'novembre'),
      ('december', 'décembre'),
    ];

    for (var (i, (key, name)) in months.indexed) {
      expect(IntlBasicDictionary.msg(key, fr), equals(name));
      expect(IntlBasicDictionary.msg('month${i + 1}', fr), equals(name));
    }
  });

  test('decimalDelimiter: default locale and unknown language', () {
    expect(IntlBasicDictionary.decimalDelimiter(), equals(','));
    expect(IntlBasicDictionary.decimalDelimiter(xx), equals('.'));
    expect(IntlBasicDictionary.decimalDelimiter(xx, xx), equals('.'));
  });
}
