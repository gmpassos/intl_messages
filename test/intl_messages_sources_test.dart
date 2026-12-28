import 'package:intl_messages/intl_messages.dart';
import 'package:resource_portable/resource.dart' show Resource;
import 'package:test/test.dart';

void main() {
  // In a browser the files are served from `test/`:
  final isBrowser = createLocalesManager((_) async => false).isBrowserURI;
  final appPath = isBrowser ? 'app/' : 'test/app/';

  // `IntlMessages` instances are global: each test uses its own package.
  var packageCount = 0;
  IntlMessages createMessages([Map<String, String> contents = const {}]) {
    var messages = IntlMessages.package('sources-${++packageCount}');
    for (var e in contents.entries) {
      messages.registerMessages(e.key, e.value);
    }
    return messages;
  }

  setUp(() => IntlLocale.setDefaultLocale('en'));

  group('formats of the documents', () {
    // Registers [content] and returns its messages for [keys].
    List<String> build(String content, List<String> keys) {
      var messages = createMessages({'en': content});
      return keys.map((k) => messages.msg(k).build({'x': 5})).toList();
    }

    test('properties', () {
      expect(
        build('# Comment\r\na=1\r\n\r\n  b.c = \$x \r\nnot an entry\nd=', [
          'a',
          'b.c',
          'd',
        ]),
        equals(['1', '5', '']),
      );
    });

    test('properties: messages in many lines', () {
      const content =
          "a='''\nline 1\nline 2: \$x\n''' Description A\n"
          'b="""one line"""\n'
          "c=''''''\n"
          'd=4';

      expect(
        build(content, ['a', 'b', 'c', 'd']),
        equals(['line 1\nline 2: 5', 'one line', '', '4']),
      );

      var messages = createMessages({'en': content});
      expect(messages.msg('a').description, equals('Description A'));
      expect(messages.msg('b').description, isNull);
    });

    test('JSON', () {
      expect(
        build('{"a": "x: \$x", "b": 2, "c": ["1-", "\$x"]}', ['a', 'b', 'c']),
        equals(['x: 5', '2', '1-5']),
      );
    });

    test('JSON: invalid, uses the entries of its lines', () {
      expect(build('{\na=1\nb=2\n}', ['a', 'b']), equals(['1', '2']));
    });

    test('YAML: map', () {
      expect(
        build('# Comment\na: "x: \$x"\nb: 2\n', ['a', 'b']),
        equals(['x: 5', '2']),
      );
    });

    test('YAML: list', () {
      const content = '''
- key: a
  value: "x: \$x"
  description: Desc A
- value: without a key
- key: b
  val: 2
''';

      expect(build(content, ['a', 'b']), equals(['x: 5', '2']));

      var messages = createMessages({'en': content});
      expect(messages.msg('a').description, equals('Desc A'));
    });

    test('YAML: invalid, uses the entries of its lines', () {
      expect(build('a: b: c\nd=4', ['d']), equals(['4']));
      // Valid, but only a text:
      expect(build('a:b\nd=4', ['d']), equals(['4']));
    });
  });

  group('messages', () {
    test('msg, buildMsg, msgAsString and []', () {
      var messages = createMessages({'en': 'a=The \$x ## Desc'});

      expect(messages.buildMsg('a', {'x': 1}), equals('The 1'));
      expect(messages.msgAsString('a', {'x': 1}), equals('The 1'));

      var msg = messages['a'];
      expect(msg.intlMessages, same(messages));
      expect(msg.exists, isTrue);
      expect(msg.toString({'x': 1}), equals('The 1'));
      expect(msg.message?.description, equals('Desc'));
      expect(messages.toString(), contains(messages.packageName));
    });

    test('a missing message', () {
      var messages = createMessages({'en': 'a=1'});
      var msg = messages.msg('z');
      expect(msg.exists, isFalse);
      expect(msg.message, isNull);
      expect(msg.description, isNull);
      expect(msg.build(), equals(''));
    });

    test('preferredLocale', () {
      var messages = createMessages({
        'en': 'a=EN\nb=EN',
        'fr': 'a=FR',
        'pt_BR': 'a=PT',
      });

      String build(String key, Object? locale) =>
          messages.msg(key, preferredLocale: locale).build();

      expect(build('a', null), equals('EN'));
      expect(build('a', 'fr'), equals('FR'));
      expect(build('a', IntlLocale('pt')), equals('PT'));
      // Not in the preferred one, or not registered:
      expect(build('b', 'fr'), equals('EN'));
      expect(build('a', 'ko'), equals('EN'));
    });

    test('order of the locales: the current, its language, and others', () {
      var messages = createMessages({
        'pt_PT': 'a=PT\nb=PT',
        'pt_BR': 'a=BR',
        'en': 'a=EN\nb=EN\nc=EN',
      });

      IntlLocale.setDefaultLocale('pt_BR');
      expect(messages.msg('a').build(), equals('BR'));
      expect(messages.msg('b').build(), equals('PT'));
      expect(messages.msg('c').build(), equals('EN'));

      // Not registered: the other ones of its language.
      IntlLocale.setDefaultLocale('pt_MZ');
      expect(messages.msg('b').build(), equals('PT'));
    });

    test('setLocale: only for its instance', () async {
      var fr = createMessages({'en': 'a=EN', 'fr': 'a=FR'});
      var other = createMessages({'en': 'a=EN', 'fr': 'a=FR'});

      await fr.setLocale('fr');
      expect(await fr.setLocale('fr'), isFalse);
      expect(fr.currentLocale, equals(IntlLocale('fr')));
      expect(fr.msg('a').build(), equals('FR'));
      expect(other.msg('a').build(), equals('EN'));
    });

    test('registered locales', () {
      var messages = createMessages({'en': 'a=1', 'pt_BR': 'a=2'});
      expect(messages.hasAnyRegisteredLocalizedMessage, isTrue);
      expect(messages.hasRegisteredLocalizedMessage('pt-BR'), isTrue);
      expect(messages.hasRegisteredLocalizedMessage('fr'), isFalse);
      expect(messages.hasRegisteredLocalizedMessage(null), isFalse);
      expect(
        messages.getRegisteredIntLocales(),
        equals([IntlLocale('en'), IntlLocale('pt_BR')]),
      );

      messages.clearMessages();
      expect(messages.hasAnyRegisteredLocalizedMessage, isFalse);
      expect(messages.msg('a').exists, isFalse);
    });

    test('LocalizedMessages.clearMessages', () {
      var localizedMessages = LocalizedMessages(IntlLocale('en'), null);
      expect(localizedMessages.isBuilt, isTrue);

      localizedMessages.loadMessages([Message.line('a=1')]);
      expect(localizedMessages.msg('a')?.build(), equals('1'));

      localizedMessages.clearMessages();
      expect(localizedMessages.msg('a'), isNull);
    });
  });

  group('overrideMessages and fallbackMessages', () {
    test('priority', () {
      var messages = createMessages({'en': 'a=main\nb=main'})
        ..overrideMessages = createMessages({'en': 'a=override'})
        ..fallbackMessages = createMessages({'en': 'a=fall\nb=fall\nc=fall'});

      expect(messages.msg('a').build(), equals('override'));
      expect(messages.msg('b').build(), equals('main'));
      expect(messages.msg('c').build(), equals('fall'));
      expect(messages.msg('d').exists, isFalse);
    });

    test('notify the messages registered in them, while in use', () async {
      var override = createMessages();
      var fallback = createMessages();
      var messages = createMessages()
        ..overrideMessages = override
        ..fallbackMessages = fallback;

      var registered = <String>[];
      messages.onRegisterLocalizedMessages.listen(registered.add);

      override.registerMessages('en', 'a=1');
      fallback.registerMessages('fr', 'a=1');
      await Future.delayed(Duration(milliseconds: 10));
      expect(registered, equals(['en', 'fr']));

      messages
        ..overrideMessages = null
        ..fallbackMessages = null;
      override.registerMessages('pt', 'a=1');
      fallback.registerMessages('pt', 'a=1');
      await Future.delayed(Duration(milliseconds: 10));
      expect(registered, hasLength(2));
    });

    test('an instance is not its own override or fallback', () {
      var messages = createMessages();
      messages
        ..overrideMessages = messages
        ..fallbackMessages = messages;
      expect(messages.overrideMessages, isNull);
      expect(messages.fallbackMessages, isNull);
    });
  });

  group('IntlKey', () {
    test('variables and provider', () {
      var messages = createMessages({'en': 'a=x: \$x'});
      var x = 0;

      var key = messages.key('a', variablesProvider: () => {'x': ++x});
      expect(key.message, equals('x: 1'));
      expect(key.message, equals('x: 2'));

      expect(messages.key('a', variables: {'x': 5}).message, equals('x: 5'));
      expect(
        messages.key('a').withVariablesProvider(() => {'x': 9}).message,
        equals('x: 9'),
      );
      expect(key.toString(), contains('key: a'));
    });

    test('singleCall', () {
      var messages = createMessages({'en': 'a=EN', 'fr': 'a=FR'});
      var single = messages.key('a')..singleCall = true;
      var key = messages.key('a');

      expect((single.message, key.message), equals(('EN', 'EN')));
      IntlLocale.setDefaultLocale('fr');
      expect((single.message, key.message), equals(('EN', 'FR')));
    });
  });

  group('resources', () {
    test('registerMessagesResource*', () async {
      var messages = createMessages();
      var path = '${appPath}msgs-fr.intl';

      expect(await messages.registerMessagesResourcePath(path), isTrue);
      expect(messages.getRegisteredLocales(), equals(['fr']));
      expect(messages.msg('bye').build(), equals('Au revoir !'));

      expect(
        await messages.registerMessagesResources([
          Resource('${appPath}msgs-en.intl'),
          Resource('${appPath}msgs-pt_BR.intl'),
        ]),
        isTrue,
      );
      expect(messages.getRegisteredLocales(), equals(['fr', 'en', 'pt_BR']));

      expect(await messages.registerMessagesResources([]), isFalse);
      expect(await messages.registerMessagesResourcesContents([]), isFalse);
    });

    test('IntlResourceContent: from its resource', () async {
      var messages = createMessages();
      var content = IntlResourceContent(
        'fr',
        Resource('${appPath}msgs-fr.intl'),
      );
      expect(content.hasContent, isFalse);

      expect(await messages.registerMessagesResourceContent(content), isTrue);
      expect(messages.msg('bye').build(), equals('Au revoir !'));
    });
  });

  group('IntlResourceDiscover', () {
    IntlResourceDiscover createDiscover([String name = 'msgs']) =>
        IntlResourceDiscover('$appPath$name-', '.intl');

    test('only the languages of the `locales` file', () async {
      var discover = createDiscover();
      var resources = await discover.findAll();
      expect(resources.map((r) => r.locale), equals(['en', 'fr', 'pt_BR']));
      expect(discover.findCount, equals(3));

      expect(await discover.find('de'), isNull);
      expect(await discover.find(''), isNull);
      expect(await discover.findWithLocales([]), isEmpty);
      expect(discover.findCount, equals(3));
    });

    test('find: cache', () async {
      var discover = createDiscover();
      await discover.findAll();

      var fr = await discover.find('fr');
      expect(fr, isNotNull);
      expect(await discover.find('fr'), same(fr));

      discover.clearFindCache();
      // At the same time: only one search.
      var found = await Future.wait([
        Future.value(discover.find('fr')),
        Future.value(discover.find('fr')),
      ]);
      expect(found[0], isNot(same(fr)));
      expect(found[0], same(found[1]));
      expect(await found[0]!.getContent(), contains('Bonjour'));
    });

    test('== and hashCode', () {
      expect(createDiscover(), equals(createDiscover()));
      expect(createDiscover().hashCode, equals(createDiscover().hashCode));
      expect(createDiscover(), isNot(equals(createDiscover('other'))));
      expect(createDiscover().toString(), contains(appPath));
    });

    test('registerResourceDiscover and unregisterResourceDiscover', () async {
      var messages = createMessages();
      // Nothing to discover yet. This result was also the one of all the next
      // calls, and no resource was ever discovered:
      expect(await messages.autoDiscover(), isFalse);
      expect(await messages.autoDiscoverLocale('fr'), isFalse);

      expect(await messages.registerResourceDiscover(createDiscover()), isTrue);
      expect(
        messages.getRegisteredLocales(),
        unorderedEquals(['en', 'fr', 'pt_BR']),
      );
      expect(messages.msg('hello').build({'name': 'Joe'}), 'Hello Joe!');
      expect(messages.msg('hello').description, equals('Greeting'));

      // Already registered:
      expect(
        await messages.registerResourceDiscover(createDiscover()),
        isFalse,
      );

      expect(messages.unregisterResourceDiscover(createDiscover()), isTrue);
      expect(messages.unregisterResourceDiscover(createDiscover()), isFalse);
      // The messages already loaded:
      expect(messages.msg('bye').build(), equals('Bye!'));
    });

    test('many: uses the first one with the locale', () async {
      var messages = createMessages();

      expect(
        await messages.registerResourceDiscover(
          createDiscover('missing'),
          allowAutoDiscover: false,
        ),
        isTrue,
      );
      expect(messages.hasAnyRegisteredLocalizedMessage, isFalse);

      expect(await messages.registerResourceDiscover(createDiscover()), isTrue);
      expect(messages.msg('bye').build(), equals('Bye!'));
    });

    test('loads the messages when one is needed', () async {
      var messages = createMessages();
      await messages.registerResourceDiscover(
        createDiscover(),
        allowAutoDiscover: false,
      );

      expect(messages.msg('bye').exists, isFalse);
      await messages.onRegisterLocalizedMessages.first;
      expect(messages.msg('bye').build(), equals('Bye!'));
    });

    test('autoDiscoverLocale: also in the override and fallback', () async {
      Future<IntlMessages> create() async {
        var messages = createMessages();
        await messages.registerResourceDiscover(
          createDiscover(),
          allowAutoDiscover: false,
        );
        return messages;
      }

      var override = await create();
      var fallback = await create();
      var messages = await create()
        ..overrideMessages = override
        ..fallbackMessages = fallback;

      expect(await messages.autoDiscoverLocale('fr'), isTrue);
      for (var m in [messages, override, fallback]) {
        expect(m.getRegisteredLocales(), equals(['fr']));
      }

      expect(await messages.autoDiscoverLocale('de'), isFalse);
    });
  });

  group('IntlMessagesLoader', () {
    test('invalid parameters', () {
      expect(() => IntlMessagesLoader(null, 'a'), throwsArgumentError);
      expect(() => IntlMessagesLoader(' ', 'a'), throwsArgumentError);
      expect(() => IntlMessagesLoader('a', null), throwsArgumentError);
      expect(() => IntlMessagesLoader('a', ' '), throwsArgumentError);
    });

    test('the same instance for the same parameters', () {
      IntlMessagesLoader create(String pathPrefix, String extension) =>
          IntlMessagesLoader(
            ' loader-1 ',
            pathPrefix,
            extension: extension,
            autoLoad: false,
          );

      var loader = create('a', '');
      expect(loader.package, equals('loader-1'));
      expect(loader.pathPrefix, equals('a-'));
      expect(loader.extension, equals('.intl'));
      expect(loader.matchesPathPrefix(' a '), isTrue);
      expect(loader.matchesPathPrefix('b'), isFalse);
      expect(loader.toString(), contains('pathPrefix: a-'));

      expect(create('a-', 'intl'), same(loader));
      expect(create('b', 'intl'), isNot(equals(loader)));
      expect(create('a', 'json').extension, equals('.json'));
    });

    test('ensureLoaded', () async {
      var loader = IntlMessagesLoader(
        'loader-2',
        '${appPath}msgs',
        autoLoad: false,
      );
      expect(loader.isLoaded, isFalse);
      expect(loader.hasLoadedAnyMessage, isFalse);

      var loaded = <bool>[];
      loader.onLoad.listen(loaded.add);

      expect(
        await Future.wait([loader.ensureLoaded(), loader.ensureLoaded()]),
        equals([true, true]),
      );
      expect(await loader.ensureLoaded(), isTrue);

      expect(loader.isLoaded, isTrue);
      expect(loader.hasLoadedAnyMessage, isTrue);
      expect(loader.intlMessages.msg('bye').build(), equals('Bye!'));

      await Future.delayed(Duration(milliseconds: 10));
      expect(loaded, equals([true]));
    });

    test('files not found', () async {
      var loader = IntlMessagesLoader('loader-3', '${appPath}missing');
      expect(await loader.ensureLoaded(), isFalse);
      expect(loader.isLoaded, isFalse);
    });
  });

  group('IntlResourceUri', () {
    final pattern = RegExp('LOCALE');

    test('resolveResourceContent', () async {
      var resourceUri = IntlResourceUri(pattern, '${appPath}msgs-LOCALE.intl');

      Future<String?> resolve(String locale) async {
        IntlLocale.setDefaultLocale(locale);
        var resource = await resourceUri.resolveResourceContent();
        return resource?.getContent();
      }

      expect(await resolve('fr'), contains('Bonjour'));
      // Another region of the same language:
      expect(await resolve('fr_CA'), contains('Bonjour'));
      expect(await resolve('pt'), contains('Olá'));
    });

    test('not found', () async {
      var resourceUri = IntlResourceUri(pattern, '${appPath}none-LOCALE.intl');
      expect(await resourceUri.resolveResourceContent(), isNull);
    });
  });

  test('replaceLocale', () {
    expect(replaceLocale(RegExp('LOCALE'), 'a/b.intl', 'en'), 'a/b.intl');
    expect(
      () => replaceLocale(RegExp('(LO)(CALE)'), 'a-LOCALE.intl', 'en'),
      throwsStateError,
    );
  });
}
