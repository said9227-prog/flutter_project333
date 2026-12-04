import 'package:alouni_islamic/app/app_services.dart';
import 'package:alouni_islamic/core/storage/app_database.dart';
import 'package:alouni_islamic/core/storage/prefs_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Opens a fresh in-memory SQLite database using the FFI implementation.
Future<AppDatabase> openTestDb() async {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  return AppDatabase.open(path: inMemoryDatabasePath);
}

Future<PrefsStore> openTestPrefs([
  Map<String, Object> initial = const {},
]) async {
  SharedPreferences.setMockInitialValues(initial);
  return PrefsStore.open();
}

Future<AppServices> makeServices([Map<String, Object> prefs = const {}]) async {
  return AppServices.create(
    prefs: await openTestPrefs(prefs),
    db: await openTestDb(),
  );
}
