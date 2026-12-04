/// Immutable Quran models. The Arabic text is stored exactly as delivered by the
/// verified source (Tanzil Uthmani text) and is never altered.
class Ayah {
  const Ayah({
    required this.surah,
    required this.number,
    required this.text,
    required this.page,
    required this.juz,
    required this.hizbQuarter,
    required this.sajda,
  });

  final int surah;
  final int number;
  final String text;
  final int page;
  final int juz;
  final int hizbQuarter;
  final bool sajda;

  String get key => '$surah:$number';

  /// 1..60
  int get hizb => ((hizbQuarter - 1) ~/ 4) + 1;
}

class Surah {
  const Surah({
    required this.number,
    required this.nameAr,
    required this.nameEn,
    required this.translation,
    required this.type,
    required this.ayahs,
  });

  final int number;
  final String nameAr;
  final String nameEn;
  final String translation;
  final String type;
  final List<Ayah> ayahs;

  bool get isMeccan => type.toLowerCase().startsWith('mecc');
  int get ayahCount => ayahs.length;

  /// Surah 9 has no Bismillah; surah 1 counts it as ayah 1.
  bool get hasSeparateBismillah => number != 1 && number != 9;
}

class TextHit {
  const TextHit(this.surah, this.ayah, this.text);
  final int surah;
  final int ayah;
  final String text;
}
