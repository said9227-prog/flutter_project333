/// Station categories shown in ALOUNI RADIO.
enum RadioCategory {
  quran('القرآن الكريم', 'Quran'),
  recitations('تلاوات', 'Recitations'),
  tafsir('التفسير', 'Tafsir'),
  lectures('محاضرات وفتاوى', 'Lectures'),
  seerah('السيرة', 'Seerah'),
  educational('برامج تعليمية', 'Educational'),
  adhkar('أذكار ورقية', 'Adhkar'),
  external('إذاعات خارجية', 'External stations');

  const RadioCategory(this.ar, this.en);
  final String ar;
  final String en;

  static RadioCategory parse(String? s) => RadioCategory.values.firstWhere(
    (c) => c.name == s,
    orElse: () => RadioCategory.quran,
  );
}

class RadioStation {
  const RadioStation({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.category,
    required this.url,
    required this.source,
    this.variants = const {},
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final RadioCategory category;
  final String url;
  final String source;

  /// Optional quality variants (label -> url). Empty when the station offers a
  /// single stream, in which case no quality selector is shown.
  final Map<String, String> variants;

  factory RadioStation.fromJson(Map<String, dynamic> j) => RadioStation(
    id: j['id'] as String,
    nameAr: j['ar'] as String,
    nameEn: (j['en'] ?? j['ar']) as String,
    category: RadioCategory.parse(j['category'] as String?),
    url: j['url'] as String,
    source: (j['source'] ?? '') as String,
    variants: {
      for (final e in ((j['variants'] ?? {}) as Map).entries)
        e.key as String: e.value as String,
    },
  );
}

enum RadioStatus { idle, connecting, playing, paused, reconnecting, error }
