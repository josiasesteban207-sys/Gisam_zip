import 'package:flutter_test/flutter_test.dart';
import 'package:gisam_app/features/activities/gratitude_record.dart';

void main() {
  group('GratitudeRecord', () {
    test('serializes a daily entry and restores its selections', () {
      final record = GratitudeRecord.create(
        date: DateTime(2026, 12, 15),
        moment: 'Compartí tiempo con mi familia.',
        feeling: 'Me sentí tranquilo.',
        learning: 'Pude organizar mejor mi día.',
        mood: '😊',
        standout: ['Familia', 'Desarrollo personal'],
        thankfulFor: ['Oportunidades', 'Logros'],
        savedAt: DateTime(2026, 12, 15, 18, 30),
      );

      final restored = GratitudeRecord.tryParse(record.toEncryptedPayload());

      expect(restored, isNotNull);
      expect(restored!.dayKey, '2026-12-15');
      expect(restored.mood, '😊');
      expect(restored.standout, ['Familia', 'Desarrollo personal']);
      expect(restored.thankfulFor, ['Oportunidades', 'Logros']);
      expect(restored.buildReport(), contains('INFORME DIARIO DE GRATITUD'));
      expect(restored.buildReport(), contains('Me sentí tranquilo.'));
    });

    test('ignores legacy free text and malformed payloads', () {
      expect(GratitudeRecord.tryParse('2026-12-15|Texto antiguo'), isNull);
      expect(GratitudeRecord.tryParse('{not-json'), isNull);
    });
  });

  group('GratitudeWeeklyStats', () {
    test('counts only saved records inside the current Monday-Sunday week', () {
      final records = [
        GratitudeRecord.create(
          date: DateTime(2026, 12, 15),
          moment: 'Registro de esta semana',
          feeling: '',
          learning: '',
          mood: '😊',
          standout: ['Trabajo', 'Familia'],
          thankfulFor: ['Logros'],
        ),
        GratitudeRecord.create(
          date: DateTime(2026, 12, 14),
          moment: '',
          feeling: 'Un día difícil',
          learning: '',
          mood: '😢',
          standout: ['Familia'],
          thankfulFor: ['Oportunidades'],
        ),
        GratitudeRecord.create(
          date: DateTime(2026, 12, 13),
          moment: 'Semana anterior',
          feeling: '',
          learning: '',
          mood: '😭',
          standout: ['Otros'],
          thankfulFor: ['Trabajo'],
        ),
      ];

      final stats = GratitudeWeeklyStats.fromRecords(
        records,
        now: DateTime(2026, 12, 15, 12),
      );

      expect(stats.entries, 2);
      expect(stats.activeDays, 2);
      expect(stats.happy, 1);
      expect(stats.sad, 1);
      expect(stats.verySad, 0);
      expect(stats.standoutCounts['Familia'], 2);
      expect(stats.thankfulCounts['Logros'], 1);
    });

    test('returns zeroes when no records exist', () {
      final stats = GratitudeWeeklyStats.fromRecords(
        const [],
        now: DateTime(2026, 12, 15),
      );
      expect(stats.entries, 0);
      expect(stats.activeDays, 0);
      expect(stats.happy + stats.sad + stats.verySad, 0);
    });
  });
}
