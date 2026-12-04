import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/network/http_service.dart';
import '../../core/services/content_service.dart';
import '../../core/storage/app_database.dart';
import '../../core/storage/prefs_store.dart';

class BookProgress {
  const BookProgress(this.page, this.total, this.completed, this.startedAt);
  final int page;
  final int total;
  final bool completed;
  final DateTime startedAt;
  double get fraction => total <= 0 ? 0 : ((page + 1) / total).clamp(0.0, 1.0);
}

class ImportedBook {
  const ImportedBook(this.id, this.title, this.path, this.sourceUrl);
  final String id;
  final String title;
  final String path;
  final String sourceUrl;
}

/// Library state: catalog metadata, reading progress and user-imported plain
/// text books (downloaded only on request, from a URL the user provides).
class LibraryController extends ChangeNotifier {
  LibraryController(this.content, this._db, this._prefs, this._http);

  final ContentService content;
  final AppDatabase _db;
  final PrefsStore _prefs;
  final HttpService _http;

  List<Map<String, dynamic>> books = [];
  Map<String, BookProgress> progress = {};
  List<ImportedBook> imported = [];

  Future<void> init() async {
    books = await content.bookList();
    await reload();
  }

  Future<void> reload() async {
    final rows = await _db.rows('book_progress');
    progress = {
      for (final r in rows)
        r['book_id'] as String: BookProgress(
          r['page'] as int,
          r['total_pages'] as int,
          (r['completed'] as int) == 1,
          DateTime.fromMillisecondsSinceEpoch(r['started_at'] as int),
        ),
    };
    imported = [
      for (final s in _prefs.getStringList(PrefKeys.importedBooks))
        () {
          final j = jsonDecode(s) as Map<String, dynamic>;
          return ImportedBook(
            j['id'] as String,
            j['title'] as String,
            j['path'] as String,
            (j['url'] ?? '') as String,
          );
        }(),
    ];
    notifyListeners();
  }

  Future<void> saveProgress(String bookId, int page, int total) async {
    final existing = progress[bookId];
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.upsert('book_progress', {
      'book_id': bookId,
      'page': page,
      'total_pages': total,
      'started_at': existing?.startedAt.millisecondsSinceEpoch ?? now,
      'updated_at': now,
      'completed': (page >= total - 1 || (existing?.completed ?? false))
          ? 1
          : 0,
    });
    await reload();
  }

  int get startedCount => progress.length;
  int get completedCount => progress.values.where((p) => p.completed).length;

  Future<void> importFromUrl(String title, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') {
      throw const NetworkFailure('Only https:// links are accepted.');
    }
    final response = await _http.openStream(
      url,
      timeout: const Duration(seconds: 30),
    );
    if (response.statusCode != 200) {
      throw NetworkFailure('HTTP ${response.statusCode}');
    }
    final type = response.headers['content-type'] ?? '';
    if (!type.contains('text')) {
      throw UnsupportedFormatFailure(
        'Only plain-text (.txt) books can be imported (got "$type"). PDF/EPUB readers are listed as future work.',
      );
    }
    final bytes = await response.stream.toBytes();
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/books');
    await dir.create(recursive: true);
    final id = 'imp_${DateTime.now().millisecondsSinceEpoch}';
    final file = File('${dir.path}/$id.txt');
    await file.writeAsBytes(bytes);
    final list = _prefs.getStringList(PrefKeys.importedBooks)
      ..add(
        jsonEncode({'id': id, 'title': title, 'path': file.path, 'url': url}),
      );
    await _prefs.setStringList(PrefKeys.importedBooks, list);
    await reload();
  }

  Future<void> deleteImported(ImportedBook b) async {
    final f = File(b.path);
    if (await f.exists()) await f.delete();
    final list = _prefs
        .getStringList(PrefKeys.importedBooks)
        .where((s) => (jsonDecode(s) as Map<String, dynamic>)['id'] != b.id)
        .toList();
    await _prefs.setStringList(PrefKeys.importedBooks, list);
    await _db.remove('book_progress', where: 'book_id = ?', args: [b.id]);
    await reload();
  }
}
