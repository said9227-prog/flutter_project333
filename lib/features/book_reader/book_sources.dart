import 'dart:io';

import '../../core/services/content_service.dart';
import '../../core/utilities/arabic_text.dart';
import '../quran/data/quran_repository.dart';

class BookPage {
  const BookPage(this.title, this.body, {this.bodySecondary});
  final String title;
  final String body;

  /// Optional second text (e.g. English translation).
  final String? bodySecondary;
}

/// Where a readable book's pages come from.
abstract class BookSource {
  String get id;
  String get title;
  bool get shareable;
  String get attribution;
  Future<int> pageCount();
  Future<BookPage> page(int index);

  /// Page indexes whose text contains [query].
  Future<List<int>> search(String query);
}

/// Forty Hadith of an-Nawawi (bundled, one hadith per page).
class NawawiSource implements BookSource {
  NawawiSource(this._content);
  final ContentService _content;
  List<Map<String, dynamic>>? _items;

  Future<List<Map<String, dynamic>>> _load() async => _items ??= [
    for (final h in (await _content.nawawi())['hadiths'] as List)
      h as Map<String, dynamic>,
  ];

  @override
  String get id => 'arbaeen_nawawi';
  @override
  String get title => 'الأربعون النووية';
  @override
  bool get shareable => true;
  @override
  String get attribution =>
      'Forty Hadith of an-Nawawi - hadith-api (fawazahmed0)';

  @override
  Future<int> pageCount() async => (await _load()).length;

  @override
  Future<BookPage> page(int index) async {
    final h = (await _load())[index];
    return BookPage(
      'الحديث ${h['n']}',
      h['ar'] as String,
      bodySecondary: h['en'] as String?,
    );
  }

  @override
  Future<List<int>> search(String query) async {
    final q = ArabicText.containsArabic(query)
        ? ArabicText.normalize(query)
        : query.toLowerCase();
    final items = await _load();
    return [
      for (var i = 0; i < items.length; i++)
        if (ArabicText.normalize(items[i]['ar'] as String).contains(q) ||
            (items[i]['en'] as String).toLowerCase().contains(q))
          i,
    ];
  }
}

/// Tafsir Al-Jalalayn: one surah per page (ayah text followed by its tafsir).
class JalalaynSource implements BookSource {
  JalalaynSource(this._quran);
  final QuranRepository _quran;

  @override
  String get id => 'tafsir_jalalayn';
  @override
  String get title => 'تفسير الجلالين';
  @override
  bool get shareable => true;
  @override
  String get attribution =>
      'Tafsir Al-Jalalayn - api.alquran.cloud (ar.jalalayn)';

  @override
  Future<int> pageCount() async => 114;

  @override
  Future<BookPage> page(int index) async {
    final surah = _quran.surah(index + 1);
    final tafsir = await _quran.tafsir('jalalayn', index + 1);
    final b = StringBuffer();
    for (var i = 0; i < surah.ayahs.length; i++) {
      b.writeln('﴿${_quran.displayText(surah.ayahs[i])}﴾ [${i + 1}]');
      b.writeln(tafsir[i]);
      b.writeln();
    }
    return BookPage(surah.nameAr, b.toString());
  }

  @override
  Future<List<int>> search(String query) async {
    final hits = await _quran.searchTafsir('jalalayn', query, limit: 400);
    return hits.map((h) => h.surah - 1).toSet().toList()..sort();
  }
}

/// Plain-text file imported by the user, split into pages on paragraph breaks.
class TextFileSource implements BookSource {
  TextFileSource(this.id, this.title, this._path);

  @override
  final String id;
  @override
  final String title;
  final String _path;
  List<String>? _pages;

  @override
  bool get shareable => false;
  @override
  String get attribution => 'Imported by the user';

  static List<String> paginate(String text, {int target = 2200}) {
    final paragraphs = text.split(RegExp(r'\n\s*\n'));
    final pages = <String>[];
    var current = StringBuffer();
    for (final p in paragraphs) {
      if (current.length + p.length > target && current.isNotEmpty) {
        pages.add(current.toString().trim());
        current = StringBuffer();
      }
      current.writeln(p);
      current.writeln();
    }
    if (current.toString().trim().isNotEmpty) {
      pages.add(current.toString().trim());
    }
    return pages.isEmpty ? [''] : pages;
  }

  Future<List<String>> _load() async =>
      _pages ??= paginate(await File(_path).readAsString());

  @override
  Future<int> pageCount() async => (await _load()).length;

  @override
  Future<BookPage> page(int index) async =>
      BookPage('${index + 1}', (await _load())[index]);

  @override
  Future<List<int>> search(String query) async {
    final q = ArabicText.normalize(query);
    final pages = await _load();
    return [
      for (var i = 0; i < pages.length; i++)
        if (ArabicText.normalize(pages[i]).contains(q)) i,
    ];
  }
}
