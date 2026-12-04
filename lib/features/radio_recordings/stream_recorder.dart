import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../core/errors/failures.dart';
import '../../core/network/http_service.dart';

enum RecorderState { idle, recording, paused, error }

class RecordingResult {
  const RecordingResult(this.path, this.bytes, this.duration, this.format);
  final String path;
  final int bytes;
  final Duration duration;
  final String format;
}

/// Records the *digital stream itself* (the bytes the station sends), never the
/// microphone. Works for plain HTTP(S) audio streams (MP3, AAC/ADTS, Ogg).
/// HLS/DASH playlists and DRM streams are rejected with a clear message.
///
/// Pause: while paused the incoming bytes are discarded, so the live stream
/// keeps running and the recording continues afterwards without the missed part.
class StreamRecorder extends ChangeNotifier {
  StreamRecorder(this._http);

  final HttpService _http;

  static const Duration maxDuration = Duration(hours: 4);

  RecorderState state = RecorderState.idle;
  String? error;
  String stationName = '';
  int bytes = 0;
  DateTime? startedAt;

  final Stopwatch _clock = Stopwatch();
  StreamSubscription<List<int>>? _sub;
  IOSink? _sink;
  Timer? _ticker;
  String? _path;
  String _format = 'mp3';
  bool _paused = false;
  Completer<void>? _done;

  bool get isRecording =>
      state == RecorderState.recording || state == RecorderState.paused;
  Duration get elapsed => _clock.elapsed;
  String? get currentPath => _path;

  static String? extensionForContentType(String? contentType) {
    final c = (contentType ?? '').toLowerCase();
    if (c.contains('mpegurl') ||
        c.contains('x-scpls') ||
        c.contains('dash+xml')) {
      return null;
    }
    if (c.contains('mpeg') || c.contains('mp3')) return 'mp3';
    if (c.contains('aac')) return 'aac';
    if (c.contains('ogg')) return 'ogg';
    return null;
  }

  Future<void> start({
    required String url,
    required File target,
    required String station,
  }) async {
    if (isRecording) return;
    error = null;
    bytes = 0;
    stationName = station;
    _paused = false;
    try {
      final response = await _http.openStream(url);
      if (response.statusCode != 200) {
        throw NetworkFailure('Station returned HTTP ${response.statusCode}.');
      }
      final ext = extensionForContentType(response.headers['content-type']);
      if (ext == null) {
        throw UnsupportedFormatFailure(
          'Recording is not supported for this stream format (${response.headers['content-type'] ?? 'unknown'}).',
        );
      }
      _format = ext;
      final file = File('${target.path}.$ext');
      await file.parent.create(recursive: true);
      _path = file.path;
      _sink = file.openWrite();
      _clock
        ..reset()
        ..start();
      startedAt = DateTime.now();
      state = RecorderState.recording;
      _done = Completer<void>();
      _sub = response.stream.listen(
        (chunk) {
          if (_paused) return;
          _sink?.add(chunk);
          bytes += chunk.length;
          if (_clock.elapsed >= maxDuration) {
            stop();
          }
        },
        onError: (Object e) {
          error = e.toString();
          _finish(RecorderState.error);
        },
        onDone: () {
          error = 'The station closed the stream.';
          _finish(RecorderState.error);
        },
        cancelOnError: true,
      );
      _ticker = Timer.periodic(
        const Duration(seconds: 1),
        (_) => notifyListeners(),
      );
      notifyListeners();
    } on Failure catch (e) {
      error = e.message;
      state = RecorderState.error;
      notifyListeners();
      rethrow;
    }
  }

  void pause() {
    if (state != RecorderState.recording) return;
    _paused = true;
    _clock.stop();
    state = RecorderState.paused;
    notifyListeners();
  }

  void resume() {
    if (state != RecorderState.paused) return;
    _paused = false;
    _clock.start();
    state = RecorderState.recording;
    notifyListeners();
  }

  /// Stops recording and returns the finished file, or null if nothing was saved.
  Future<RecordingResult?> stop() async {
    if (!isRecording && state != RecorderState.error) return null;
    final path = _path;
    final duration = _clock.elapsed;
    await _finish(RecorderState.idle);
    if (path == null) return null;
    final f = File(path);
    if (!await f.exists()) return null;
    final size = await f.length();
    if (size == 0) {
      await f.delete();
      return null;
    }
    return RecordingResult(path, size, duration, _format);
  }

  Future<void> _finish(RecorderState next) async {
    _ticker?.cancel();
    _clock.stop();
    await _sub?.cancel();
    _sub = null;
    try {
      await _sink?.flush();
      await _sink?.close();
    } catch (_) {}
    _sink = null;
    state = next;
    notifyListeners();
    _done?.complete();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _sub?.cancel();
    _sink?.close();
    super.dispose();
  }
}
