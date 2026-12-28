import 'dart:math';
import 'dart:typed_data';

import 'package:intl_messages/intl_messages.dart';
import 'package:intl_messages/src/compressed_text.dart';
import 'package:resource_portable/resource.dart' show Resource;
import 'package:test/test.dart';

void main() {
  group('CompressedText', () {
    void checkText(String text, {required bool compressed}) {
      var compressedText = CompressedText(text);
      expect(compressedText.isCompressed, equals(compressed));
      expect(compressedText.text == text, isTrue);
      expect(compressedText.text == text, isTrue, reason: '2nd time');
    }

    test('short, or not compressible', () {
      checkText('', compressed: false);
      checkText('key=value', compressed: false);
      checkText('a' * (CompressedText.minimumLength - 1), compressed: false);
      checkText('\uFEFF${'key=value\n' * 1000}', compressed: false);

      var random = Random(123);
      checkText(
        String.fromCharCodes(List.generate(5000, (_) => random.nextInt(128))),
        compressed: false,
      );
    });

    test('lengths of literals and matches', () {
      var random = Random(456);
      String literals(int length) => String.fromCharCodes(
        List.generate(length, (_) => 33 + random.nextInt(90)),
      );

      // Around the limits of the encoding: 15, 15 + 255, 15 + 255 * 2
      for (var length in [
        0, 1, 3, 4, 14, 15, 16, 18, 19, 20, 269, 270, 271, //
        273, 274, 275, 524, 525, 526, 529, 530,
      ]) {
        checkText(
          '${'=' * 3000}${literals(length)}${'-' * length}${literals(length)}',
          compressed: true,
        );
      }
    });

    test('messages in many languages, longer than the 64 KB window', () {
      var random = Random(789);
      const words = ['order', 'Преглед', '注文する', 'طلب', 'ação', '😀', r'$n'];

      var text = StringBuffer();
      for (var i = 0; i < 8000; ++i) {
        var value = List.generate(
          1 + random.nextInt(8),
          (_) => words[random.nextInt(words.length)],
        ).join(' ');
        text.writeln('msgKey$i=$value');
      }

      checkText(text.toString(), compressed: true);

      var compressedText = CompressedText(text.toString());
      expect(compressedText.compressedLength, lessThan(text.length));
    });
  });

  group('IntlMessages: built when needed', () {
    var packageCount = 0;

    // Long enough to be compressed:
    var filler = [for (var i = 0; i < 200; ++i) 'filler$i=text $i'].join('\n');

    IntlMessages createMessages(Map<String, String> contents) {
      IntlLocale.setDefaultLocale('en');
      var messages = IntlMessages.package('test-lazy-${++packageCount}');
      for (var e in contents.entries) {
        messages.registerMessages(e.key, e.value);
      }
      return messages;
    }

    test('only the locales in use', () async {
      var messages = createMessages({
        'en': 'foo=x:\$n ## The foo\n$filler',
        'fr': 'foo=a:\$n\n$filler',
        'pt': 'foo=b:\$n\n$filler',
      });

      expect(messages.getRegisteredLocales(), equals(['en', 'fr', 'pt']));
      expect(messages.getBuiltLocales(), isEmpty);

      expect(messages.buildMsg('foo', {'n': 1}), equals('x:1'));
      expect(messages.msg('foo').description, equals('The foo'));
      expect(messages.buildMsg('filler199'), equals('text 199'));
      expect(messages.getBuiltLocales(), equals(['en']));

      await messages.setLocale('pt');
      expect(messages.buildMsg('foo', {'n': 2}), equals('b:2'));
      expect(messages.getBuiltLocales(), equals(['en', 'pt']));

      expect(
        messages.msg('foo', preferredLocale: 'fr').build({'n': 3}),
        equals('a:3'),
      );
      expect(messages.getBuiltLocales(), equals(['en', 'fr', 'pt']));
    });

    test('a missing key only builds the locale that has it', () {
      var messages = createMessages({
        'en': 'foo=x\n$filler',
        'fr': 'foo=a\n$filler',
        'pt': 'foo=b\nonlyPt=c\n$filler',
      });

      expect(messages.msg('missing').exists, isFalse);
      expect(messages.msg('missing').exists, isFalse, reason: '2nd time');
      expect(messages.getBuiltLocales(), isEmpty);

      expect(messages.buildMsg('onlyPt'), equals('c'));
      expect(messages.getBuiltLocales(), equals(['pt']));
    });

    test('a missing key with a defined fallback language', () async {
      var messages = createMessages({
        'ar': 'k1=ar1\nk2=ar2 ## ar desc\n$filler',
        'en': 'k1=en1\nk2=en2 ## en desc\nonlyEn=en3\n$filler',
        'es': 'k1=es1\nk2=es2 ## es desc\n$filler',
        'fr': 'k1=fr1\n$filler',
        'pt_BR': 'k3=br3\n$filler',
        'pt_PT': 'k1=pt1\n$filler',
      });
      await messages.setLocale('pt_BR');

      // Not defined: the first one, in the order of `IntlLocale`.
      expect(messages.fallbackLanguages.get('pt'), equals('en'));
      expect(messages.fallbackLanguages.getDefined('pt'), isNull);
      expect(messages.buildMsg('k2'), equals('en2'));
      expect(messages.msg('k2').description, equals('en desc'));

      // Only of another language: the same.
      messages.fallbackLanguages.set('fr', 'ar');
      expect(messages.buildMsg('k2'), equals('en2'));

      messages.fallbackLanguages = IntlFallbackLanguage('es')..set('fr', 'ar');
      expect(messages.fallbackLanguages.getDefined('pt'), equals('es'));
      expect(messages.fallbackLanguages.getDefined('fr'), equals('ar'));
      expect(messages.buildMsg('k3'), equals('br3'));
      expect(messages.buildMsg('k1'), equals('pt1'), reason: 'Same language');
      expect(messages.buildMsg('k2'), equals('es2'));
      expect(messages.msg('k2').description, equals('es desc'));
      expect(messages.msg('onlyEn').exists, isFalse, reason: 'Not searched');
      expect(messages.msg('missing').exists, isFalse);

      // The fallback of the preferred language, not of the current one:
      String french(String key) =>
          messages.msg(key, preferredLocale: 'fr').build();
      expect(french('k1'), equals('fr1'));
      expect(french('k2'), equals('ar2'));
      expect(french('k3'), equals('br3'), reason: 'Current before fallback');
    });

    test('the fallback language avoids building the others', () async {
      var messages = createMessages({
        'ar': 'foo=a\nbar=b\n$filler',
        'en': 'foo=x\nbar=y\n$filler',
        'pt': 'foo=c\n$filler',
      });
      messages.fallbackLanguages = IntlFallbackLanguage('ar');
      await messages.setLocale('pt');

      expect(messages.buildMsg('bar'), equals('b'));
      expect(messages.getBuiltLocales(), equals(['ar']));
    });

    test('a key written with escapes', () {
      for (var content in [
        r'{"caf\u00e9": "x", "a\/b": "y", "other": "z"}',
        'other: z\n${r'"caf\xe9": x'}\n${r'"a\/b": y'}\n',
      ]) {
        // A new table for each key: the first one found builds the messages.
        expect(createMessages({'en': content}).buildMsg('café'), equals('x'));
        expect(createMessages({'en': content}).buildMsg('a/b'), equals('y'));
      }
    });

    test('JSON, YAML and unknown formats', () {
      var json = [for (var i = 0; i < 200; ++i) '"k$i": "v$i"'].join(', ');
      var yaml = [for (var i = 0; i < 200; ++i) 'k$i: v$i'].join('\n');

      for (var content in ['{$json}', yaml]) {
        var messages = createMessages({'en': content});
        expect(messages.buildMsg('k199'), equals('v199'));
      }

      var messages = createMessages({'en': '???'});
      expect(messages.getRegisteredLocales(), equals(['en']));
      expect(messages.msg('???').exists, isFalse);
    });

    test('LocalizedMessages with a list of messages', () {
      var localizedMessages = LocalizedMessages(IntlLocale('en'), [
        Message.line('foo=x'),
      ]);
      expect(localizedMessages.isBuilt, isTrue);
      expect(localizedMessages.msg('foo')?.build(), equals('x'));

      localizedMessages.loadMessages([Message.keyValue('foo', 'y')]);
      expect(localizedMessages.msg('foo')?.build(), equals('y'));

      localizedMessages.clearMessages();
      expect(localizedMessages.msg('foo'), isNull);
    });
  });

  test('IntlMessages.compressor', () {
    // Keeps the bytes here, and "compresses" them to their index.
    var stored = <Uint8List>[];
    var decompressCount = 0;
    var compressor = IntlCompressor(
      compress: (bytes) {
        stored.add(bytes);
        return [stored.length - 1];
      },
      decompress: (bytes) {
        ++decompressCount;
        return stored[bytes.single];
      },
    );

    var text = 'foo=não\n' * 1000;
    var byDefault = CompressedText(text);

    expect(IntlMessages.compressor, isNull);
    IntlMessages.compressor = compressor;
    addTearDown(() => IntlMessages.compressor = null);

    var custom = CompressedText(text);
    expect(custom.compressedLength, equals(1));

    var messages = IntlMessages.package('test-compressor')
      ..registerMessages('en', text);
    expect(stored.length, equals(2));
    expect(decompressCount, equals(0), reason: 'Only when needed');
    expect(messages.buildMsg('foo'), equals('não'));
    expect(decompressCount, equals(1));

    // Too short, or not reduced: kept as they are.
    expect(CompressedText('foo=x').text, equals('foo=x'));
    expect(stored.length, equals(2));
    IntlMessages.compressor = IntlCompressor(
      compress: (bytes) => bytes,
      decompress: (_) => throw StateError('Not compressed'),
    );
    expect(CompressedText(text).isCompressed, isFalse);

    // Each text is restored by the algorithm that compressed it:
    expect(custom.text, equals(text));
    IntlMessages.compressor = null;
    expect(custom.text, equals(text));
    expect(byDefault.text, equals(text));
  });

  test('IntlResourceContent keeps its content', () async {
    var content = 'foo=x\n' * 1000;
    var resource = Resource('msgs-en.intl');

    var resourceContent = IntlResourceContent('en', resource, content);
    expect(resourceContent.hasContent, isTrue);
    expect(await resourceContent.getContent(), equals(content));

    resourceContent.reset();
    expect(resourceContent.hasContent, isFalse);

    expect(IntlResourceContent('en', resource).hasContent, isFalse);
  });
}
