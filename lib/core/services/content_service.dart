import 'asset_loader.dart';

/// Typed access to the bundled JSON content (adhkar, knowledge, books, ...).
/// Every item carries its source reference inside the data itself.
class ContentService {
  ContentService(this._assets);

  final AssetLoader _assets;

  Future<Map<String, dynamic>> adhkar() =>
      _assets.map('assets/data/adhkar.json');
  Future<Map<String, dynamic>> knowledge() =>
      _assets.map('assets/data/knowledge.json');
  Future<Map<String, dynamic>> books() =>
      _assets.map('assets/books/books_catalog.json');
  Future<Map<String, dynamic>> paths() =>
      _assets.map('assets/data/reading_paths.json');
  Future<Map<String, dynamic>> names() =>
      _assets.map('assets/data/names_of_allah.json');
  Future<Map<String, dynamic>> hajjUmrah() =>
      _assets.map('assets/data/hajj_umrah.json');
  Future<Map<String, dynamic>> sources() =>
      _assets.map('assets/data/sources.json');
  Future<Map<String, dynamic>> hadithSections() =>
      _assets.map('assets/data/hadith/hadith_sections.json');
  Future<Map<String, dynamic>> nawawi() =>
      _assets.map('assets/data/hadith/nawawi40.json');

  Future<List<Map<String, dynamic>>> bookList() async => [
    for (final b in (await books())['books'] as List) b as Map<String, dynamic>,
  ];

  /// Topics of a knowledge section: fiqh, aqeedah, seerah, history, prophets.
  Future<List<Map<String, dynamic>>> topics(String section) async {
    final data = await knowledge();
    final list =
        (data['sections'] as Map<String, dynamic>)[section] as List? ??
        const [];
    return [for (final t in list) t as Map<String, dynamic>];
  }

  Future<Map<String, dynamic>?> topicById(String id) async {
    final data = (await knowledge())['sections'] as Map<String, dynamic>;
    for (final list in data.values) {
      for (final t in list as List) {
        if ((t as Map)['id'] == id) return t as Map<String, dynamic>;
      }
    }
    return null;
  }
}
