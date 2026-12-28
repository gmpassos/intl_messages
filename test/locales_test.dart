import 'package:intl/intl.dart';
import 'package:intl/message_lookup_by_library.dart';
// ignore: implementation_imports
import 'package:intl/src/intl_helpers.dart';
import 'package:intl_messages/intl_messages.dart';
import 'package:test/test.dart';

void main() {
  // Both are global, and changed by the tests:
  late MessageLookup prevLookup;
  String? prevLocale;

  setUp(() {
    prevLookup = messageLookup;
    prevLocale = Intl.defaultLocale;
  });

  tearDown(() {
    messageLookup = prevLookup;
    Intl.defaultLocale = prevLocale;
  });

  group('locales names', () {
    test('allLocales and latinLanguages are copies', () {
      expect(allLocales()['pt_BR'], equals('Portuguese (Brazil)'));
      expect(allLocalesCodes(), equals(allLocales().keys));
      expect(latinLanguages(), containsAll(['en', 'es', 'fr', 'pt']));

      allLocales().clear();
      latinLanguages().clear();
      expect(allLocales(), isNotEmpty);
      expect(latinLanguages(), isNotEmpty);
    });

    test('getLocaleName', () {
      expect(getLocaleName('pt'), equals('Portuguese'));
      expect(getLocaleName('pt-BR'), equals('Portuguese (Brazil)'));
      // Unknown region: the name of the language.
      expect(getLocaleName('pt_XX'), equals('Portuguese'));
    });

    // Without a `defaultName` it was a `TypeError`.
    test('getLocaleName: unknown', () {
      expect(getLocaleName('xx', defaultName: 'Other'), equals('Other'));
      expect(getLocaleName('xx'), equals('xx'));
      expect(getLocaleName('xx', nativeName: true), equals('xx'));
    });

    test('getLocaleName: native, for any locale', () {
      String name(String locale) =>
          getLocaleName(locale, nativeName: true, nativeLocale: '*');

      expect(name('pt'), equals('Português'));
      expect(name('pt_BR'), equals('Português (Brasil)'));
      // Not a latin language: with the global name.
      expect(name('ja'), equals('日本語 -- Japanese'));
      // Without a native name defined:
      expect(name('ar'), equals('Arabic'));
    });

    test('getLocaleName: native, for the current language', () {
      Intl.defaultLocale = 'pt_BR';

      expect(getLocaleName('pt', nativeName: true), equals('Português'));
      expect(
        getLocaleName('pt_PT', nativeName: true, nativeLocale: '.'),
        equals('Português (Portugal)'),
      );
      expect(getLocaleName('fr', nativeName: true), equals('French'));
      expect(
        getLocaleName('fr', nativeName: true, nativeLocale: 'fr'),
        equals('Français'),
      );
    });

    // Most of the locales don't have a native name: the result was
    // `null -- Arabic`, or a `TypeError` for the latin ones.
    test('getLocaleName: native, not defined', () {
      expect(
        getLocaleName('ar_EG', nativeName: true, nativeLocale: 'ar'),
        equals('Arabic (Egypt)'),
      );

      for (var locale in allLocalesCodes()) {
        var name = getLocaleName(
          locale,
          nativeName: true,
          nativeLocale: locale,
        );
        expect(name, isNotEmpty);
        expect(name, isNot(contains('null')), reason: locale);
      }
    });

    test('getSimilarLocales and getPossibleLocalesSequence', () {
      expect(
        getSimilarLocales('pt_BR'),
        unorderedEquals(['pt', 'pt_BR', 'pt_PT', 'pt_MZ', 'pt_GW']),
      );
      expect(getSimilarLocales('xx'), isEmpty);

      for (var locale in ['pt', 'pt_BR', 'pt-BR']) {
        var sequence = getPossibleLocalesSequence(locale);
        expect(sequence.first, equals(Intl.canonicalizedLocale(locale)));
        expect(sequence, containsAll(['pt', 'pt_BR', 'pt_PT']));
        expect(sequence.toSet(), hasLength(sequence.length));
      }

      // The browser also adds the languages of the user:
      expect(getPossibleLocalesSequence('xx').first, equals('xx'));
    });

    test('messages for the words "language" and "idiom"', () {
      const words = {
        'en': ('Language', 'Idiom'),
        'pt_BR': ('Língua', 'Idioma'),
        'es': ('Idioma', 'Idioma'),
        'it': ('Linguaggio', 'Idioma'),
        'fr': ('Langage', 'Idiome'),
        'de': ('Sprache', 'Idiom'),
        'ru': ('язык', 'идиома'),
        'ja': ('言語', 'イディオム'),
        'ko': ('언어', '관용구'),
        'zh': ('语言', '成语'),
        'xx': ('Idiom', 'Idiom'),
      };

      for (var e in words.entries) {
        Intl.defaultLocale = e.key;
        expect((messageLanguage, messageIdiom), equals(e.value));
      }

      Intl.defaultLocale = null;
      expect(getCurrentLocale(), equals('en'));
      expect(messageLanguage, equals('Language'));
    });
  });

  group('LocalesManager', () {
    // Creates a manager that only has the messages of [available].
    LocalesManager createManager(
      List<String> available, [
      void Function(String locale)? onDefineLocale,
    ]) {
      var manager = createLocalesManager(
        (locale) async => available.contains(locale),
        onDefineLocale,
      );
      messageLookup = IntlMessageLookup(manager);
      manager.addLanguagesToLookup(available.map(IntlLocale.new).toList());
      return manager;
    }

    test('not initialized', () {
      Intl.defaultLocale = null;
      var manager = createManager(['en']);

      expect(LocalesManager.instances(), contains(manager));
      expect(LocalesManager.instancesInitialized(), isNot(contains(manager)));
      expect(manager.getCurrentLocale(), equals('en'));
      expect(manager.getInitializedLocales(), isEmpty);
      expect(manager.getLocaleOptions(), isEmpty);
      expect(manager.getNotInitializedLocales(), equals(allLocalesCodes()));
      expect(manager.isInitializedLocale('en'), isFalse);
      expect(manager.isFailedLocale('en'), isFalse);
      expect(manager.languagesToLookup, equals([IntlLocale('en')]));
    });

    test(
      'setPreferredLocale: uses an available locale of the language',
      () async {
        var defined = <String>[];
        var manager = createManager(['en', 'pt_BR'], defined.add);

        var preDefined = <String>[];
        manager.onPreDefineLocale.add((locale) async {
          // Called, and completed, before the locale is notified:
          expect(defined, isEmpty);
          await Future.delayed(Duration(milliseconds: 10));
          preDefined.add(locale);
          return true;
        });

        expect(await manager.setPreferredLocale('pt'), isTrue);
        expect(manager.getCurrentLocale(), equals('pt_BR'));

        await Future.delayed(Duration(milliseconds: 100));
        expect(preDefined, equals(['pt_BR']));
        expect(defined, equals(['pt_BR']));
        manager.onPreDefineLocale.clear();

        expect(LocalesManager.instancesInitialized(), contains(manager));
        expect(manager.getInitializedLocales(), equals(['pt_BR']));
        expect(manager.isInitializedLocale('pt_BR'), isTrue);

        expect(manager.isFailedLocale('pt'), isTrue);
        expect(manager.isInitializedLocaleWithAlternative('pt'), isTrue);
        expect(manager.getLocaleInitializedAlternative('pt'), equals('pt_BR'));
        expect(
          manager.getInitializedLocalesAlternatives(),
          containsPair('pt', 'pt_BR'),
        );

        var notInitialized = manager.getNotInitializedLocales();
        expect(notInitialized, isNot(anyOf(contains('pt'), contains('pt_BR'))));
        expect(notInitialized, contains('en'));

        // Already initialized:
        expect(await manager.setPreferredLocale('en'), isTrue);
        expect(manager.getCurrentLocale(), equals('en'));
        expect(await manager.setPreferredLocale('pt'), isTrue);
        expect(manager.getCurrentLocale(), equals('pt_BR'));
        expect(await manager.setPreferredLocale('en'), isTrue);
        expect(manager.getCurrentLocale(), equals('en'));

        var options = manager.getLocaleOptions();
        expect(
          options.map((o) => (o.locale, o.selected, o.name)),
          unorderedEquals([
            ('en', true, 'English'),
            ('pt_BR', false, 'Português (Brasil)'),
          ]),
        );
        expect(options.first.toString(), startsWith('LocaleOption{locale: '));
      },
    );

    test('setPreferredLocale: the other available languages', () async {
      var manager = createManager(['fr']);
      expect(await manager.setPreferredLocale('ko'), isTrue);
      expect(manager.getInitializedLocales(), equals(['fr']));
      expect(manager.isInitializedLocaleWithAlternative('ko'), isFalse);
    });

    test('setPreferredLocale: nothing available', () async {
      var manager = createManager([]);
      expect(await manager.setPreferredLocale('ko'), isFalse);
      expect(manager.isFailedLocale('ko'), isTrue);
      // Already failed:
      expect(await manager.setPreferredLocale('ko'), isFalse);
      expect(await manager.initializeAllLocales(), isFalse);
    });

    test('initialize: with a preferred locale', () async {
      var manager = createManager(['en', 'fr']);
      var initialized = manager.initialize(() => 'fr');

      expect(await initialized, isTrue);
      expect(manager.getInitializedLocales(), equals(['fr']));
      // Only once:
      expect(manager.initialize(() => 'en'), same(initialized));
    });

    test('initialize: with the locale of the system', () async {
      var manager = createManager(['en']);
      expect(manager.defineLocaleFromSystem(), isNotEmpty);
      expect(await manager.initialize(), isTrue);
      expect(manager.getInitializedLocales(), equals(['en']));
    });

    test('initializeAllLocales', () async {
      var manager = createManager(['en', 'pt_BR', 'fr']);
      expect(await manager.setPreferredLocale('pt'), isTrue);

      expect(await manager.initializeAllLocales(), isTrue);
      expect(
        manager.getInitializedLocales(),
        unorderedEquals(['en', 'pt_BR', 'fr']),
      );
      expect(manager.getLocaleInitializedAlternative('pt'), equals('pt_BR'));
      expect(manager.getLocaleInitializedAlternative('en_GB'), equals('en'));
      expect(manager.getLocaleInitializedAlternative('ko'), isNull);
      expect(manager.isFailedLocale('ko'), isTrue);

      // Nothing more to initialize:
      expect(await manager.initializeAllLocales(), isFalse);
    });

    test('defaults of an implementation', () async {
      var manager = _MyLocalesManager((locale) async => true);
      expect(manager.defineLocaleFromSystem(), isNull);
      expect(manager.readPreferredLocale(), isNull);
      expect(manager.getPreferredLocale(), isNull);
      expect(manager.buildLanguageSelector(() {}), isNull);
      expect(manager.getLocalesSequence('fr').first, equals('fr'));
    });
  });

  group('messages lookup of `intl`', () {
    test('isLoadedLocale and getLoadedLocales: no lookup defined', () {
      messageLookup = UninitializedLocaleData('initializeMessages', null);
      expect(isLoadedLocale('en'), isFalse);
      expect(isLoadedLocale('en', true), isTrue);
      expect(getLoadedLocales(), isNull);
    });

    // `getLoadedLocales` was a cast of the keys of a `Map` to `List`: always a
    // `TypeError`.
    test('isLoadedLocale and getLoadedLocales: CompositeMessageLookup', () {
      messageLookup = CompositeMessageLookup()
        ..addLocale('en', (locale) => _MyMessages());

      expect(isLoadedLocale('en'), isTrue);
      expect(isLoadedLocale('fr', true), isFalse);
      expect(getLoadedLocales(), equals(['en']));
    });

    test('IntlMessageLookup', () {
      IntlLocale.setDefaultLocale('en');
      IntlMessages.package('lookup').registerMessages('en', 'lookupKey=Found');

      var manager = createLocalesManager((locale) async => false);
      var lookup = IntlMessageLookup(manager);
      messageLookup = lookup;

      expect(lookup.isLoadedLocale('en'), isFalse);
      expect(() => lookup.addLocale('en', () {}), throwsUnsupportedError);

      // Used by the messages of package `intl`:
      expect(Intl.message('Default', name: 'lookupKey'), equals('Found'));
      expect(Intl.message('Default', name: 'otherKey'), equals('Default'));
      expect(
        lookup.lookupMessage('Default', 'en', null, null, null),
        equals('Default'),
      );
    });
  });
}

class _MyLocalesManager extends LocalesManager {
  _MyLocalesManager(super.initializeLocaleFunction);

  @override
  bool get isBrowserURI => false;
}

class _MyMessages extends MessageLookupByLibrary {
  @override
  String get localeName => 'en';

  @override
  final Map<String, dynamic> messages = {};
}
