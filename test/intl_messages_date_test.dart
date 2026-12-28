import 'package:intl/date_symbol_data_local.dart';
import 'package:intl_messages/intl_messages.dart';
import 'package:swiss_knife/swiss_knife.dart';
import 'package:test/test.dart';

void main() {
  final en = IntlLocale('en');
  final pt = IntlLocale('pt_BR');

  setUpAll(() => initializeDateFormatting());

  setUp(() => IntlLocale.setDefaultLocale('en'));

  group('date formats', () {
    final date = DateTime(2024, 1, 5);

    test('getDateFormat_yMMMd', () {
      expect(getDateFormat_yMMMd(en).format(date), equals('Jan 5, 2024'));
      expect(getDateFormat_yMMMd(pt).format(date), equals('5 de jan. de 2024'));
      expect(getDateFormat_yMMMd().format(date), equals('Jan 5, 2024'));
    });

    test('getDateFormat_yMMMMd', () {
      expect(getDateFormat_yMMMMd(en).format(date), equals('January 5, 2024'));
      expect(
        getDateFormat_yMMMMd(pt).format(date),
        equals('5 de janeiro de 2024'),
      );
      expect(getDateFormat_yMMMMd().format(date), equals('January 5, 2024'));
    });
  });

  group('date symbols', () {
    test('getLocaleDateSymbols', () {
      expect(getLocaleDateSymbols(pt)!.NAME, equals('pt_BR'));
      // The default locale:
      expect(getLocaleDateSymbols()!.NAME, equals('en'));
      // Unknown region: the ones of the language.
      expect(getLocaleDateSymbols(IntlLocale('fr_XX'))!.NAME, equals('fr'));
      // Unknown language:
      expect(getLocaleDateSymbols(IntlLocale('xx'))!.NAME, equals('en_ISO'));
    });

    test('getFirstDayOfWeek', () {
      const expected = {
        'en_US': DateTimeWeekDay.sunday,
        'pt_BR': DateTimeWeekDay.sunday,
        'fr': DateTimeWeekDay.monday,
        'en_GB': DateTimeWeekDay.monday,
        'ar': DateTimeWeekDay.saturday,
        'xx': DateTimeWeekDay.monday,
      };

      for (var e in expected.entries) {
        expect(
          getFirstDayOfWeek(IntlLocale(e.key)),
          equals(e.value),
          reason: e.key,
        );
      }
    });

    test('getTimeFormatUsesAMPM', () {
      expect(getTimeFormatUsesAMPM(en), isTrue);
      expect(getTimeFormatUsesAMPM(), isTrue);
      expect(getTimeFormatUsesAMPM(pt), isFalse);
      expect(getTimeFormatUsesAMPM(IntlLocale('en_GB')), isFalse);
    });
  });

  group('formatDateRangeText', () {
    final start = DateTime(2024, 1, 5, 10, 30);

    void check(
      DateTime end, {
      DateTime? from,
      bool time = false,
      required String inEn,
      required String inPt,
    }) {
      from ??= start;
      expect(formatDateRangeText(from, end, time, en), equals(inEn));
      // Not affected by the default locale, that is `en`:
      expect(formatDateRangeText(from, end, time, pt), equals(inPt));
    }

    test('same day', () {
      check(
        DateTime(2024, 1, 5, 14, 5),
        inEn: 'Jan 5, 2024',
        inPt: '5 de jan. de 2024',
      );
    });

    test('same month', () {
      check(
        DateTime(2024, 1, 7),
        inEn: 'Jan 5 - Jan 7, 2024',
        inPt: '5 - 7 de jan. de 2024',
      );
    });

    test('same year', () {
      check(
        DateTime(2024, 3, 7),
        inEn: 'Jan 5 - Mar 7, 2024',
        inPt: '5 de jan. - 7 de mar. de 2024',
      );
    });

    test('different years', () {
      check(
        DateTime(2025, 1, 5),
        inEn: 'Jan 5, 2024 - Jan 5, 2025',
        inPt: '5 de jan. de 2024 - 5 de jan. de 2025',
      );
    });

    test('with time: same day', () {
      check(
        DateTime(2024, 1, 5, 14, 5),
        time: true,
        inEn: 'Jan 5, 2024 10:30 AM - 2:05 PM',
        inPt: '5 de jan. de 2024 [10:30 - 14:05]',
      );
    });

    test('with time: same day and time', () {
      check(
        start,
        time: true,
        inEn: 'Jan 5, 2024 10:30 AM',
        inPt: '5 de jan. de 2024 [10:30]',
      );
    });

    test('with time: different days', () {
      check(
        DateTime(2024, 1, 7, 14, 5),
        time: true,
        inEn: 'Jan 5 10:30 AM - Jan 7, 2024 2:05 PM',
        inPt: '5 de jan. [10:30] - 7 de jan. de 2024 [14:05]',
      );
    });

    test('with time: full days', () {
      check(
        from: DateTime(2024, 1, 5),
        DateTime(2024, 1, 7, 23, 59),
        time: true,
        inEn: 'Jan 5 - Jan 7, 2024',
        inPt: '5 de jan. - 7 de jan. de 2024',
      );
    });

    test('in the default locale', () {
      var end = DateTime(2024, 3, 7);
      expect(
        formatDateRangeText(start, end, false),
        equals('Jan 5 - Mar 7, 2024'),
      );

      IntlLocale.setDefaultLocale('pt_BR');
      expect(
        formatDateRangeText(start, end, false),
        equals('5 de jan. - 7 de mar. de 2024'),
      );
    });
  });
}
