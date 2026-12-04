import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Versioned SQLite schema with explicit migrations.
///
/// Add a new entry to [migrations] (key = target version) and bump
/// [schemaVersion] to change the schema. Migrations run in order for both
/// fresh installs (onCreate) and upgrades (onUpgrade).
class AppDatabase {
  AppDatabase._(this.raw);

  final Database raw;

  static const int schemaVersion = 1;

  static const Map<int, List<String>> migrations = {
    1: [
      '''CREATE TABLE saved_locations(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        elevation REAL,
        timezone TEXT NOT NULL,
        created_at INTEGER NOT NULL)''',
      '''CREATE TABLE prayer_cache(
        cache_key TEXT PRIMARY KEY,
        day TEXT NOT NULL,
        source TEXT NOT NULL,
        payload TEXT NOT NULL,
        fetched_at INTEGER NOT NULL)''',
      '''CREATE TABLE diagnostics(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        ts INTEGER NOT NULL,
        level TEXT NOT NULL,
        tag TEXT NOT NULL,
        message TEXT NOT NULL)''',
      '''CREATE TABLE bookmarks(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL,
        ref TEXT NOT NULL,
        title TEXT,
        note TEXT,
        created_at INTEGER NOT NULL,
        UNIQUE(kind, ref))''',
      '''CREATE TABLE reading_history(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL,
        ref TEXT NOT NULL,
        title TEXT,
        ts INTEGER NOT NULL)''',
      '''CREATE TABLE audio_history(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL,
        title TEXT NOT NULL,
        subtitle TEXT,
        ref TEXT,
        ts INTEGER NOT NULL)''',
      '''CREATE TABLE radio_favorites(
        station_id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        url TEXT NOT NULL,
        added_at INTEGER NOT NULL)''',
      '''CREATE TABLE recordings(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        station TEXT NOT NULL,
        path TEXT NOT NULL,
        started_at INTEGER NOT NULL,
        duration_ms INTEGER NOT NULL,
        size_bytes INTEGER NOT NULL,
        format TEXT NOT NULL)''',
      '''CREATE TABLE book_progress(
        book_id TEXT PRIMARY KEY,
        page INTEGER NOT NULL,
        total_pages INTEGER NOT NULL,
        started_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        completed INTEGER NOT NULL DEFAULT 0)''',
      '''CREATE TABLE book_notes(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        book_id TEXT NOT NULL,
        page INTEGER NOT NULL,
        kind TEXT NOT NULL,
        text TEXT NOT NULL,
        created_at INTEGER NOT NULL)''',
      '''CREATE TABLE tasbeeh_counters(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        target INTEGER NOT NULL,
        count INTEGER NOT NULL DEFAULT 0,
        favorite INTEGER NOT NULL DEFAULT 0,
        custom INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL)''',
      '''CREATE TABLE tasbeeh_log(
        day TEXT NOT NULL,
        counter_id INTEGER NOT NULL,
        count INTEGER NOT NULL,
        PRIMARY KEY(day, counter_id))''',
      '''CREATE TABLE worship_log(
        day TEXT NOT NULL,
        key TEXT NOT NULL,
        value INTEGER NOT NULL,
        PRIMARY KEY(day, key))''',
      '''CREATE TABLE memorization_sessions(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        surah INTEGER NOT NULL,
        from_ayah INTEGER NOT NULL,
        to_ayah INTEGER NOT NULL,
        repetitions INTEGER NOT NULL,
        status TEXT NOT NULL,
        ts INTEGER NOT NULL)''',
      '''CREATE TABLE saved_mosques(
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        saved_at INTEGER NOT NULL)''',
      '''CREATE TABLE reminders(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        hour INTEGER NOT NULL,
        minute INTEGER NOT NULL,
        enabled INTEGER NOT NULL DEFAULT 1)''',
      '''CREATE TABLE saved_searches(
        query TEXT PRIMARY KEY,
        saved_at INTEGER NOT NULL)''',
    ],
  };

  /// Opens (and migrates) the database. Pass [inMemoryDatabasePath] in tests.
  static Future<AppDatabase> open({String? path}) async {
    final dbPath =
        path ?? p.join(await getDatabasesPath(), 'alouni_islamic.db');
    final db = await openDatabase(
      dbPath,
      version: schemaVersion,
      onCreate: (db, version) async {
        for (var v = 1; v <= version; v++) {
          await _apply(db, v);
        }
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        for (var v = oldVersion + 1; v <= newVersion; v++) {
          await _apply(db, v);
        }
      },
    );
    return AppDatabase._(db);
  }

  static Future<void> _apply(Database db, int version) async {
    final batch = db.batch();
    for (final sql in migrations[version] ?? const <String>[]) {
      batch.execute(sql);
    }
    await batch.commit(noResult: true);
  }

  Future<int> version() async => await raw.getVersion();

  Future<void> upsert(String table, Map<String, Object?> values) =>
      raw.insert(table, values, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<List<Map<String, Object?>>> rows(
    String table, {
    String? where,
    List<Object?>? args,
    String? orderBy,
    int? limit,
  }) => raw.query(
    table,
    where: where,
    whereArgs: args,
    orderBy: orderBy,
    limit: limit,
  );

  Future<int> remove(String table, {String? where, List<Object?>? args}) =>
      raw.delete(table, where: where, whereArgs: args);

  /// Deletes all user rows (used by the privacy "delete my data" action).
  Future<void> wipeUserData() async {
    for (final table in [
      'saved_locations',
      'prayer_cache',
      'diagnostics',
      'bookmarks',
      'reading_history',
      'audio_history',
      'radio_favorites',
      'recordings',
      'book_progress',
      'book_notes',
      'tasbeeh_counters',
      'tasbeeh_log',
      'worship_log',
      'memorization_sessions',
      'saved_mosques',
      'reminders',
      'saved_searches',
    ]) {
      await raw.delete(table);
    }
  }

  Future<void> close() => raw.close();
}
