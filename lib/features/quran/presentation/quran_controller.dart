import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/storage/app_database.dart';
import '../../../core/storage/prefs_store.dart';
import '../data/quran_repository.dart';

class QuranBookmark {
  const QuranBookmark(this.surah, this.ayah, this.createdAt);
  final int surah;
  final int ayah;
  final DateTime createdAt;
}

class QuranHistoryEntry {
  const QuranHistoryEntry(this.surah, this.ayah, this.time);
  final int surah;
  final int ayah;
  final DateTime time;
}

/// Bookmarks, reading history and the last reading position (offline, local).
class QuranController extends ChangeNotifier {
  QuranController(this.repository, this._db, this._prefs);

  final QuranRepository repository;
  final AppDatabase _db;
  final PrefsStore _prefs;

  final Set<String> _bookmarkKeys = {};
  List<QuranBookmark> bookmarks = [];
  List<QuranHistoryEntry> history = [];
  int? lastSurah;
  int? lastAyah;

  Future<void> init() async {
    await repository.load();
    final p = _prefs.getJson(PrefKeys.quranLastPosition);
    if (p != null) {
      lastSurah = p['s'] as int?;
      lastAyah = p['a'] as int?;
    }
    await _loadBookmarks();
    await _loadHistory();
    notifyListeners();
  }

  Future<void> _loadBookmarks() async {
    final rows = await _db.rows(
      'bookmarks',
      where: 'kind = ?',
      args: ['quran'],
      orderBy: 'created_at DESC',
    );
    bookmarks = [
      for (final r in rows)
        QuranBookmark(
          int.parse((r['ref'] as String).split(':')[0]),
          int.parse((r['ref'] as String).split(':')[1]),
          DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
        ),
    ];
    _bookmarkKeys
      ..clear()
      ..addAll(bookmarks.map((b) => '${b.surah}:${b.ayah}'));
  }

  Future<void> _loadHistory() async {
    final rows = await _db.rows(
      'reading_history',
      where: 'kind = ?',
      args: ['quran'],
      orderBy: 'ts DESC',
      limit: 30,
    );
    history = [
      for (final r in rows)
        QuranHistoryEntry(
          int.parse((r['ref'] as String).split(':')[0]),
          int.parse((r['ref'] as String).split(':')[1]),
          DateTime.fromMillisecondsSinceEpoch(r['ts'] as int),
        ),
    ];
  }

  bool isBookmarked(int surah, int ayah) =>
      _bookmarkKeys.contains('$surah:$ayah');

  Future<void> toggleBookmark(int surah, int ayah) async {
    final key = '$surah:$ayah';
    if (_bookmarkKeys.contains(key)) {
      await _db.remove(
        'bookmarks',
        where: 'kind = ? AND ref = ?',
        args: ['quran', key],
      );
    } else {
      final s = repository.surah(surah);
      await _db.upsert('bookmarks', {
        'kind': 'quran',
        'ref': key,
        'title': '${s.nameAr} - $ayah',
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
    }
    await _loadBookmarks();
    notifyListeners();
  }

  /// Saves the position and logs it in the reading history.
  Future<void> markRead(int surah, int ayah) async {
    lastSurah = surah;
    lastAyah = ayah;
    await _prefs.setJson(PrefKeys.quranLastPosition, {'s': surah, 'a': ayah});
    await _db.upsert('reading_history', {
      'kind': 'quran',
      'ref': '$surah:$ayah',
      'title': repository.surah(surah).nameAr,
      'ts': DateTime.now().millisecondsSinceEpoch,
    });
    await _loadHistory();
    notifyListeners();
  }

  Future<void> clearHistory() async {
    await _db.remove('reading_history', where: 'kind = ?', args: ['quran']);
    history = [];
    notifyListeners();
  }
}
