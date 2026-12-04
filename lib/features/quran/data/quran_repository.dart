import '../../../core/services/asset_loader.dart';
import '../../../core/utilities/arabic_text.dart';
import '../domain/quran_models.dart';

/// Reads the bundled Quran (6,236 ayahs, Uthmani script), the Saheeh
/// International translation and two tafsir editions. Large files are loaded
/// lazily and kept in memory only after first use.
class QuranRepository {
  QuranRepository(this._assets);

  final AssetLoader _assets;

  static const String quranAsset = 'assets/quran/quran_uthmani.json';
  static const String translationAsset = 'assets/translations/en_sahih.json';
  static const Map<String, String> tafsirAssets = {
    'muyassar': 'assets/quran/tafsir_muyassar.json',
    'jalalayn': 'assets/quran/tafsir_jalalayn.json',
  };

  List<Surah> _surahs = const [];
  Map<int, List<Ayah>>? _pages;
  List<String>? _normalized;
  List<Ayah>? _flat;

  bool get isLoaded => _surahs.isNotEmpty;
  List<Surah> get surahs => _surahs;

  Future<void> load() async {
    if (isLoaded) return;
    final data = await _assets.map(quranAsset);
    final list = <Surah>[];
    for (final s in data['surahs'] as List) {
      final m = s as Map<String, dynamic>;
      final n = m['n'] as int;
      final ayahs = <Ayah>[];
      var i = 1;
      for (final a in m['ayahs'] as List) {
        final row = a as List;
        ayahs.add(
          Ayah(
            surah: n,
            number: i++,
            text: row[0] as String,
            page: row[1] as int,
            juz: row[2] as int,
            hizbQuarter: row[3] as int,
            sajda: (row[4] as int) == 1,
          ),
        );
      }
      list.add(
        Surah(
          number: n,
          nameAr: m['name'] as String,
          nameEn: m['en'] as String,
          translation: m['tr'] as String,
          type: m['type'] as String,
          ayahs: ayahs,
        ),
      );
    }
    _surahs = list;
  }

  Surah surah(int n) => _surahs[n - 1];
  Ayah ayah(int surah, int number) => _surahs[surah - 1].ayahs[number - 1];

  /// Text for a reference such as "2:255" or "112:1-4" (ayah texts joined by a
  /// space, ayah numbers appended in Arabic-Indic digits).
  String refText(String ref) {
    final parts = ref.split(':');
    final s = int.parse(parts[0]);
    final range = parts[1].split('-');
    final from = int.parse(range[0]);
    final to = range.length > 1 ? int.parse(range[1]) : from;
    final su = surah(s);
    final b = StringBuffer();
    for (var a = from; a <= to && a <= su.ayahCount; a++) {
      if (b.isNotEmpty) b.write(' ');
      b.write(displayText(su.ayahs[a - 1]));
      b.write(' \uFD3F${ArabicText.toArabicDigits('$a')}\uFD3E');
    }
    return b.toString();
  }

  List<Ayah> get allAyahs => _flat ??= [for (final s in _surahs) ...s.ayahs];

  /// Text of one ayah without the leading Bismillah that the source embeds in
  /// ayah 1 of most surahs. The stored text itself is untouched.
  String displayText(Ayah a) {
    if (a.number == 1 && surah(a.surah).hasSeparateBismillah) {
      final words = a.text.split(' ');
      if (words.length > 4 && ArabicText.normalize(words.first) == 'بسم') {
        return words.sublist(4).join(' ');
      }
    }
    return a.text;
  }

  String get bismillah => _surahs.isEmpty ? '' : _surahs[0].ayahs[0].text;

  List<Ayah> pageAyahs(int page) {
    _pages ??= () {
      final map = <int, List<Ayah>>{};
      for (final a in allAyahs) {
        (map[a.page] ??= []).add(a);
      }
      return map;
    }();
    return _pages![page] ?? const [];
  }

  static const int pageCount = 604;

  Ayah firstAyahOfJuz(int juz) => allAyahs.firstWhere((a) => a.juz == juz);

  Ayah firstAyahOfHizb(int hizb) =>
      allAyahs.firstWhere((a) => a.hizbQuarter >= (hizb - 1) * 4 + 1);

  Ayah firstAyahOfPage(int page) => pageAyahs(page).first;

  Future<List<String>> translation(int surah) async {
    final data = await _assets.map(translationAsset);
    return [
      for (final t in (data['surahs'] as List)[surah - 1] as List) t as String,
    ];
  }

  Future<List<String>> tafsir(String edition, int surah) async {
    final path = tafsirAssets[edition] ?? tafsirAssets['muyassar']!;
    final data = await _assets.map(path);
    return [
      for (final t in (data['surahs'] as List)[surah - 1] as List) t as String,
    ];
  }

  /// Arabic search ignoring diacritics (matching only; results show the
  /// original text).
  List<Ayah> searchArabic(String query, {int limit = 100}) {
    final q = ArabicText.normalize(query);
    if (q.isEmpty) return const [];
    _normalized ??= [for (final a in allAyahs) ArabicText.normalize(a.text)];
    final out = <Ayah>[];
    for (var i = 0; i < _normalized!.length && out.length < limit; i++) {
      if (_normalized![i].contains(q)) out.add(allAyahs[i]);
    }
    return out;
  }

  Future<List<TextHit>> searchTranslation(
    String query, {
    int limit = 100,
  }) async {
    final q = query.toLowerCase().trim();
    if (q.isEmpty) return const [];
    final data = await _assets.map(translationAsset);
    final out = <TextHit>[];
    final surahsData = data['surahs'] as List;
    for (var s = 0; s < surahsData.length && out.length < limit; s++) {
      final list = surahsData[s] as List;
      for (var a = 0; a < list.length && out.length < limit; a++) {
        final t = list[a] as String;
        if (t.toLowerCase().contains(q)) out.add(TextHit(s + 1, a + 1, t));
      }
    }
    return out;
  }

  Future<List<TextHit>> searchTafsir(
    String edition,
    String query, {
    int limit = 60,
  }) async {
    final isArabic = ArabicText.containsArabic(query);
    final q = isArabic ? ArabicText.normalize(query) : query.toLowerCase();
    if (q.isEmpty) return const [];
    final data = await _assets.map(
      tafsirAssets[edition] ?? tafsirAssets['muyassar']!,
    );
    final out = <TextHit>[];
    final surahsData = data['surahs'] as List;
    for (var s = 0; s < surahsData.length && out.length < limit; s++) {
      final list = surahsData[s] as List;
      for (var a = 0; a < list.length && out.length < limit; a++) {
        final t = list[a] as String;
        if (ArabicText.normalize(t).contains(q)) {
          out.add(TextHit(s + 1, a + 1, t));
        }
      }
    }
    return out;
  }
}
