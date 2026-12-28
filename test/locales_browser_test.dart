@TestOn('browser')
library;

import 'package:intl/intl.dart';
// ignore: implementation_imports
import 'package:intl/src/intl_helpers.dart';
import 'package:intl_messages/intl_messages.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

void main() {
  // Creates a manager that only has the messages of [available].
  LocalesManager createManager(List<String> available) {
    var manager = createLocalesManager(
      (locale) async => available.contains(locale),
    );
    messageLookup = IntlMessageLookup(manager);
    manager.addLanguagesToLookup(available.map(IntlLocale.new).toList());
    return manager;
  }

  setUp(() => web.window.localStorage.clear());
  tearDown(() => web.window.localStorage.clear());

  test('the preferred locale is stored', () async {
    var manager = createManager(['en', 'fr']);
    expect(manager.isBrowserURI, isTrue);
    expect(manager.getPreferredLocale(), isNull);

    expect(await manager.setPreferredLocale('fr'), isTrue);
    expect(manager.getPreferredLocale(), equals('fr'));
    // By another instance, as in the next visit:
    expect(createManager([]).getPreferredLocale(), equals('fr'));
  });

  test('the languages of the browser are also possible', () {
    var userLocale = Intl.canonicalizedLocale(web.window.navigator.language);
    expect(getPossibleLocalesSequence('ko'), contains(userLocale));
  });

  test('buildLanguageSelector', () async {
    var manager = createManager(['en', 'fr']);
    await manager.setPreferredLocale('fr');

    var refreshCount = 0;
    var select = manager.buildLanguageSelector(
      () => refreshCount++,
    ) as web.HTMLSelectElement;

    expect(select.options.length, equals(1));
    expect(select.value, equals('fr'));

    // The other ones are initialized in background:
    await Future.delayed(Duration(milliseconds: 500));
    expect(refreshCount, equals(1));

    select = manager.buildLanguageSelector(
      () => refreshCount++,
    ) as web.HTMLSelectElement;
    expect(select.options.length, equals(2));
    expect(select.value, equals('fr'));

    select.value = 'en';
    select.dispatchEvent(web.Event('change'));
    await Future.delayed(Duration(milliseconds: 100));

    expect(refreshCount, equals(2));
    expect(manager.getPreferredLocale(), equals('en'));
    expect(manager.getCurrentLocale(), equals('en'));
  });
}
