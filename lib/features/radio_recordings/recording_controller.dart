import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/services/playback_service.dart';
import '../../core/storage/app_database.dart';
import '../../core/storage/prefs_store.dart';
import '../islamic_radio/radio_models.dart';
import 'stream_recorder.dart';

class Recording {
  const Recording({
    required this.id,
    required this.title,
    required this.station,
    required this.path,
    required this.startedAt,
    required this.duration,
    required this.sizeBytes,
    required this.format,
  });

  final int id;
  final String title;
  final String station;
  final String path;
  final DateTime startedAt;
  final Duration duration;
  final int sizeBytes;
  final String format;
}

/// ALOUNI RADIO RECORDINGS: saves, renames, plays, shares and deletes
/// recordings. Files live in the app's private storage (not visible to other
/// apps) and are never uploaded.
class RecordingController extends ChangeNotifier {
  RecordingController(this.recorder, this._db, this._prefs, this._playback) {
    recorder.addListener(notifyListeners);
  }

  final StreamRecorder recorder;
  final AppDatabase _db;
  final PrefsStore _prefs;
  final PlaybackService _playback;

  List<Recording> recordings = [];
  String? message;

  bool get hasConsent => _prefs.getBool(PrefKeys.recordingConsent);
  Future<void> giveConsent() => _prefs.setBool(PrefKeys.recordingConsent, true);

  Future<void> load() async {
    final rows = await _db.rows('recordings', orderBy: 'started_at DESC');
    recordings = [
      for (final r in rows)
        Recording(
          id: r['id'] as int,
          title: r['title'] as String,
          station: r['station'] as String,
          path: r['path'] as String,
          startedAt: DateTime.fromMillisecondsSinceEpoch(
            r['started_at'] as int,
          ),
          duration: Duration(milliseconds: r['duration_ms'] as int),
          sizeBytes: r['size_bytes'] as int,
          format: r['format'] as String,
        ),
    ];
    notifyListeners();
  }

  Map<String, List<Recording>> get byStation {
    final map = <String, List<Recording>>{};
    for (final r in recordings) {
      (map[r.station] ??= []).add(r);
    }
    return map;
  }

  Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/recordings');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  /// Starts recording the station's own stream. Returns an error message or null.
  Future<String?> start(RadioStation station, {String? variantUrl}) async {
    message = null;
    final dir = await _dir();
    final stamp = DateTime.now().toIso8601String().replaceAll(
      RegExp(r'[:.]'),
      '-',
    );
    final target = File('${dir.path}/${station.id}_$stamp');
    try {
      await recorder.start(
        url: variantUrl ?? station.url,
        target: target,
        station: station.nameAr,
      );
      return null;
    } on Failure catch (e) {
      message = e.message;
      notifyListeners();
      return e.message;
    }
  }

  Future<Recording?> stopAndSave() async {
    final station = recorder.stationName;
    final started = recorder.startedAt ?? DateTime.now();
    final result = await recorder.stop();
    if (result == null) {
      message = recorder.error;
      notifyListeners();
      return null;
    }
    final title = '$station ${started.toString().substring(0, 16)}';
    final id = await _db.raw.insert('recordings', {
      'title': title,
      'station': station,
      'path': result.path,
      'started_at': started.millisecondsSinceEpoch,
      'duration_ms': result.duration.inMilliseconds,
      'size_bytes': result.bytes,
      'format': result.format,
    });
    await load();
    return recordings.firstWhere((r) => r.id == id);
  }

  Future<void> rename(Recording r, String title) async {
    if (title.trim().isEmpty) return;
    await _db.raw.update(
      'recordings',
      {'title': title.trim()},
      where: 'id = ?',
      whereArgs: [r.id],
    );
    await load();
  }

  Future<void> delete(Recording r) async {
    final f = File(r.path);
    if (await f.exists()) await f.delete();
    await _db.remove('recordings', where: 'id = ?', args: [r.id]);
    await load();
  }

  Future<void> play(Recording r) =>
      _playback.playFile(r.path, title: r.title, subtitle: r.station);

  Future<void> share(Recording r) => SharePlus.instance.share(
    ShareParams(files: [XFile(r.path)], text: r.title),
  );

  Future<int> totalBytes() async =>
      recordings.fold<int>(0, (a, b) => a + b.sizeBytes);

  Future<void> deleteAll() async {
    for (final r in List<Recording>.of(recordings)) {
      await delete(r);
    }
  }

  @override
  void dispose() {
    recorder.removeListener(notifyListeners);
    super.dispose();
  }
}
