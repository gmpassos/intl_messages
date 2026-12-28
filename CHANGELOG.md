## 3.1.0

- Less memory for applications with many locales. All the locales are still loaded and registered, but:
  - `IntlMessages.registerMessages` and `registerMessagesResourceContent`: the document of a locale is only parsed
    when one of its messages is needed. Until then it's kept compressed in memory. A key that a locale doesn't have
    doesn't build its messages.
    - A locale with an invalid document is now only noticed (without messages) when it's used.
  - `Message`: its value is only parsed when first used.
  - `IntlResourceContent`: a content passed to the constructor is kept compressed.
  - `IntlResourceDiscover`: no longer keeps a 2nd copy of the content of each resource found.

- New `IntlMessages.compressor` and `IntlCompressor`: to compress the documents in memory with another algorithm, as
  `gzip` (smaller, but slower to compress). By default uses an internal one, without new dependencies.

- `IntlMessages.fallbackLanguages`: if a fallback language is explicitly defined (`IntlFallbackLanguage('en')`, or `set`
  for a specific language), a key missing in the current language is only searched in the fallback one. It only defined
  the languages to load.
  - If not defined it's searched, as before, in all the registered languages.
  - New `IntlFallbackLanguage.getDefined`.

- New `IntlMessages.getBuiltLocales()` and `LocalizedMessages.isBuilt`: the locales with the messages already built.

- Fixes:
  - A message with a `{` never closed took an exponential time to parse, freezing the application if followed by more
    than about 30 characters.
  - `IntlMessages.autoDiscover`: if called before registering an `IntlResourceDiscover` (also by `registerMessages` or
    a change of locale), it never discovered any resource after that.
  - `Message`, `MessageBlock` and `MessageValue`: two instances with the same content were never equal.
  - `formatDateRangeText`: ignored the `locale` in part of the text, mixing it with the default one.
  - `getLocaleName`: with `nativeName`, returned names like `null -- Arabic`, or threw, for a locale without a native
    name defined. For an unknown locale without `defaultName` now returns the locale code, instead of throwing.
  - `getLoadedLocales`: always threw a `TypeError` with a `CompositeMessageLookup`.
  - `TranslatorCacheDirectory`: never found the entries with keys with characters like `-` or `.`, translating them
    again each time.
  - `readIntlEntries` and `checkIntlFile`: in files with Windows line breaks, removed a `:` at the end of a message.
  - `IntlBasicDictionary`: November in French.

- Tests: coverage from 67% to 98% of the lines, including the code of `dart:io` and of the browser, not tested before.

## 3.0.4

- `TranslatorOpenAI`:
  - Updated `defaultModel` from `gpt-4.1-mini` to `gpt-6-luna` (`gpt-4o-mini` and `gpt-5-mini` are deprecated).
  - `parseResult`: fixed a `RangeError` when a response has an odd number of `key=`/`translation=` lines (a
    truncated response, or a single entry whose message key is literally `key`); the unpaired line is dropped.
  - `parseResult`: no longer re-pairs `key=`/`translation=` lines when the source entries themselves use the
    message keys `key` or `translation`, whose translations were lost.
  - `translateBlock`: the second prompt's `key=message` header now uses the collision-free header key that was
    already computed (`key__0`, ... when an entry is named `key`) but never used.
  - `validateTranslation`: a missing or empty translation of a non-empty message is now reported, so a truncated
    response triggers the second prompt instead of silently dropping entries; an empty message is never reported.

- Tests:
  - Added offline `TranslatorOpenAI` tests (defaults, `parseResult`, `validateTranslation`, `translateBlock`
    retry/merge paths), using a subclass that answers `prompt` from scripted responses.
  - Renamed `translator_test_dart.dart` to `translator_in_memory_test.dart`: the old name lacked the `_test.dart`
    suffix, so the `TranslatorInMemory` test never ran.

- Dependencies:
  - Updated `coverage` from ^1.16.0 to ^1.16.2 (dev; bug fixes only, no adjustments needed).

## 3.0.3

- Dependencies:
  - Updated Dart SDK constraint from `>=3.10.0 <4.0.0` to `^3.13.0`.
  - Updated `swiss_knife` from ^3.3.14 to ^3.4.2. Checked the behaviour changes against intl_messages: the
    `ResourceContentCache` instances are only accessed through `get` (which still inserts absent items), never
    `contains`, so no call site relied on the old insert-on-`contains` side effect. None of the other changed
    APIs (`parseJSON`, `isEncodedJSONNumber`, `deepCopy`, `Parameter*`, `EventStream.listenOneShot`, ...) are used.
  - Updated `async_extension` from ^1.2.22 to ^1.2.24.
  - Updated `web` from ^1.1.1 to ^1.1.2.
  - Updated `test` from ^1.32.0 to ^1.33.0.
  - Updated `pubspec_parse` from ^1.6.0 to ^1.7.0.
  - Updated `coverage` from ^1.15.1 to ^1.16.0.

## 3.0.2

- `IntlLocale.onDefineDefaultLocale`: fixed a `TypeError` on every access. The getter cast the internal
  `EventStream<String?>` to `EventStream<String>`, which always fails at runtime; the internal stream is now an
  `EventStream<String>` (it never emitted `null`), so no cast is needed. The public type is unchanged.

- Dependencies:
  - Updated `dart_openai` from ^4.1.4 to ^8.0.0: `TranslatorOpenAI` uses the legacy `OpenAI.apiKey` /
    `OpenAI.instance` API, which 8.x keeps unchanged. 8.x also runs on the web (no `dart:io`), and retries
    429/5xx requests by itself, on top of `TranslatorOpenAI.maxRetries`.
  - Updated `intl` from ^0.20.2 to ^0.20.3.
  - Updated `resource_portable` from ^3.1.2 to ^3.1.4.
  - Updated `yaml` from ^3.1.3 to ^3.1.4.
  - Updated `collection` from ^1.19.0 to ^1.19.1.
  - Updated `lints` from ^5.1.1 to ^6.1.0 (a parameter type added for `strict_top_level_inference`).
  - Updated `test` from ^1.31.1 to ^1.32.0.
  - Updated `dependency_validator` from ^3.2.3 to ^5.1.0.
  - Updated `coverage` from ^1.15.0 to ^1.15.1.
  - Replaced the discontinued `pubspec` with `pubspec_parse: ^1.6.0` (version test).

## 3.0.1

- `TranslatorOpenAI`:
  - Updated default model from `gpt-3.5-turbo` to `gpt-4.1-mini`.
  - Added static constant `defaultModel` with value `gpt-4.1-mini`.
  - Default value of `model` parameter changed to `defaultModel`.

- Dependencies:
  - Updated Dart SDK constraint to `>=3.10.0 <4.0.0`.
  - Updated `swiss_knife` from ^3.3.5 to ^3.3.14.
  - Updated `async_extension` from ^1.2.21 to ^1.2.22.
  - Updated `test` from ^1.29.0 to ^1.31.1.

## 3.0.0

- Release v3.0.0

- `LocalesManagerBrowser`:
  - Fixed `readPreferredLocale` to use `localStorage.getItem` instead of direct index access.
  - Fixed `storePreferredLocale` to use `localStorage.setItem` instead of direct index assignment.

- Dependency updates in `pubspec.yaml`:
  - Updated `swiss_knife` from ^3.3.0 to ^3.3.5.
  - Updated `async_extension` from ^1.2.14 to ^1.2.21.
  - Updated `args` from ^2.6.0 to ^2.7.0.
  - Updated `web` from ^1.1.0 to ^1.1.1.
  - Updated `test` from ^1.25.15 to ^1.29.0.
  - Updated `coverage` from ^1.11.1 to ^1.15.0.

## 3.0.0-beta.1

- Change from `dart:html` (deprecated) to package `web`.

- sdk: '>=3.6.0 <4.0.0'

- swiss_knife: ^3.3.0
- intl: ^0.20.2
- resource_portable: ^3.1.2
- collection: ^1.19.0
- web: ^1.1.0

## 2.3.7

- swiss_knife: ^3.3.3
- async_extension: ^1.2.15
- args: ^2.7.0

- test: ^1.26.3
- coverage: ^1.15.0

## 2.3.6

- sdk: '>=3.6.0 <4.0.0'

- swiss_knife: ^3.3.0
- intl: ^0.20.2
- resource_portable: ^3.1.2
- collection: ^1.19.0

## 2.3.5

- swiss_knife: ^3.2.3
- async_extension: ^1.2.14
- yaml: ^3.1.3
- args: ^2.6.0
- path: ^1.9.1

- lints: ^5.1.1
- test: ^1.25.15
- coverage: ^1.11.1

## 2.3.4

- `IntlLocale`:
  - Added `isKnownLocale`.
  - Fix constructor `IntlLocale.path` for different delimiters.
  - Avoid bug: https://github.com/dart-lang/sdk/issues/56834

## 2.3.3

- `IntlLocale`:
  - Set the locale code delimiter to: `RegExp(r'[_-]')`

- `IntlMessages`:
  - `isContentProperties`: accept comments using `#`.

- swiss_knife: ^3.2.2
- coverage: ^1.9.2

## 2.3.2

- `CountryInfo`:
  - Added field `languages`
  - Updated countries table with languages.

- swiss_knife: ^3.2.1
- args: ^2.5.0
- coverage: ^1.9.1

## 2.3.1

- Added `IntlBasicDictionary.decimalDelimiter`.

- async_extension: ^1.2.12
- test: ^1.25.8
- coverage: ^1.8.0

## 2.3.0

- sdk: '>=3.3.0 <4.0.0'

- swiss_knife: ^3.2.0
- path: ^1.9.0
- intl: ^0.19.0

- test: ^1.25.2
- dependency_validator: ^3.2.3
- coverage: ^1.7.2

## 2.2.5

- `TranslatorOpenAI`:
  - Improve `parseResult`.

- lints: ^3.0.0
- test: ^1.24.9

## 2.2.4

- Improve openai translation instructions.

## 2.2.3

- `Translator`:
  - Small fix with cached entries.

## 2.2.2

- dart_openai: ^4.1.4

## 2.2.1

- async_extension: ^1.2.5
- dart_openai: ^4.1.2

## 2.2.0

- sdk: '>=3.0.0 <4.0.0'
- async_extension: ^1.1.1
- collection: ^1.18.0
- dart_openai: ^4.0.0
- lints: ^2.1.1
- test: ^1.24.4

## 2.1.15

- resource_portable: ^3.1.0
  - Fix path resolution on Windows.

## 2.1.14

- `TranslatorInMemory`:
  - Added `keyNormalizer`.

## 2.1.13

- `TranslatorOpenAI.parseResult`: improve parsing of translations with keys also translated.

- args: ^2.4.2
- dart_openai: ^2.0.1

## 2.1.12

- `TranslatorInMemory`: fix internal tree of translations.

## 2.1.11

- Added `TranslatorInMemory`.

## 2.1.10

- `TranslatorOpenAI`:
  - `parseResult`: improve parsing detecting results in `key=...` and `translation=...` lines.

## 2.1.9

- dart_openai: ^1.9.91

## 2.1.8

- Fix `TranslatorCacheDirectory`.

## 2.1.7

- `TranslatorCacheDirectory`:
  - `get`: ensure that the cached `message` matches the parameter `message` to return a cached `translation`.

## 2.1.6

- `Translator`:
  - Fix `_translateEntries` for when `results` is empty.
- `bin/intl_messages.dart`:
  - Check if `missingKeys` is not empty.

## 2.1.5

- Added `TranslatorCache`.
- Added locale: `lb_LU`.
- dart_openai: ^1.9.8
- yaml: ^3.1.2
- args: ^2.4.1

## 2.1.4

- `TranslatorOpenAI`:
  - Improve translation prompt to avoid wrong responses.

## 2.1.3

- `Translator`:
  - Added fields: `translateBlocksInParallel` and `maxParallelTranslations`.
- `TranslatorOpenAI`:
  - `translateBlocksInParallel: true`
  - `maxParallelTranslations = 3`

## 2.1.2

- `TranslatorOpenAI`:
  - Fix: split requests into blocks of 500 characters;

## 2.1.1

- Added `TranslatorOpenAI` and `TranslatorConsole`.
- CLI `intl_messages`:
  - Added command `fix` with `openai` and `console` translators.

## 2.1.0

- Added executable `intl_messages` (CLI Tool).
- sdk: '>=2.18.0 <3.0.0'
- intl: ^0.18.1
- args: ^2.4.0
- pubspec: ^2.3.0
- path: ^1.8.3
- collection: ^1.17.1
- test: ^1.24.1

## 2.0.8

- Fix issue when all initial locales (from `getPossibleLocalesSequenceGeneric`) are not supported.
  - A supported locale still need to be loaded.
- New `IntlMessageLookup` is set as `messageLookup` (if not set yet).
- resource_portable: ^3.0.2
- swiss_knife: ^3.1.5

## 2.0.7

- `IntlMessages`:
  - `registerMessages`: add support for YAML.
    - Added `isContentYAML`.
  - `msg`: added optional parameter `preferredLocale`.
- yaml: ^3.1.1

## 2.0.6

- Optimize internal asynchrnous call.
  - Optimize resolution and download of resources.
- test: ^1.23.1
- coverage: ^1.6.3
- async_extension: ^1.1.0

## 2.0.5

- intl: ^0.18.0
- swiss_knife: ^3.1.3
- test: ^1.22.1

## 2.0.4

- Added `CountryInfo`:
  - All countries info: `name`, `code` and `dialCode`. 
- swiss_knife: ^3.1.2
- lints: ^2.0.1
- test: ^1.22.0
- dependency_validator: ^3.2.2
- coverage: ^1.6.1

## 2.0.3

- `IntlBasicDictionary`: added week related words.
- lints: ^2.0.0
- test: ^1.21.3
- coverage: ^1.4.0

## 2.0.2

- Improve GitHub CI.
- Added browser tests.
- swiss_knife: ^3.1.1
- lints: ^1.0.1
- test: ^1.16.5
- dependency_validator: ^3.1.0
- coverage: ^1.0.4

## 2.0.1

- Sound null safety compatibility.
- enum_to_string: ^2.0.1
- swiss_knife: ^3.0.6
  
## 2.0.0-nullsafety.3

- Null Safety adjustments.

## 2.0.0-nullsafety.2

- Null Safety adjustments.
- swiss_knife: ^3.0.5

## 2.0.0-nullsafety.1

- Dart 2.12.0:
  - Sound null safety compatibility.
  - Update CI dart commands.
  - sdk: '>=2.12.0 <3.0.0'
- intl: ^0.17.0
- resource_portable: ^3.0.0
- enum_to_string: ^2.0.0-nullsafety.1
- swiss_knife: ^3.0.1
- pedantic: ^1.11.0
- test: ^1.16.5
  
## 1.1.13

- `IntlBasicDictionary`: Added months names.
- swiss_knife: ^2.5.23
- enum_to_string: ^1.0.13

## 1.1.12

- Added example.

## 1.1.11

- Better auto discovery of message resources.
- Added `IntlMessagesLoader` to handle loading of `IntlMessages` and discovery of messages.  
- Properties now allows multiline entries, like in Dart, using ''' or """ as multiline quote for the entry value. 
- resource_portable: ^2.1.8
- swiss_knife: ^2.5.18

## 1.1.10

- Added `IntlKey`.
- dartfmt.
- More tests.
- swiss_knife: ^2.5.11
- pedantic: ^1.9.2
- test: ^1.15.3
- test_coverage: ^0.4.2

## 1.1.9

- Improve `IntlBasicDictionary`
- dartfmt.

## 1.1.8

- Added API documentation.
- dartfmt.
- swiss_knife: ^2.5.2

## 1.1.7

- IntlResourceUri
- swiss_knife: ^2.3.10

## 1.1.6

- LocalesManager.onPreDefineLocale
- if IntlLocale.getDefaultLocale() is null when the 1st local is defined, set it as default.
- Move ResourceContentCache and ResourceContent to package 'swiss_knife'.
- resource_portable: ^2.1.7
- swiss_knife: ^2.3.9

## 1.1.5

- swiss_knife: ^2.3.7

## 1.1.4

- sdk: '>=2.6.0 <3.0.0'
- swiss_knife: ^2.3.3

## 1.1.3

- Upgrade dependencies.
    - intl: ^0.16.1
    - enum_to_string: ^1.0.8
    - swiss_knife: ^2.2.1
- Code analysis.

## 1.1.2

- Add Author and License to README.

## 1.1.1

- Moved locales from swiss_knife to local source.
- Using package resource_portable to be Web compatible.

## 1.1.0

- Added plural block for `two`.
- Added description to messages, using `##` delimiter at end of message value.

## 1.0.0

- Initial version, created by Stagehand
