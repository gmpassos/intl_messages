import 'package:intl_messages/src/intl_messages_tools.dart';
import 'package:test/test.dart';

void main() {
  group('IntlRawEntry', () {
    test('parse', () {
      var entry = IntlRawEntry.parse(' a = b=c ')!;
      expect(entry.key, equals('a'));
      expect(entry.msg, equals('b=c'));
      expect(entry.exists, isTrue);

      expect(IntlRawEntry.parse('  '), isNull);
      expect(IntlRawEntry.parse('abc'), isNull);
      expect(IntlRawEntry.parse('=abc'), isNull);
      expect(IntlRawEntry.parse('  ', strict: true), isNull);
      expect(() => IntlRawEntry.parse('abc', strict: true), throwsStateError);
    });

    test('fromLines', () {
      expect(IntlRawEntry.fromLines(null), isNull);
      expect(IntlRawEntry.fromLines(['a=1', 'abc']), hasLength(2));
      expect(
        () => IntlRawEntry.fromLines(['a=1', 'abc'], strict: true),
        throwsStateError,
      );
    });

    test('copyWith and toString', () {
      var entry = IntlRawEntry('a', '1');
      expect(entry.copyWith().msg, equals('1'));
      expect(entry.copyWith(msg: '2').toString(), equals('a: 2'));
      expect(IntlRawEntry('a').toString(), equals('a:?'));
      expect(IntlRawEntry('a').exists, isFalse);
    });

    test('equals, and == only by key', () {
      var entry = IntlRawEntry('a', '1');
      var other = IntlRawEntry('a', '2');

      expect(entry.equals(entry), isTrue);
      expect(entry.equals(IntlRawEntry('a', '1')), isTrue);
      expect(entry.equals(other), isFalse);
      expect(entry.equals(other, checkMsg: false), isTrue);
      expect(entry.equals(IntlRawEntry('b', '1')), isFalse);

      expect(entry, equals(other));
      expect(entry.hashCode, equals(other.hashCode));
      expect(entry, isNot(equals(IntlRawEntry('b', '1'))));
    });
  });

  group('List<IntlRawEntry?>', () {
    test('toIntlFileContent: resolves the entries without a message', () async {
      var entries = [
        IntlRawEntry('a', '1'),
        null,
        IntlRawEntry('b'),
        IntlRawEntry('c'),
        null,
      ];

      expect(await entries.toIntlFileContent(), equals('a=1\n\nb=\nc=\n'));
      expect(
        await entries.toIntlFileContent(
          resolver: (key, msg) async => key == 'b' ? ' 2 ' : null,
        ),
        equals('a=1\n\nb=2\nc=\n'),
      );
    });

    test('checkIntlEntries: empty', () {
      var logs = <String>[];
      void log(String type, Object? msg) => logs.add('$type: $msg');

      expect(checkIntlEntries([], log: log), isNull);
      expect(checkIntlEntries([], file: 'a.intl', log: log), isNull);
      expect(
        logs,
        equals([
          'CHECK: Empty `intl` file.',
          'CHECK: Empty `intl` file: a.intl',
        ]),
      );
    });
  });
}
