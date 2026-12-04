import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

enum PlaybackMode { none, quran, radio, recording }

/// One shared audio player for Quran, radio and recordings.
///
/// Sharing a single player keeps memory low, guarantees that only one audio
/// stream plays at a time, and satisfies just_audio_background which supports
/// a single player instance. The player is created lazily so nothing audio
/// related is allocated until the user presses play.
class PlaybackService extends ChangeNotifier {
  AudioPlayer? _player;

  AudioPlayer get player => _player ??= AudioPlayer();
  bool get hasPlayer => _player != null;

  PlaybackMode _mode = PlaybackMode.none;
  String _title = '';
  String _subtitle = '';
  Timer? _sleepTimer;
  DateTime? _sleepEndsAt;

  PlaybackMode get mode => _mode;
  String get title => _title;
  String get subtitle => _subtitle;
  DateTime? get sleepEndsAt => _sleepEndsAt;
  bool get isActive => _mode != PlaybackMode.none;

  /// Marks which feature owns the player and what is shown in the mini player.
  void claim(PlaybackMode mode, {required String title, String subtitle = ''}) {
    _mode = mode;
    _title = title;
    _subtitle = subtitle;
    notifyListeners();
  }

  void updateInfo({String? title, String? subtitle}) {
    _title = title ?? _title;
    _subtitle = subtitle ?? _subtitle;
    notifyListeners();
  }

  Future<void> playFile(
    String path, {
    required String title,
    String subtitle = '',
  }) async {
    claim(PlaybackMode.recording, title: title, subtitle: subtitle);
    await player.setAudioSource(
      AudioSource.uri(
        Uri.file(path),
        tag: MediaItem(
          id: path,
          title: title,
          album: 'ALOUNI RADIO RECORDINGS',
          artist: subtitle,
        ),
      ),
    );
    await player.play();
  }

  /// Fully stops playback and releases the media notification.
  Future<void> stop() async {
    cancelSleepTimer();
    if (_player != null) {
      await _player!.stop();
    }
    _mode = PlaybackMode.none;
    _title = '';
    _subtitle = '';
    notifyListeners();
  }

  void setSleepTimer(Duration? duration) {
    _sleepTimer?.cancel();
    if (duration == null) {
      _sleepEndsAt = null;
    } else {
      _sleepEndsAt = DateTime.now().add(duration);
      _sleepTimer = Timer(duration, () async {
        _sleepTimer = null;
        _sleepEndsAt = null;
        await stop();
      });
    }
    notifyListeners();
  }

  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepEndsAt = null;
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    _player?.dispose();
    super.dispose();
  }
}
