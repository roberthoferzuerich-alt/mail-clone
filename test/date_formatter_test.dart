import 'package:flutter_test/flutter_test.dart';
import 'package:mail_clone/utils/date_formatter.dart';

void main() {
  group('date_formatter', () {
    final referenceNow = DateTime(2026, 6, 15, 14, 30);

    test('formats today as HH:mm', () {
      final today = DateTime(2026, 6, 15, 9, 5).toIso8601String();
      expect(formatEmailListDate(today, now: referenceNow), '09:05');
    });

    test('formats same year with German month name', () {
      final earlierThisYear = DateTime(2026, 3, 7, 10, 0).toIso8601String();
      expect(
        formatEmailListDate(earlierThisYear, now: referenceNow),
        '7. Mär.',
      );
    });

    test('formats previous year as dd.MM.yyyy', () {
      final lastYear = DateTime(2025, 11, 2, 10, 0).toIso8601String();
      expect(formatEmailListDate(lastYear, now: referenceNow), '02.11.2025');
    });

    test('computes relative date group labels', () {
      expect(
        dateGroupLabel(DateTime(2026, 6, 15, 8, 0), now: referenceNow),
        'Heute',
      );
      expect(
        dateGroupLabel(DateTime(2026, 6, 14, 20, 0), now: referenceNow),
        'Gestern',
      );
      expect(
        dateGroupLabel(DateTime(2026, 6, 11, 12, 0), now: referenceNow),
        'Diese Woche',
      );
      expect(
        dateGroupLabel(DateTime(2026, 6, 5, 12, 0), now: referenceNow),
        'Letzte Woche',
      );
      expect(
        dateGroupLabel(DateTime(2026, 5, 1, 12, 0), now: referenceNow),
        'Älter',
      );
    });
  });
}
