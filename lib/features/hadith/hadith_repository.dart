import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/network/http_service.dart';
import '../../core/services/content_service.dart';
import '../../core/utilities/arabic_text.dart';

class HadithGrade {
  const HadithGrade(this.scholar, this.grade);
  final String scholar;
  final String grade;
}

class HadithItem {
  const HadithItem({
    required this.collection,
    required this.number,
    required this.arabic,
    required this.english,
    this.grades = const [],
    this.section,
  });

  final String collection;
  final int number;
  final String arabic;
  final String english;
  final List<HadithGrade> grades;
  final int? section;

  String get key => '$collection:$number';

  /// Narrator, extracted only when the English text follows the "Narrated X:" form.
  String? get narrator {
    final m = RegExp(
      r'^(Narrated|It was narrated that|It was narrated from)\s+([^:]{2,80}):',
    ).firstMatch(english);
    return m?.group(2)?.trim();
  }

  Map<String, dynamic> toJson() => {
    'n': number,
    'ar': arabic,
    'en': english,
    'g': [
      for (final g in grades) {'name': g.scholar, 'grade': g.grade},
    ],
  };

  factory HadithItem.fromJson(
    String collection,
    Map<String, dynamic> j, {
    int? section,
  }) => HadithItem(
    collection: collection,
    number: (j['n'] as num).toInt(),
    arabic: (j['ar'] ?? '') as String,
    english: (j['en'] ?? '') as String,
    grades: [
      for (final g in (j['g'] ?? const []) as List)
        HadithGrade('${(g as Map)['name']}', '${g['grade']}'),
    ],
    section: section,
  );
}

class HadithCollectionInfo {
  const HadithCollectionInfo(
    this.key,
    this.ar,
    this.en, {
    this.bundled = false,
  });
  final String key;
  final String ar;
  final String en;
  final bool bundled;
}

/// Hadith data. Only collection data from the Hadith API is used: nothing is
/// written by the app. Grades are shown only if the dataset provides them.
class HadithRepository {
  HadithRepository(this._content, this._http);

  final ContentService _content;
  final HttpService _http;

  static const List<HadithCollectionInfo> collections = [
    HadithCollectionInfo(
      'nawawi',
      'الأربعون النووية',
      'Forty Hadith of an-Nawawi',
      bundled: true,
    ),
    HadithCollectionInfo('bukhari', 'صحيح البخاري', 'Sahih Al-Bukhari'),
    HadithCollectionInfo('muslim', 'صحيح مسلم', 'Sahih Muslim'),
    HadithCollectionInfo('abudawud', 'سنن أبي داود', 'Sunan Abi Dawud'),
    HadithCollectionInfo('tirmidhi', 'جامع الترمذي', "Jami' At-Tirmidhi"),
    HadithCollectionInfo('nasai', 'سنن النسائي', "Sunan An-Nasa'i"),
    HadithCollectionInfo('ibnmajah', 'سنن ابن ماجه', 'Sunan Ibn Majah'),
    HadithCollectionInfo('malik', 'موطأ مالك', 'Muwatta Malik'),
  ];

  static HadithCollectionInfo info(String key) => collections.firstWhere(
    (c) => c.key == key,
    orElse: () => collections.first,
  );

  Future<Directory> _dir(String key) async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/hadith/$key');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  Future<List<Map<String, dynamic>>> sections(String key) async {
    final all = await _content.hadithSections();
    final c = all[key] as Map<String, dynamic>?;
    return [
      for (final s in (c?['sections'] ?? const []) as List)
        s as Map<String, dynamic>,
    ];
  }

  Future<List<HadithItem>> nawawi() async {
    final data = await _content.nawawi();
    return [
      for (final h in data['hadiths'] as List)
        HadithItem(
          collection: 'nawawi',
          number: (h as Map)['n'] as int,
          arabic: h['ar'] as String,
          english: (h['en'] ?? '') as String,
        ),
    ];
  }

  Future<File> _sectionFile(String key, int n) async =>
      File('${(await _dir(key)).path}/$n.json');

  Future<bool> isDownloaded(String key) async {
    if (key == 'nawawi') return true;
    final secs = await sections(key);
    if (secs.isEmpty) return false;
    return (await _sectionFile(key, secs.last['n'] as int)).exists();
  }

  List<HadithItem> _merge(String key, int section, List ar, List en) {
    final enMap = {for (final e in en) (e as Map)['hadithnumber']: e};
    final out = <HadithItem>[];
    for (final a in ar) {
      final m = a as Map;
      final e = enMap[m['hadithnumber']];
      final grades = <HadithGrade>[];
      for (final g in [
        ...(m['grades'] as List? ?? const []),
        ...(e?['grades'] as List? ?? const []),
      ]) {
        grades.add(HadithGrade('${(g as Map)['name']}', '${g['grade']}'));
      }
      out.add(
        HadithItem(
          collection: key,
          number: (m['hadithnumber'] as num).toInt(),
          arabic: '${m['text']}',
          english: e == null ? '' : '${e['text']}',
          grades: grades,
          section: section,
        ),
      );
    }
    return out;
  }

  /// One section of a collection: from disk when downloaded, otherwise from the
  /// CDN (cached by HttpService for later offline use).
  Future<List<HadithItem>> section(String key, int n) async {
    if (key == 'nawawi') return nawawi();
    final f = await _sectionFile(key, n);
    if (await f.exists()) {
      final list = jsonDecode(await f.readAsString()) as List;
      return [
        for (final j in list)
          HadithItem.fromJson(key, j as Map<String, dynamic>, section: n),
      ];
    }
    final ar = await _http.getJson(
      '${AppConstants.hadithCdn}/ara-$key/sections/$n.json',
      cacheKey: 'hadith_ara_${key}_$n',
    );
    List enList = const [];
    try {
      final en = await _http.getJson(
        '${AppConstants.hadithCdn}/eng-$key/sections/$n.json',
        cacheKey: 'hadith_eng_${key}_$n',
      );
      enList = (en.data as Map)['hadiths'] as List;
    } on Failure {
      // English is optional.
    }
    return _merge(key, n, (ar.data as Map)['hadiths'] as List, enList);
  }

  Future<void> downloadCollection(
    String key, {
    void Function(double)? onProgress,
  }) async {
    final secs = await sections(key);
    for (var i = 0; i < secs.length; i++) {
      final n = secs[i]['n'] as int;
      final f = await _sectionFile(key, n);
      if (!await f.exists()) {
        final items = await section(key, n);
        await f.writeAsString(jsonEncode([for (final h in items) h.toJson()]));
      }
      onProgress?.call((i + 1) / secs.length);
    }
  }

  Future<void> deleteCollection(String key) async {
    final d = await _dir(key);
    if (await d.exists()) await d.delete(recursive: true);
  }

  /// Searches the bundled Nawawi 40 and every downloaded collection.
  Future<List<HadithItem>> search(String query, {int limit = 80}) async {
    final isArabic = ArabicText.containsArabic(query);
    final q = isArabic
        ? ArabicText.normalize(query)
        : query.toLowerCase().trim();
    if (q.isEmpty) return const [];
    bool match(HadithItem h) => isArabic
        ? ArabicText.normalize(h.arabic).contains(q)
        : h.english.toLowerCase().contains(q);
    final out = <HadithItem>[];
    for (final h in await nawawi()) {
      if (match(h)) out.add(h);
    }
    for (final c in collections.where((c) => !c.bundled)) {
      final d = await _dir(c.key);
      if (!await d.exists()) continue;
      await for (final e in d.list()) {
        if (e is! File || !e.path.endsWith('.json')) continue;
        final n = int.tryParse(e.uri.pathSegments.last.replaceAll('.json', ''));
        final list = jsonDecode(await e.readAsString()) as List;
        for (final j in list) {
          final h = HadithItem.fromJson(
            c.key,
            j as Map<String, dynamic>,
            section: n,
          );
          if (match(h)) out.add(h);
          if (out.length >= limit) return out;
        }
      }
    }
    return out;
  }
}
