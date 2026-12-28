import 'package:intl_messages/intl_messages.dart';
import 'package:test/test.dart';

void main() {
  group('Message', () {
    test('line: description', () {
      expect(Message.line('foo=bar').hasDescription, isFalse);
      expect(Message.line('foo=bar ## ').description, isNull);

      var msg = Message.line(' foo = bar ## Some description ');
      expect(msg.key, equals('foo'));
      expect(msg.build(), equals('bar'));
      expect(msg.description, equals('Some description'));
      expect(msg.hasDescription, isTrue);

      // The last `##` starts the description:
      expect(Message.line('foo=a ## b ## c').build(), equals('a ## b'));
      // Nothing before it: it's the message.
      expect(Message.line('foo=## b').build(), equals('## b'));
    });

    test('line: `=` in the message, and without `=`', () {
      expect(Message.line('foo=a=b').build(), equals('a=b'));
      expect(Message.line('foo=').build(), equals(''));
      expect(() => Message.line('foo'), throwsA(isA<Error>()));
    });

    test('entry: list', () {
      var msg = Message.entry(['foo', ' The \$x ', ' Desc ']);
      expect(msg.key, equals('foo'));
      expect(msg.build({'x': 1}), equals('The 1'));
      expect(msg.description, equals('Desc'));

      expect(Message.entry(['foo', 'bar']).description, isNull);
    });

    test('entry: map with the short names', () {
      var msg = Message.entry({'key': 1, 'val': 2, 'desc': 'Number'});
      expect(msg.key, equals('1'));
      expect(msg.build(), equals('2'));
      expect(msg.description, equals('Number'));

      var msg2 = Message.entry({'key': 'a', 'value': 'b', 'description': ' '});
      expect(msg2.description, isNull);
    });

    test('entry: invalid', () {
      expect(() => Message.entry('foo=bar'), throwsArgumentError);
      expect(() => Message.entry({'value': 'bar'}), throwsArgumentError);
      expect(() => Message.entry(null), throwsArgumentError);
    });

    test('toString builds the message', () {
      expect(Message.line('foo=The \$x!').toString(), equals('The !'));
    });

    // The parsed values are in a `List`, that is only equal to itself: two
    // messages were never equal.
    test('== and hashCode', () {
      const texts = [
        'foo=bar',
        'foo=The \$x!',
        'foo={one[n]:1 email|other[n]:\$n emails}',
      ];

      for (var text in texts) {
        expect(Message.line(text), equals(Message.line(text)));
        expect(
          Message.line(text).hashCode,
          equals(Message.line(text).hashCode),
        );
      }

      expect({for (var text in texts) Message.line(text)}, hasLength(3));
      expect(Message.line('foo=x'), isNot(equals(Message.line('fuz=x'))));
      expect(
        Message.line('foo={one[n]:x}'),
        isNot(equals(Message.line('foo={one[m]:x}'))),
      );
    });
  });

  group('LocalizedMessage', () {
    test('build, == and toString', () {
      var en = IntlLocale('en');
      var msg = Message.line('foo=The \$x ## Desc');
      var localized = LocalizedMessage(en, 'foo', msg);

      expect(localized.build({'x': 'A'}), equals('The A'));
      expect(localized.description, equals('Desc'));
      expect(localized.toString(), contains('IntlLocale{en}'));

      var same = LocalizedMessage(en, 'foo', Message.line('foo=The \$x'));
      expect(localized, equals(same));
      expect(localized.hashCode, equals(same.hashCode));
      expect(
        localized,
        isNot(equals(LocalizedMessage(IntlLocale('fr'), 'foo', msg))),
      );
    });
  });

  group('MessageVariable', () {
    test('build', () {
      var variable = MessageVariable('x');
      expect(variable.build(null), equals(''));
      expect(variable.build({}), equals(''));
      expect(variable.build({'y': 1}), equals(''));
      expect(variable.build({'x': null}), equals(''));
      expect(variable.build({'x': 1}), equals('1'));
    });

    test('== and hashCode', () {
      expect(MessageVariable('x'), equals(MessageVariable('x')));
      expect(MessageVariable('x'), isNot(equals(MessageVariable('y'))));
      expect(
        MessageVariable('x').hashCode,
        equals(MessageVariable('x').hashCode),
      );
    });
  });

  group('MessageValue', () {
    String build(Object? value, [Map<String, dynamic>? variables]) =>
        MessageValue(value).build(variables);

    test('variables and escapes', () {
      expect(build(r'$a-$b', {'a': 1, 'b': 2}), equals('1-2'));
      expect(build(r'\$a $a', {'a': 1}), equals(r'$a 1'));
      expect(build(r'a\nb\rc'), equals('a\nb\rc'));
      expect(build(''), equals(''));
    });

    test('list', () {
      expect(build(['a ', r'$x', 1, r'{one[x]: !}'], {'x': 1}), 'a 11 !');
    });

    test('a block between texts', () {
      expect(
        build(r'You have {one[n]:1 email|other[n]:$n emails}, $user.', {
          'n': 5,
          'user': 'Joe',
        }),
        equals('You have 5 emails, Joe.'),
      );
    });

    test('many blocks', () {
      const text = '{one[a]:A|other[a]:As} and {one[b]:B|other[b]:Bs}';
      expect(build(text, {'a': 1, 'b': 5}), equals('A and Bs'));
    });

    test('a block in many lines', () {
      expect(
        build('{one[n]:line 1\nline 2|other[n]:x}', {'n': 1}),
        equals('line 1\nline 2'),
      );
    });

    test('braces that are not a block', () {
      expect(build('a {} b'), equals('a {} b'));
      expect(build('a } b'), equals('a } b'));
      expect(build('a { b'), equals('a { b'));
    });

    // The time doubled for each character after a `{` never closed: about 4
    // seconds for 26 of them, and years for a common message.
    test('a long text after a `{` never closed', () {
      var text = 'a { ${'long text ' * 1000}';
      expect(build(text), equals(text));
    }, timeout: Timeout(Duration(seconds: 10)));
  });

  group('MessageBlock', () {
    const plural =
        r'zero[n]:none|one[n]:one|two[n]:two|many[n]:many $n|other[n]:other $n';

    String build(String block, [Map<String, dynamic>? variables]) =>
        MessageBlock(block).build(variables);

    test('numbers, and numbers as text', () {
      const expected = {
        'none': [0, 0.0, '0', 'zero', 'ZERO', 'null', '0.0', '0,0', 0.00001],
        'one': [1, 1.0, '1', 'one', 'One', '1.0', '1,0', 1.00001],
        'two': [2, 2.0, '2', 'two', 'TWO', '2.0', '2,0', 1.99999],
        'many 3': [3, '3'],
        'many 2.5': [2.5, '2.5'],
        'other -1': [-1, '-1'],
        'other 1.5': [1.5, '1.5'],
      };

      for (var e in expected.entries) {
        for (var n in e.value) {
          expect(build(plural, {'n': n}), equals(e.key), reason: 'n: $n');
        }
      }
    });

    test('the variable is not defined', () {
      expect(build(plural), equals('none'));
      expect(build(plural, {}), equals('none'));
      expect(build(plural, {'x': 1}), equals('none'));

      // Without a branch for zero:
      const noZero = r'one[n]:one|two[n]:two|many[n]:many|other[n]:other';
      expect(build(noZero), equals('other'));
      expect(build(noZero, {'x': 1}), equals('other'));
      expect(build('one[n]:one'), equals(''));
    });

    test('a value that is not a number', () {
      expect(build(r'one[n]:one|other[n]:other $n', {'n': 'x'}), 'other x');
      expect(build(r'one[n]:one|default $n', {'n': 'x'}), equals('default x'));
      expect(build(r'one[n]:one|two[n]:two', {'n': 'x'}), equals(''));
    });

    test('the default branch has priority over `other`, if none matches', () {
      expect(build('other[n]:other|default', {'n': 'x'}), equals('default'));
      expect(build('other[n]:other|default', {'n': 5}), equals('other'));
    });

    test('the order of the branches is not relevant', () {
      const block = 'other[n]:other|many[n]:many|one[n]:one|zero[n]:zero';
      expect(build(block, {'n': 0}), equals('zero'));
      expect(build(block, {'n': 1}), equals('one'));
      expect(build(block, {'n': 9}), equals('many'));
      expect(build(block, {'n': -9}), equals('other'));
    });

    test('types: case, spaces, unknown and without variable', () {
      expect(build(' ONE [ n ] :one|Other[n]:other', {'n': 1}), equals('one'));
      expect(build('foo[n]:foo|one[n]:one', {'n': 5}), equals('foo'));
      expect(build('foo:foo|one[n]:one', {'n': 5}), equals('foo'));
      expect(build('one:one|other:other', {'n': 1}), equals('other'));
      expect(build('Zero:zero|other:other', {'n': 1}), equals('zero'));
    });

    test('escaped `|` and empty branches', () {
      expect(build(r'one[n]:a\|b\|c|other[n]:d', {'n': 1}), equals('a|b|c'));
      expect(build(r'other[n]:d|one[n]:a\|', {'n': 1}), equals('a|'));
      expect(build('||one[n]:a||', {'n': 1}), equals('a'));
      expect(build('one[n]:', {'n': 1}), equals(''));
    });

    test('== and hashCode', () {
      expect(MessageBlock(plural), equals(MessageBlock(plural)));
      expect(
        MessageBlock(plural).hashCode,
        equals(MessageBlock(plural).hashCode),
      );
      expect(MessageBlock('one[n]:a'), isNot(equals(MessageBlock('a'))));
      expect(
        MessageBlock('one[n]:a'),
        isNot(equals(MessageBlock('one[n]:a|other[n]:b'))),
      );
    });
  });
}
