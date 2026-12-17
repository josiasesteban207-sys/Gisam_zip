import 'dart:convert';

class GratitudeRecord {
  static const kind = 'gisam_gratitude_v1';

  static const standoutOptions = <String>[
    'Trabajo',
    'Estudio',
    'Familia',
    'Desarrollo personal',
    'Otros',
  ];

  static const thankfulOptions = <String>[
    'Trabajo',
    'Estudio',
    'Familia',
    'Oportunidades',
    'Logros',
  ];

  final String dayKey;
  final String moment;
  final String feeling;
  final String learning;
  final String mood;
  final List<String> standout;
  final List<String> thankfulFor;
  final String savedAt;

  const GratitudeRecord({
    required this.dayKey,
    required this.moment,
    required this.feeling,
    required this.learning,
    required this.mood,
    required this.standout,
    required this.thankfulFor,
    required this.savedAt,
  });

  static String dateKey(DateTime date) {
    final local = DateTime(date.year, date.month, date.day);
    return '${local.year.toString().padLeft(4, '0')}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
  }

  factory GratitudeRecord.create({
    required DateTime date,
    required String moment,
    required String feeling,
    required String learning,
    required String mood,
    required List<String> standout,
    required List<String> thankfulFor,
    DateTime? savedAt,
  }) {
    return GratitudeRecord(
      dayKey: dateKey(date),
      moment: moment.trim(),
      feeling: feeling.trim(),
      learning: learning.trim(),
      mood: mood,
      standout: List.unmodifiable(standout),
      thankfulFor: List.unmodifiable(thankfulFor),
      savedAt: (savedAt ?? DateTime.now()).toIso8601String(),
    );
  }

  Map<String, dynamic> toJson() => {
        'kind': kind,
        'day': dayKey,
        'moment': moment,
        'feeling': feeling,
        'learning': learning,
        'mood': mood,
        'standout': standout,
        'thankful_for': thankfulFor,
        'saved_at': savedAt,
      };

  String toEncryptedPayload() => jsonEncode(toJson());

  static GratitudeRecord? tryParse(String payload) {
    try {
      final value = jsonDecode(payload);
      if (value is! Map<String, dynamic> || value['kind'] != kind) {
        return null;
      }
      final day = value['day'];
      final mood = value['mood'];
      final savedAt = value['saved_at'];
      if (day is! String ||
          DateTime.tryParse(day) == null ||
          mood is! String ||
          !const ['😊', '😢', '😭'].contains(mood) ||
          savedAt is! String) {
        return null;
      }
      List<String> strings(Object? raw, List<String> allowed) {
        if (raw is! List) return const [];
        return raw.whereType<String>().where(allowed.contains).toSet().toList();
      }

      String textValue(String key) =>
          value[key] is String ? (value[key] as String).trim() : '';

      return GratitudeRecord(
        dayKey: dateKey(DateTime.parse(day)),
        moment: textValue('moment'),
        feeling: textValue('feeling'),
        learning: textValue('learning'),
        mood: mood,
        standout: List.unmodifiable(
          strings(value['standout'], standoutOptions),
        ),
        thankfulFor: List.unmodifiable(
          strings(value['thankful_for'], thankfulOptions),
        ),
        savedAt: savedAt,
      );
    } catch (_) {
      return null;
    }
  }

  DateTime get date => DateTime.parse(dayKey);

  String buildReport() {
    final lines = <String>[
      'GISAM · INFORME DIARIO DE GRATITUD',
      'Fecha: $dayKey',
      'Estado emocional: $mood',
      '',
      '¿Qué momento quiero recordar?',
      moment.isEmpty ? 'Sin respuesta registrada.' : moment,
      '',
      '¿Cómo me sentí hoy?',
      feeling.isEmpty ? 'Sin respuesta registrada.' : feeling,
      '',
      '¿Qué aprendí o descubrí?',
      learning.isEmpty ? 'Sin respuesta registrada.' : learning,
      '',
      '¿En qué me destaqué?',
      standout.isEmpty ? 'Sin selecciones.' : standout.join(', '),
      '',
      '¿Qué más agradezco?',
      thankfulFor.isEmpty ? 'Sin selecciones.' : thankfulFor.join(', '),
    ];
    return lines.join('\n');
  }
}

class GratitudeWeeklyStats {
  final int entries;
  final int activeDays;
  final int happy;
  final int sad;
  final int verySad;
  final Map<String, int> standoutCounts;
  final Map<String, int> thankfulCounts;

  const GratitudeWeeklyStats({
    required this.entries,
    required this.activeDays,
    required this.happy,
    required this.sad,
    required this.verySad,
    required this.standoutCounts,
    required this.thankfulCounts,
  });

  factory GratitudeWeeklyStats.fromRecords(
    Iterable<GratitudeRecord> records, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final weekEnd = weekStart.add(const Duration(days: 7));
    final weekly = records.where((record) {
      final day = record.date;
      return !day.isBefore(weekStart) && day.isBefore(weekEnd);
    }).toList();

    final standout = <String, int>{};
    final thankful = <String, int>{};
    final days = <String>{};
    var happy = 0;
    var sad = 0;
    var verySad = 0;
    for (final record in weekly) {
      days.add(record.dayKey);
      if (record.mood == '😊') happy++;
      if (record.mood == '😢') sad++;
      if (record.mood == '😭') verySad++;
      for (final item in record.standout) {
        standout[item] = (standout[item] ?? 0) + 1;
      }
      for (final item in record.thankfulFor) {
        thankful[item] = (thankful[item] ?? 0) + 1;
      }
    }

    return GratitudeWeeklyStats(
      entries: weekly.length,
      activeDays: days.length,
      happy: happy,
      sad: sad,
      verySad: verySad,
      standoutCounts: Map.unmodifiable(standout),
      thankfulCounts: Map.unmodifiable(thankful),
    );
  }
}
