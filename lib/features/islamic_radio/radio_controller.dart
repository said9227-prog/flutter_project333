import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/network/http_service.dart';
import '../../core/services/asset_loader.dart';
import '../../core/services/playback_service.dart';
import '../../core/storage/app_database.dart';
import '../../core/storage/prefs_store.dart';
import 'radio_models.dart';

/// ALOUNI RADIO: live streaming with automatic reconnect, favourites,
/// listening history, sleep timer and ICY "now playing" metadata.
class RadioController extends ChangeNotifier {
  RadioController(
    this._playback,
    this._assets,
    this._http,
    this._db,
    this._prefs,
  );

  final PlaybackService _playback;
  final AssetLoader _assets;
  final HttpService _http;
  final AppDatabase _db;
  final PrefsStore _prefs;

  List<RadioStation> stations = [];
  List<RadioStation> onlineStations = [];
  String verifiedOn = '';
  Set<String> favorites = {};
  List<Map<String, Object?>> history = [];

  RadioStation? current;
  String? variantLabel;
  RadioStatus status = RadioStatus.idle;
  String? error;
  String? nowPlaying;
  int _retries = 0;
  bool _userStopped = true;
  Timer? _retryTimer;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<IcyMetadata?>? _icySub;
  bool _listening = false;

  static const int maxRetries = 6;

  PlaybackService get playback => _playback;
  bool get isActive => _playback.mode == PlaybackMode.radio && current != null;
  bool get isPlaying => status == RadioStatus.playing;

  Future<void> init() async {
    final data = await _assets.map('assets/data/radio_stations.json');
    verifiedOn = (data['verified_on'] ?? '') as String;
    stations = [
      for (final s in data['stations'] as List)
        RadioStation.fromJson(s as Map<String, dynamic>),
    ];
    await _loadFavorites();
    await _loadHistory();
    notifyListeners();
  }

  Future<void> _loadFavorites() async {
    final rows = await _db.rows('radio_favorites');
    favorites = {for (final r in rows) r['station_id'] as String};
  }

  Future<void> _loadHistory() async {
    history = await _db.rows(
      'audio_history',
      where: 'kind = ?',
      args: ['radio'],
      orderBy: 'ts DESC',
      limit: 30,
    );
  }

  List<RadioStation> get all => [
    ...stations,
    ...onlineStations.where((o) => !stations.any((s) => s.url == o.url)),
  ];

  List<RadioStation> get favoriteStations =>
      all.where((s) => favorites.contains(s.id)).toList();

  /// Loads every reciter radio published by mp3quran.net (cached for offline
  /// browsing of the list; streaming itself still needs internet).
  Future<void> loadOnlineStations({required bool arabic}) async {
    try {
      final r = await _http.getJson(
        '${AppConstants.mp3QuranRadios}?language=${arabic ? 'ar' : 'eng'}',
        cacheKey: 'mp3quran_radios_${arabic ? 'ar' : 'en'}',
      );
      final list = (r.data as Map)['radios'] as List;
      onlineStations = [
        for (final e in list)
          if ((e as Map)['url'] is String &&
              (e['url'] as String).startsWith('https://'))
            RadioStation(
              id: 'mp3quran_${e['id']}',
              nameAr: e['name'].toString(),
              nameEn: e['name'].toString(),
              category: RadioCategory.recitations,
              url: e['url'] as String,
              source: 'mp3quran.net API (live list)',
            ),
      ];
      error = null;
    } on Failure catch (e) {
      error = e.message;
    }
    notifyListeners();
  }

  Future<void> toggleFavorite(RadioStation s) async {
    if (favorites.contains(s.id)) {
      await _db.remove(
        'radio_favorites',
        where: 'station_id = ?',
        args: [s.id],
      );
    } else {
      await _db.upsert('radio_favorites', {
        'station_id': s.id,
        'name': s.nameAr,
        'url': s.url,
        'added_at': DateTime.now().millisecondsSinceEpoch,
      });
    }
    await _loadFavorites();
    notifyListeners();
  }

  void _listen() {
    if (_listening) return;
    _listening = true;
    final p = _playback.player;
    _stateSub = p.playerStateStream.listen((state) {
      if (!isActive) return;
      switch (state.processingState) {
        case ProcessingState.loading:
        case ProcessingState.buffering:
          status = _retries > 0
              ? RadioStatus.reconnecting
              : RadioStatus.connecting;
        case ProcessingState.ready:
          status = state.playing ? RadioStatus.playing : RadioStatus.paused;
          if (state.playing) {
            _retries = 0;
            error = null;
          }
        case ProcessingState.completed:
          // A live stream should never "complete": treat as a dropped connection.
          if (!_userStopped) _scheduleRetry();
        case ProcessingState.idle:
          break;
      }
      notifyListeners();
    }, onError: (Object e, StackTrace _) => _onStreamError(e.toString()));
    _icySub = p.icyMetadataStream.listen((m) {
      final title = m?.info?.title;
      if (title != null && title.trim().isNotEmpty && title != nowPlaying) {
        nowPlaying = title;
        _playback.updateInfo(subtitle: title);
        notifyListeners();
      }
    });
  }

  Future<void> play(RadioStation station, {String? variant}) async {
    _retryTimer?.cancel();
    _retries = 0;
    _userStopped = false;
    current = station;
    variantLabel = variant;
    nowPlaying = null;
    error = null;
    await _start();
    await _db.upsert('audio_history', {
      'kind': 'radio',
      'title': station.nameAr,
      'subtitle': station.nameEn,
      'ref': station.id,
      'ts': DateTime.now().millisecondsSinceEpoch,
    });
    await _prefs.setString(PrefKeys.lastRadio, station.id);
    await _loadHistory();
    notifyListeners();
  }

  Future<void> _start() async {
    final s = current;
    if (s == null) return;
    status = _retries > 0 ? RadioStatus.reconnecting : RadioStatus.connecting;
    _playback.claim(PlaybackMode.radio, title: s.nameAr, subtitle: s.nameEn);
    notifyListeners();
    try {
      _listen();
      final url =
          (variantLabel != null ? s.variants[variantLabel] : null) ?? s.url;
      await _playback.player.setAudioSource(
        AudioSource.uri(
          Uri.parse(url),
          tag: MediaItem(
            id: s.id,
            title: s.nameAr,
            album: 'ALOUNI RADIO',
            artist: s.nameEn,
          ),
        ),
      );
      await _playback.player.setSpeed(1.0);
      unawaited(_playback.player.play());
    } catch (e) {
      _onStreamError(e.toString());
    }
  }

  void _onStreamError(String message) {
    if (_userStopped) return;
    error = message;
    _scheduleRetry();
  }

  /// Exponential back-off reconnect: 2s, 4s, 8s ... up to [maxRetries] tries.
  void _scheduleRetry() {
    if (_userStopped || current == null) return;
    if (_retries >= maxRetries) {
      status = RadioStatus.error;
      notifyListeners();
      return;
    }
    _retries++;
    status = RadioStatus.reconnecting;
    notifyListeners();
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(seconds: 1 << _retries), () {
      if (!_userStopped) _start();
    });
  }

  Future<void> retryNow() async {
    _retries = 0;
    _userStopped = false;
    await _start();
  }

  Future<void> pause() async {
    if (_playback.hasPlayer) await _playback.player.pause();
  }

  Future<void> resume() async {
    if (!isActive) return;
    _userStopped = false;
    if (status == RadioStatus.error) {
      await retryNow();
    } else {
      unawaited(_playback.player.play());
    }
  }

  Future<void> toggle() => status == RadioStatus.playing ? pause() : resume();

  Future<void> stop() async {
    _userStopped = true;
    _retryTimer?.cancel();
    await _playback.stop();
    status = RadioStatus.idle;
    notifyListeners();
  }

  Future<void> switchTo(int delta) async {
    final list = favorites.isNotEmpty ? favoriteStations : stations;
    if (list.isEmpty) return;
    final i = current == null
        ? -1
        : list.indexWhere((s) => s.id == current!.id);
    await play(list[(i + delta) % list.length]);
  }

  Future<void> clearHistory() async {
    await _db.remove('audio_history', where: 'kind = ?', args: ['radio']);
    history = [];
    notifyListeners();
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _stateSub?.cancel();
    _icySub?.cancel();
    super.dispose();
  }
}
