import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/playback_service.dart';
import '../../core/storage/app_database.dart';
import '../../core/storage/prefs_store.dart';
import '../quran/data/quran_repository.dart';
import 'audio_downloads.dart';
import 'reciters.dart';

enum QuranRepeatMode { off, ayah, range, surah }

/// Quran playback: one MP3 per ayah (EveryAyah), so the active ayah is exact.
/// Supports repeat ayah / range / surah, continuous play, speed, quality,
/// optional offline downloads, and background/lock-screen controls through the
/// shared [PlaybackService].
class QuranAudioController extends ChangeNotifier {
  QuranAudioController(
    this._playback,
    this._quran,
    this._prefs,
    this._db,
    this.downloads,
  ) {
    reciter = Reciters.byId(_prefs.getString(PrefKeys.quranReciter));
    quality = reciter.effectiveQuality(
      _prefs.getInt(PrefKeys.quranQuality, defaultValue: 128),
    );
    speed = _prefs.getDouble(PrefKeys.quranSpeed, defaultValue: 1.0);
    bismillahFirst = _prefs.getBool(PrefKeys.bismillahFirst);
  }

  final PlaybackService _playback;
  final QuranRepository _quran;
  final PrefsStore _prefs;
  final AppDatabase _db;
  final AudioDownloads downloads;

  late Reciter reciter;
  late int quality;
  late double speed;
  late bool bismillahFirst;
  QuranRepeatMode repeatMode = QuranRepeatMode.off;

  /// 0 = repeat forever.
  int repeatCount = 3;
  bool continuous = true;

  int surah = 0;
  int ayah = 0;
  int rangeStart = 1;
  int rangeEnd = 1;

  /// surah -> progress 0..1 while downloading.
  final Map<int, double> downloadProgress = {};
  final Set<int> _cancelled = {};

  List<int> _indexToAyah = [];
  StreamSubscription<int?>? _indexSub;
  StreamSubscription<PlayerState>? _stateSub;
  bool _listening = false;

  PlaybackService get playback => _playback;
  bool get isActive => _playback.mode == PlaybackMode.quran && surah > 0;
  bool get isPlaying =>
      isActive && _playback.hasPlayer && _playback.player.playing;
  String get folder => reciter.folderFor(quality);

  void _listen() {
    if (_listening) return;
    _listening = true;
    final p = _playback.player;
    _indexSub = p.currentIndexStream.listen((i) {
      if (i == null || i >= _indexToAyah.length || !isActive) return;
      final a = _indexToAyah[i];
      if (a != ayah) {
        ayah = a;
        if (a > 0) {
          _prefs.setJson(PrefKeys.quranLastPlayback, {'s': surah, 'a': a});
        }
        notifyListeners();
      }
    });
    _stateSub = p.playerStateStream.listen((state) {
      if (!isActive) return;
      if (state.processingState == ProcessingState.completed) {
        _onCompleted();
      }
      notifyListeners();
    });
  }

  Future<void> _onCompleted() async {
    final finiteRepeat =
        repeatMode == QuranRepeatMode.off ||
        repeatMode == QuranRepeatMode.ayah && repeatCount != 0 ||
        repeatMode == QuranRepeatMode.range && repeatCount != 0;
    if (continuous && finiteRepeat && surah < 114) {
      await playSurah(surah + 1);
    } else {
      await _playback.player.pause();
      await _playback.player.seek(Duration.zero, index: 0);
    }
  }

  // --------------------------------------------------------------- settings

  Future<void> setReciter(Reciter r) async {
    reciter = r;
    quality = r.effectiveQuality(quality);
    await _prefs.setString(PrefKeys.quranReciter, r.id);
    await _prefs.setInt(PrefKeys.quranQuality, quality);
    notifyListeners();
    if (isActive) await _rebuild();
  }

  Future<void> setQuality(int kbps) async {
    quality = reciter.effectiveQuality(kbps);
    await _prefs.setInt(PrefKeys.quranQuality, quality);
    notifyListeners();
    if (isActive) await _rebuild();
  }

  Future<void> setSpeed(double s) async {
    speed = s;
    await _prefs.setDouble(PrefKeys.quranSpeed, s);
    if (_playback.hasPlayer) await _playback.player.setSpeed(s);
    notifyListeners();
  }

  Future<void> setRepeat(QuranRepeatMode mode, {int? count}) async {
    repeatMode = mode;
    if (count != null) repeatCount = count;
    notifyListeners();
    if (isActive) await _rebuild();
  }

  void setContinuous(bool v) {
    continuous = v;
    notifyListeners();
  }

  Future<void> setBismillahFirst(bool v) async {
    bismillahFirst = v;
    await _prefs.setBool(PrefKeys.bismillahFirst, v);
    notifyListeners();
  }

  void setRange(int start, int end) {
    rangeStart = start;
    rangeEnd = end < start ? start : end;
    notifyListeners();
  }

  // --------------------------------------------------------------- playback

  Future<void> playSurah(int s, {int startAyah = 1, int? endAyah}) async {
    final count = _quran.surah(s).ayahCount;
    surah = s;
    rangeStart = startAyah.clamp(1, count);
    rangeEnd = (endAyah ?? count).clamp(rangeStart, count);
    ayah = rangeStart;
    await _build(startAtAyah: rangeStart);
    await _logHistory();
  }

  /// Plays one ayah, honouring the repeat settings (repeat ayah N times).
  Future<void> playAyah(int s, int a, {bool repeat = false}) async {
    surah = s;
    rangeStart = a;
    rangeEnd = a;
    ayah = a;
    if (repeat) repeatMode = QuranRepeatMode.ayah;
    await _build(startAtAyah: a);
    await _logHistory();
  }

  Future<void> _rebuild() => _build(startAtAyah: ayah > 0 ? ayah : rangeStart);

  Future<AudioSource> _source(int s, int a, String title) async {
    final file = await downloads.fileFor(folder, s, a);
    final uri = await file.exists()
        ? Uri.file(file.path)
        : Uri.parse(AudioDownloads.remoteUrl(folder, s, a));
    final su = _quran.surah(s);
    return AudioSource.uri(
      uri,
      tag: MediaItem(
        id: '$folder/$s:$a',
        title: title,
        album: '${su.nameAr} - ${su.nameEn}',
        artist: reciter.nameAr,
      ),
    );
  }

  Future<void> _build({required int startAtAyah}) async {
    final su = _quran.surah(surah);
    final player = _playback.player;
    _listen();
    final first = repeatMode == QuranRepeatMode.surah ? 1 : rangeStart;
    final last = repeatMode == QuranRepeatMode.surah ? su.ayahCount : rangeEnd;

    final perAyah = repeatMode == QuranRepeatMode.ayah && repeatCount > 0
        ? repeatCount
        : 1;
    final rounds = repeatMode == QuranRepeatMode.range && repeatCount > 0
        ? repeatCount
        : 1;

    final sources = <AudioSource>[];
    final mapping = <int>[];
    var initialIndex = 0;
    var foundStart = false;

    if (bismillahFirst && first == 1 && su.hasSeparateBismillah) {
      sources.add(await _source(1, 1, 'بسم الله الرحمن الرحيم'));
      mapping.add(0);
    }
    final cache = <int, AudioSource>{};
    for (var round = 0; round < rounds; round++) {
      for (var a = first; a <= last; a++) {
        final src = cache[a] ??= await _source(
          surah,
          a,
          '${su.nameAr} - ${a.toString()}',
        );
        for (var r = 0; r < perAyah; r++) {
          if (!foundStart && a == startAtAyah) {
            initialIndex = sources.length;
            foundStart = true;
          }
          sources.add(src);
          mapping.add(a);
          if (sources.length >= 3000) break;
        }
      }
    }
    _indexToAyah = mapping;
    _playback.claim(
      PlaybackMode.quran,
      title: su.nameAr,
      subtitle: reciter.nameAr,
    );
    await player.setAudioSources(sources, initialIndex: initialIndex);
    await player.setLoopMode(switch (repeatMode) {
      QuranRepeatMode.ayah when repeatCount == 0 => LoopMode.one,
      QuranRepeatMode.range when repeatCount == 0 => LoopMode.all,
      QuranRepeatMode.surah => LoopMode.all,
      _ => LoopMode.off,
    });
    await player.setSpeed(speed);
    ayah = mapping[initialIndex];
    notifyListeners();
    unawaited(player.play());
  }

  Future<void> pause() async {
    if (_playback.hasPlayer) await _playback.player.pause();
    notifyListeners();
  }

  Future<void> resume() async {
    if (!isActive) {
      await resumeLast();
      return;
    }
    unawaited(_playback.player.play());
    notifyListeners();
  }

  Future<void> toggle() => isPlaying ? pause() : resume();

  /// Resume from the last played position (stored locally).
  Future<void> resumeLast() async {
    final p = _prefs.getJson(PrefKeys.quranLastPlayback);
    final s = (p?['s'] as int?) ?? 1;
    final a = (p?['a'] as int?) ?? 1;
    await playSurah(s, startAyah: a);
  }

  /// Fully stops playback and removes the media notification.
  Future<void> stop() async {
    await _playback.stop();
    ayah = 0;
    notifyListeners();
  }

  Future<void> seek(Duration position) async {
    if (_playback.hasPlayer) await _playback.player.seek(position);
  }

  Future<void> nextAyah() async {
    if (!isActive) return;
    final p = _playback.player;
    final cur = p.currentIndex ?? 0;
    final a = _indexToAyah[cur];
    for (var j = cur + 1; j < _indexToAyah.length; j++) {
      if (_indexToAyah[j] != a) {
        await p.seek(Duration.zero, index: j);
        return;
      }
    }
    if (continuous && surah < 114) await playSurah(surah + 1);
  }

  Future<void> previousAyah() async {
    if (!isActive) return;
    final p = _playback.player;
    final cur = p.currentIndex ?? 0;
    final a = _indexToAyah[cur];
    var j = cur - 1;
    while (j >= 0 && _indexToAyah[j] == a) {
      j--;
    }
    if (j < 0) {
      await p.seek(Duration.zero, index: 0);
      return;
    }
    final prev = _indexToAyah[j];
    while (j > 0 && _indexToAyah[j - 1] == prev) {
      j--;
    }
    await p.seek(Duration.zero, index: j);
  }

  Future<void> nextSurah() async {
    if (surah > 0 && surah < 114) await playSurah(surah + 1);
  }

  Future<void> previousSurah() async {
    if (surah > 1) await playSurah(surah - 1);
  }

  Future<void> _logHistory() async {
    await _db.upsert('audio_history', {
      'kind': 'quran',
      'title': _quran.surah(surah).nameAr,
      'subtitle': reciter.nameAr,
      'ref': '$surah:$ayah',
      'ts': DateTime.now().millisecondsSinceEpoch,
    });
  }

  // -------------------------------------------------------------- downloads

  Future<bool> isDownloaded(int s) =>
      downloads.isSurahDownloaded(folder, s, _quran.surah(s).ayahCount);

  Future<void> download(int s) async {
    _cancelled.remove(s);
    downloadProgress[s] = 0;
    notifyListeners();
    try {
      await downloads.downloadSurah(
        folder,
        s,
        _quran.surah(s).ayahCount,
        onProgress: (p) {
          downloadProgress[s] = p;
          notifyListeners();
        },
        isCancelled: () => _cancelled.contains(s),
      );
    } finally {
      downloadProgress.remove(s);
      notifyListeners();
    }
  }

  void cancelDownload(int s) => _cancelled.add(s);

  Future<void> deleteDownload(int s) async {
    await downloads.deleteSurah(folder, s, _quran.surah(s).ayahCount);
    notifyListeners();
  }

  @override
  void dispose() {
    _indexSub?.cancel();
    _stateSub?.cancel();
    super.dispose();
  }
}
