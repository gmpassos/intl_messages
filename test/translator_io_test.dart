@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_openai/dart_openai.dart';
import 'package:intl_messages/intl_messages.dart';
import 'package:intl_messages/src/intl_messages_tools.dart';
import 'package:intl_messages/src/intl_messages_tools_io.dart';
import 'package:intl_messages/src/translator_console.dart';
import 'package:intl_messages/src/translator_io.dart';
import 'package:intl_messages/src/translator_openai.dart';
import 'package:test/test.dart';

void main() {
  final en = IntlLocale('en');
  final fr = IntlLocale('fr');

  late Directory directory;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('intl_messages_test-');
  });

  tearDown(() => directory.deleteSync(recursive: true));

  group('TranslatorCacheDirectory', () {
    late List<String> logs;
    late TranslatorCacheDirectory cache;

    setUp(() {
      logs = [];
      cache = TranslatorCacheDirectory(
        directory,
        logger: (o) => logs.add('$o'),
      );
    });

    // The only file in the cache.
    File cacheFile() =>
        directory.listSync(recursive: true).whereType<File>().single;

    test('the directory needs to exist', () {
      expect(
        () => TranslatorCacheDirectory(Directory('${directory.path}/none')),
        throwsStateError,
      );
    });

    test('store and get', () {
      expect(cache.get('hello', 'Hello', en, fr), isNull);
      expect(cache.store('hello', 'Hello', 'Bonjour', en, fr), isTrue);

      expect(cache.get('hello', 'Hello', en, fr), equals('Bonjour'));
      // Other case and spaces:
      expect(cache.get('hello', ' HELLO ', en, fr), equals('Bonjour'));
      expect(cache.get('hello', 'Hello', fr, en), isNull);
      expect(logs, isEmpty);

      // The message changed:
      expect(cache.get('hello', 'Hi', en, fr), isNull);
      expect(logs.single, startsWith('[WARNING] Not matching `message`'));

      expect(cache.store('hello', 'Hi', 'Salut', en, fr), isTrue);
      expect(cache.get('hello', 'Hi', en, fr), equals('Salut'));
    });

    // The key of the file was compared with the one of its name, without these
    // characters: the entry was never found, and was translated again.
    test('keys with other characters than letters, numbers and `_`', () {
      for (var key in ['a-b', 'a.b', 'title: main', 'ação']) {
        cache.store(key, 'Hello $key', 'Bonjour $key', en, fr);
        expect(cache.get(key, 'Hello $key', en, fr), equals('Bonjour $key'));
      }
    });

    test('two keys with the same file name are not mixed', () {
      cache.store('a-b', 'Hello', 'Bonjour', en, fr);
      expect(cache.get('a.b', 'Hello', en, fr), isNull);
      expect(logs.single, startsWith('[ERROR] Invalid `key`'));
    });

    test('invalid files', () {
      cache.store('hello', 'Hello', 'Bonjour', en, fr);
      var file = cacheFile();
      var valid = json.decode(file.readAsStringSync()) as Map;

      void checkInvalid(Object content, String? log) {
        logs.clear();
        file.writeAsStringSync(json.encode(content));
        expect(cache.get('hello', 'Hello', en, fr), isNull);
        expect(logs, log == null ? isEmpty : [startsWith(log)]);
      }

      checkInvalid(['Bonjour'], null);
      checkInvalid({...valid, 'from': 'de'}, '[ERROR] Invalid `from`');
      checkInvalid({...valid, 'to': 'de'}, '[ERROR] Invalid `to`');
      checkInvalid({...valid, 'key': 'bye'}, '[ERROR] Invalid `key`');
    });

    test('error storing', () {
      cache.store('hello', 'Hello', 'Bonjour', en, fr);
      var path = cacheFile().path;
      // A directory in the place of the file:
      File(path).deleteSync();
      Directory(path).createSync();

      expect(cache.store('hello', 'Hello', 'Bonjour', en, fr), isFalse);
      expect(logs.single, startsWith('[ERROR] Error storing'));
    });

    test('used by a Translator', () async {
      cache.store('my-key', 'Hello', 'Bonjour', en, fr);
      var translator = _TranslatorOnlyCache(cache);
      expect(
        await translator.translate({'my-key': 'Hello'}, en, fr),
        equals({'my-key': 'Bonjour'}),
      );
    });
  });

  group('TranslatorConsole', () {
    // Runs [body] with [input] as the lines typed in the console, and returns
    // its result and what was written.
    Future<(T, String)> runConsole<T>(
      List<String> input,
      FutureOr<T> Function() body,
    ) async {
      var output = _FakeStdout();
      var result = await IOOverrides.runZoned(
        () async => await body(),
        stdin: () => _FakeStdin(input),
        stdout: () => output,
      );
      return (result, output.text.toString());
    }

    test('without confirmation', () async {
      var logs = <String>[];
      var translator = TranslatorConsole(logger: (o) => logs.add('$o'));
      expect(translator.maxBlockLength, greaterThan(100000));

      var (result, output) = await runConsole(
        [' Bonjour ', 'Au revoir'],
        () => translator.translate(
          {'hello': 'Hello\n  world', 'bye': 'Bye'},
          en,
          fr,
          confirm: false,
        ),
      );

      expect(result, equals({'hello': 'Bonjour', 'bye': 'Au revoir'}));
      expect(output, contains('MESSAGE[hello] FROM `en` (English)'));
      expect(output, contains('TO `fr` (French)'));
      expect(output, contains('Hello world\n'));
      expect(output, isNot(contains('CONFIRM')));
      expect(logs, contains('Translated> hello: Bonjour'));
    });

    test('asks again until confirmed', () async {
      var (result, output) = await runConsole([
        'Bonjoru',
        'n',
        'Bonjour',
        ' Yes ',
      ], () => TranslatorConsole().promptTranslation('hello', 'Hello', en, fr));

      expect(result, equals('Bonjour'));
      expect('CONFIRM TRANSLATION'.allMatches(output), hasLength(2));
      expect(output, contains('`Bonjoru`'));
    });

    test('confirmTranslation', () async {
      Future<bool> confirm(List<String> input) async {
        var (ok, _) = await runConsole(
          input,
          () => TranslatorConsole().confirmTranslation('a', 'b', en, fr),
        );
        return ok;
      }

      for (var answer in ['y', 'Y', 'yes', 's', 'sim', 'ok']) {
        expect(await confirm([answer]), isTrue, reason: answer);
      }
      for (var answer in ['n', '', 'yy']) {
        expect(await confirm([answer]), isFalse, reason: answer);
      }
      // End of the input:
      expect(await confirm([]), isFalse);
    });
  });

  // `prompt`, with a local server in the place of the OpenAI API.
  group('TranslatorOpenAI.prompt', () {
    late HttpServer server;
    late List<Map<String, dynamic>> requests;
    late List<(int, Object)> responses;
    late String prevBaseUrl;

    Map<String, Object?> completion(List<String?> contents) => {
      'id': 'test',
      'created': 0,
      'choices': [
        for (var content in contents)
          {
            'index': 0,
            'message': {'role': 'assistant', 'content': content},
          },
      ],
      'usage': <String, Object?>{},
    };

    setUp(() async {
      requests = [];
      responses = [];

      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        var body = await utf8.decodeStream(request);
        requests.add({
          'path': request.uri.path,
          'authorization': request.headers.value('authorization'),
          ...json.decode(body) as Map<String, dynamic>,
        });

        var (status, content) = responses.removeAt(0);
        request.response
          ..statusCode = status
          ..headers.contentType = ContentType.json
          ..write(json.encode(content));
        await request.response.close();
      });

      prevBaseUrl = OpenAI.baseUrl;
      OpenAI.baseUrl = 'http://127.0.0.1:${server.port}';
    });

    tearDown(() async {
      OpenAI.baseUrl = prevBaseUrl;
      await server.close(force: true);
    });

    test('request and response', () async {
      responses.add((200, completion([' a=Un '])));

      var logs = <String>[];
      var translator = TranslatorOpenAI(
        apiKey: 'test-key',
        model: 'test-model',
        logger: (o) => logs.add('$o'),
      );
      var response = await translator.prompt('a=One', instruction: 'To French');

      expect(response, equals('a=Un'));
      expect(logs, contains('OPEN-AI PROMPT> a=One'));

      var request = requests.single;
      expect(request['path'], equals('/v1/chat/completions'));
      expect(request['authorization'], equals('Bearer test-key'));
      expect(request['model'], equals('test-model'));

      var messages = request['messages'] as List;
      expect(messages, hasLength(2));
      expect(json.encode(messages[0]), contains('To French'));
      expect(messages[1]['role'], equals('user'));
      expect(json.encode(messages[1]), contains('a=One'));
    });

    test('without instruction, choices or content', () async {
      var translator = TranslatorOpenAI(apiKey: 'test-key');

      responses.add((200, completion([])));
      expect(await translator.prompt('a=One'), isNull);
      expect(requests.single['messages'], hasLength(1));

      responses.add((200, completion([' '])));
      expect(await translator.prompt('a=One', instruction: ''), isNull);
      expect(requests.last['messages'], hasLength(1));
    });

    test('too many requests (429): tries again', () async {
      const error = {
        'error': {'message': 'Rate limit'},
      };
      responses
        ..add((429, error))
        ..add((200, completion(['a=Un'])));

      var translator = TranslatorOpenAI(apiKey: 'test-key');
      expect(await translator.prompt('a=One'), equals('a=Un'));
      expect(requests, hasLength(2));
    });

    test('other errors are not tried again', () async {
      responses.add((
        401,
        {
          'error': {'message': 'Invalid key'},
        },
      ));

      var translator = TranslatorOpenAI(apiKey: 'test-key');
      await expectLater(
        translator.prompt('a=One'),
        throwsA(
          isA<RequestFailedException>().having(
            (e) => e.statusCode,
            'statusCode',
            401,
          ),
        ),
      );
      expect(requests, hasLength(1));
    });
  });

  group('.intl files', () {
    File createFile(String content) =>
        File('${directory.path}/msgs-en.intl')..writeAsStringSync(content);

    test('readIntlEntries', () {
      expect(readIntlEntries(File('${directory.path}/none.intl')), isNull);

      var entries = readIntlEntries(createFile('a=1\n\nb = 2\n'))!;
      expect(entries.map((e) => e?.key), equals(['a', null, 'b', null]));
      expect(entries.map((e) => e?.msg), equals(['1', null, '2', null]));
    });

    // The pattern of the line breaks also matched a `:` before them.
    test('readIntlEntries: Windows line breaks', () {
      var entries = readIntlEntries(createFile('a=Name:\r\n\r\nb=2\r\n'))!;
      expect(entries.map((e) => e?.msg), equals(['Name:', null, '2', null]));
    });

    test('checkIntlFile', () {
      var logs = <String>[];
      void log(String type, Object? msg) => logs.add('$type: $msg');

      expect(checkIntlFile(createFile('a=1\nb=2'), log: log), hasLength(2));
      expect(logs, isEmpty);

      expect(checkIntlFile(createFile('a=1\na=2'), log: log), isNull);
      expect(logs.first, contains('Duplicated'));

      logs.clear();
      expect(checkIntlFile(File('${directory.path}/none'), log: log), isNull);
      expect(logs.single, contains("Can't read"));

      // With the default log:
      expect(checkIntlFile(createFile('a=1\na=2')), isNull);
    });

    test('toIntlFileContent: the same content of the file', () async {
      const content = 'a=1\n\nb=2\n';
      var entries = readIntlEntries(createFile(content))!;
      expect(await entries.toIntlFileContent(), equals(content));
    });
  });
}

/// Fails to translate: all the entries need to be in its [cache].
class _TranslatorOnlyCache extends Translator {
  _TranslatorOnlyCache(TranslatorCache cache) : super(cache: cache);

  @override
  int get maxBlockLength => 1000;

  @override
  FutureOr<Map<String, String>?> translateBlock(
    Map<String, String> entries,
    IntlLocale fromLocale,
    IntlLocale toLocale,
    String fromLanguage,
    String toLanguage,
    bool confirm,
  ) => throw StateError('Not in the cache: $entries');
}

/// The lines typed in the console.
class _FakeStdin implements Stdin {
  final List<String> _lines;

  _FakeStdin(this._lines);

  @override
  String? readLineSync({
    Encoding encoding = systemEncoding,
    bool retainNewlines = false,
  }) => _lines.isEmpty ? null : _lines.removeAt(0);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Keeps what is written in the console.
class _FakeStdout implements Stdout {
  final StringBuffer text = StringBuffer();

  @override
  void write(Object? object) => text.write(object);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
