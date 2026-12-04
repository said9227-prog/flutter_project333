import 'dart:io';

import 'package:alouni_islamic/core/network/http_service.dart';
import 'package:alouni_islamic/core/services/asset_loader.dart';
import 'package:alouni_islamic/core/services/content_service.dart';
import 'package:alouni_islamic/core/services/playback_service.dart';
import 'package:alouni_islamic/core/storage/app_database.dart';
import 'package:alouni_islamic/core/utilities/arabic_text.dart';
import 'package:alouni_islamic/core/utilities/formatters.dart';
import 'package:alouni_islamic/features/book_reader/book_sources.dart';
import 'package:alouni_islamic/features/hijri_calendar/hijri_calendar_screen.dart';
import 'package:alouni_islamic/features/islamic_radio/radio_models.dart';
import 'package:alouni_islamic/features/prayer_notifications/notification_engine.dart';
import 'package:alouni_islamic/features/prayer_times/domain/prayer_models.dart';
import 'package:alouni_islamic/features/quran/data/quran_repository.dart';
import 'package:alouni_islamic/features/quran_audio/audio_downloads.dart';
import 'package:alouni_islamic/features/quran_audio/reciters.dart';
import 'package:alouni_islamic/features/quran_tajweed/tajweed_text.dart';
import 'package:alouni_islamic/features/radio_recordings/stream_recorder.dart';
import 'package:alouni_islamic/features/zakat/zakat_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final assets = AssetLoader();
  final content = ContentService(assets);
  final quran = QuranRepository(assets);

  group('Quran data and navigation', () {
    setUpAll(() async => quran.load());

    test('complete Quran is packaged: 114 surahs, 6236 ayahs', () {
      expect(quran.surahs.length, 114);
      expect(quran.allAyahs.length, 6236);
      expect(quran.surah(1).ayahCount, 7);
      expect(quran.surah(2).ayahCount, 286);
      expect(quran.surah(114).ayahCount, 6);
    });

    test('juz, hizb and page navigation', () {
      expect(quran.firstAyahOfJuz(1).surah, 1);
      final j30 = quran.firstAyahOfJuz(30);
      expect([j30.surah, j30.number], [78, 1]);
      expect(quran.firstAyahOfHizb(1).surah, 1);
      expect(quran.pageAyahs(604).isNotEmpty, isTrue);
      expect(quran.pageAyahs(1).first.surah, 1);
      expect(
        quran.allAyahs.map((a) => a.page).reduce((a, b) => a > b ? a : b),
        604,
      );
    });

    test('Bismillah is separated for display without altering stored text', () {
      final a = quran.ayah(2, 1);
      expect(
        a.text.startsWith(quran.bismillah),
        isTrue,
      ); // stored text untouched
      expect(quran.displayText(a).startsWith('بِسْمِ'), isFalse);
      expect(quran.displayText(quran.ayah(1, 1)), quran.ayah(1, 1).text);
      expect(quran.displayText(quran.ayah(9, 1)), quran.ayah(9, 1).text);
      expect(
        ArabicText.normalize(
          quran.displayText(quran.ayah(95, 1)),
        ).startsWith('والتين'),
        isTrue,
      );
    });

    test('Arabic search ignores diacritics and finds Ayat al-Kursi', () {
      final hits = quran.searchArabic('الله لا اله الا هو الحي القيوم');
      expect(hits.any((a) => a.surah == 2 && a.number == 255), isTrue);
      expect(quran.refText('112:1-4'), isNotEmpty);
    });

    test('translation and tafsir are available per surah', () async {
      final tr = await quran.translation(1);
      expect(tr.length, 7);
      final tafsir = await quran.tafsir('jalalayn', 1);
      expect(tafsir.length, 7);
      final hits = await quran.searchTranslation('Most Merciful', limit: 5);
      expect(hits, isNotEmpty);
    });
  });

  group('Content', () {
    test('all adhkar Quran references resolve', () async {
      await quran.load();
      final data = await content.adhkar();
      var count = 0;
      for (final c in data['categories'] as List) {
        for (final it in (c as Map)['items'] as List) {
          final m = it as Map;
          expect(m['src'], isNotNull);
          if (m['q'] != null) {
            expect(
              quran.refText(m['q'] as String),
              isNotEmpty,
              reason: m['q'] as String,
            );
          } else {
            expect(m['ar'], isNotEmpty);
          }
          count++;
        }
      }
      expect(count, greaterThan(30));
    });

    test('library catalog has structured metadata for every book', () async {
      final books = await content.bookList();
      expect(books.length, greaterThanOrEqualTo(30));
      const required = [
        'id',
        'ar',
        'en',
        'author',
        'cat',
        'level',
        'lic',
        'avail',
        'fmt',
        'src',
      ];
      final ids = <String>{};
      for (final b in books) {
        for (final k in required) {
          expect(b[k], isNotNull, reason: '${b['id']} missing $k');
        }
        expect(ids.add(b['id'] as String), isTrue);
        expect([
          'beginner',
          'intermediate',
          'advanced',
          'specialized',
        ], contains(b['level']));
      }
      for (final id in [
        'tafsir_saadi',
        'tafsir_jalalayn',
        'tafsir_ibn_kathir',
        'tafsir_qurtubi',
        'tafsir_tabari',
        'arbaeen_nawawi',
        'sahih_bukhari',
        'tahawiyyah',
        'raheeq',
        'fiqh_sunnah',
        'ihya',
      ]) {
        expect(ids, contains(id));
      }
    });

    test('book navigation: Nawawi 40 reader source', () async {
      final src = NawawiSource(content);
      expect(await src.pageCount(), 42);
      final p = await src.page(0);
      expect(p.body, isNotEmpty);
      expect(await src.search('النيات'), isNotEmpty);
      final pages = TextFileSource.paginate(
        List.filled(40, 'سطر نص تجريبي طويل.').join('\n\n'),
        target: 100,
      );
      expect(pages.length, greaterThan(1));
    });

    test('99 names, knowledge topics and Hajj/Umrah data load', () async {
      expect(((await content.names())['names'] as List).length, 99);
      for (final s in ['fiqh', 'aqeedah', 'seerah', 'history', 'prophets']) {
        expect((await content.topics(s)), isNotEmpty, reason: s);
      }
      expect(await content.topicById('fiqh_travel'), isNotNull);
      final h = await content.hajjUmrah();
      expect((h['umrah'] as List).length, 6);
      expect((await content.sources())['sources'], isNotEmpty);
    });

    test('Hajj map points and miqats are present', () async {
      final h = await content.hajjUmrah();
      expect((h['miqats'] as List).length, 5);
      expect((h['map_points'] as List).length, 4);
    });
  });

  group('Radio and audio state', () {
    test('verified radio stations use https and unique ids', () async {
      final data = await assets.map('assets/data/radio_stations.json');
      final stations = [
        for (final s in data['stations'] as List)
          RadioStation.fromJson(s as Map<String, dynamic>),
      ];
      expect(stations.length, greaterThanOrEqualTo(10));
      expect(stations.map((s) => s.id).toSet().length, stations.length);
      expect(stations.every((s) => s.url.startsWith('https://')), isTrue);
      expect(data['verified_on'], isNotEmpty);
      expect(
        stations.map((s) => s.category).toSet().length,
        greaterThanOrEqualTo(6),
      );
    });

    test('playback service ownership and stop (no player created)', () async {
      final p = PlaybackService();
      expect(p.isActive, isFalse);
      p.claim(PlaybackMode.radio, title: 'Radio', subtitle: 'Live');
      expect(p.mode, PlaybackMode.radio);
      expect(p.title, 'Radio');
      await p.stop();
      expect(p.mode, PlaybackMode.none);
      expect(p.hasPlayer, isFalse);
    });

    test('sleep timer is set and cancelled', () {
      final p = PlaybackService();
      p.setSleepTimer(const Duration(minutes: 5));
      expect(p.sleepEndsAt, isNotNull);
      p.setSleepTimer(null);
      expect(p.sleepEndsAt, isNull);
    });

    test('reciters expose qualities and valid EveryAyah URLs', () {
      for (final r in Reciters.all) {
        expect(r.qualities, isNotEmpty);
        expect(r.folderFor(9999), isNotEmpty);
      }
      expect(
        AudioDownloads.remoteUrl('Alafasy_128kbps', 2, 255),
        'https://everyayah.com/data/Alafasy_128kbps/002255.mp3',
      );
      expect(Reciters.byId('alafasy').effectiveQuality(192), 128);
    });

    test('recorder supports stream formats and rejects playlists', () {
      expect(StreamRecorder.extensionForContentType('audio/mpeg'), 'mp3');
      expect(StreamRecorder.extensionForContentType('audio/aacp'), 'aac');
      expect(StreamRecorder.extensionForContentType('application/ogg'), 'ogg');
      expect(
        StreamRecorder.extensionForContentType('application/vnd.apple.mpegurl'),
        isNull,
      );
      expect(StreamRecorder.extensionForContentType('text/html'), isNull);
    });
  });

  group('Persistence', () {
    test('schema is created with all tables and survives CRUD', () async {
      final db = await openTestDb();
      addTearDown(db.close);
      expect(await db.version(), AppDatabase.schemaVersion);
      final tables = (await db.raw.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'",
      )).map((r) => r['name']).toSet();
      for (final t in [
        'saved_locations',
        'bookmarks',
        'recordings',
        'book_progress',
        'tasbeeh_counters',
        'worship_log',
        'radio_favorites',
        'audio_history',
        'memorization_sessions',
        'diagnostics',
      ]) {
        expect(tables, contains(t));
      }
      await db.upsert('bookmarks', {
        'kind': 'quran',
        'ref': '2:255',
        'title': 'x',
        'created_at': 1,
      });
      await db.upsert('bookmarks', {
        'kind': 'quran',
        'ref': '2:255',
        'title': 'y',
        'created_at': 2,
      });
      final rows = await db.rows('bookmarks');
      expect(rows.length, 1, reason: 'unique(kind, ref) must replace');
      expect(rows.first['title'], 'y');
      await db.upsert('worship_log', {
        'day': '2024-01-01',
        'key': 'fajr',
        'value': 1,
      });
      await db.wipeUserData();
      expect((await db.rows('bookmarks')), isEmpty);
      expect((await db.rows('worship_log')), isEmpty);
    });

    test('settings persist across controller instances', () async {
      final prefs = await openTestPrefs();
      final engine = NotificationEngine(prefs);
      await engine.savePrefs(
        const NotificationPrefs(
          modes: {'fajr': 'adhan', 'isha': 'silent'},
          reminderMinutes: [10, 20],
          persistent: true,
          suhoorMinutes: 30,
        ),
      );
      final reopened = NotificationEngine(prefs)..loadPrefs();
      expect(reopened.prefs.modeFor(PrayerName.fajr), AlertMode.adhan);
      expect(reopened.prefs.modeFor(PrayerName.isha), AlertMode.silent);
      expect(reopened.prefs.modeFor(PrayerName.asr), AlertMode.short);
      expect(reopened.prefs.reminderMinutes, [10, 20]);
      expect(reopened.prefs.persistent, isTrue);
      expect(reopened.prefs.suhoorMinutes, 30);
    });

    test('schedule status survives a restart', () {
      const st = ScheduleStatus(
        count: 35,
        exact: true,
        place: 'Makkah',
        message: 'ok',
      );
      final back = ScheduleStatus.fromJson(st.toJson());
      expect(back.count, 35);
      expect(back.exact, isTrue);
      expect(back.place, 'Makkah');
    });

    test('downloaded audio can be deleted', () async {
      final dir = await Directory.systemTemp.createTemp('alouni_audio');
      addTearDown(() => dir.delete(recursive: true));
      final dl = AudioDownloads(HttpService(), rootProvider: () async => dir);
      final f = await dl.fileFor('Alafasy_128kbps', 1, 1);
      await f.parent.create(recursive: true);
      await f.writeAsBytes([1, 2, 3]);
      expect(await dl.totalBytes(), 3);
      expect(await dl.isSurahDownloaded('Alafasy_128kbps', 1, 1), isTrue);
      await dl.deleteSurah('Alafasy_128kbps', 1, 1);
      expect(await dl.isSurahDownloaded('Alafasy_128kbps', 1, 1), isFalse);
    });
  });

  group('Utilities', () {
    test('zakat calculator applies nisab and 2.5%', () {
      final below = ZakatCalculator.calculate(
        cash: 1000,
        goldGrams: 0,
        silverGrams: 0,
        goldPricePerGram: 60,
        silverPricePerGram: 0.8,
        tradeGoods: 0,
        investments: 0,
        debts: 0,
        useGoldNisab: true,
      );
      expect(below.due, isFalse);
      final above = ZakatCalculator.calculate(
        cash: 10000,
        goldGrams: 0,
        silverGrams: 0,
        goldPricePerGram: 60,
        silverPricePerGram: 0.8,
        tradeGoods: 0,
        investments: 0,
        debts: 2000,
        useGoldNisab: true,
      );
      expect(above.nisab, 85 * 60);
      expect(above.due, isTrue);
      expect(above.amount, closeTo(8000 * 0.025, 0.001));
    });

    test('tajweed markup is split without changing letters', () {
      const markup =
          'ٱلْحَمْدُ لِلَّهِ رَبِّ <tajweed class=ham_wasl>ٱ</tajweed>لْعَ<tajweed class=madda_normal>ـٰ</tajweed>لَمِينَ <span class=end>٢</span>';
      final seg = parseTajweedMarkup(markup);
      expect(seg.where((s) => s.rule == 'ham_wasl').length, 1);
      expect(seg.where((s) => s.isEndMarker).single.text, '٢');
      expect(seg.map((s) => s.text).join().contains('ٱ'), isTrue);
      expect(TajweedRules.byClass('qalqalah'), isNotNull);
    });

    test('Arabic helpers and formatters', () {
      expect(
        ArabicText.normalize('الرَّحْمَٰنِ'),
        ArabicText.normalize('الرحمن'),
      );
      expect(ArabicText.toArabicDigits('255'), '٢٥٥');
      expect(formatDuration(const Duration(minutes: 3, seconds: 7)), '03:07');
      expect(formatBytes(1536), '1.5 KB');
    });

    test('Hijri conversion round trip (calculated Umm al-Qura)', () {
      final g = DateTime(2025, 3, 1);
      final h = HijriTools.fromGregorian(g);
      expect(HijriTools.toGregorian(h.hYear, h.hMonth, h.hDay), g);
      expect(h.hYear, 1446);
      expect(h.hMonth, 9, reason: 'Ramadan 1446 began around 1 March 2025');
    });
  });
}
