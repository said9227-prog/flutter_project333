import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// On-device, offline-first downloader for the pinned Hafs/KFGQPC Mushaf data.
/// Artwork is fetched after installation; nothing from these large corpora is
/// embedded in the APK. Sources are immutable CDN releases.
class MushafSvgAssetStore {
  static const int pageCount = 604;
  static const int assetCount = pageCount * 3;
  static const String ayahVersion = 'v1.1.1';
  static const String wordsVersion = 'v2.0.0';

  static const String _ayahBase =
      'https://cdn.quran.ws/svg/pages/$ayahVersion/hafs-kfqc';
  static const String _wordsBase =
      'https://cdn.quran.ws/svg/elements/$wordsVersion/words';

  Future<Directory> _root() async {
    final support = await getApplicationSupportDirectory();
    final root = Directory('${support.path}/quran_mushaf_svg_hafs_kfqc');
    if (!await root.exists()) await root.create(recursive: true);
    return root;
  }

  String _page(int page) => page.toString().padLeft(3, '0');

  Future<File> _file(String name) async {
    if (name.contains('/') || name.contains('..')) {
      throw ArgumentError.value(name, 'name', 'Invalid asset name');
    }
    return File('${(await _root()).path}/$name');
  }

  Future<File> _download(String url, String name, {required bool json}) async {
    final target = await _file(name);
    if (await _valid(target, json: json)) return target;
    final temp = File('${target.path}.part');
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 25)
      ..userAgent = 'AlouniIslamic-QuranReader/3.0';
    try {
      final request = await client.getUrl(Uri.parse(url))
          .timeout(const Duration(seconds: 35));
      request.headers.set(HttpHeaders.acceptHeader,
          json ? 'application/json' : 'image/svg+xml');
      final response = await request.close()
          .timeout(const Duration(seconds: 50));
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('Mushaf asset HTTP ${response.statusCode}: $url');
      }
      final sink = temp.openWrite();
      await response.pipe(sink).timeout(const Duration(minutes: 2));
      if (!await _valid(temp, json: json)) {
        if (await temp.exists()) await temp.delete();
        throw FormatException('Invalid Mushaf asset: $name');
      }
      if (await target.exists()) await target.delete();
      return await temp.rename(target.path);
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> _valid(File file, {required bool json}) async {
    if (!await file.exists() || await file.length() < 20) return false;
    try {
      final head = await file.open();
      final bytes = await head.read(256);
      await head.close();
      final text = utf8.decode(bytes, allowMalformed: true).trimLeft();
      if (json) {
        // The index begins with a JSON object; parsing full contents is done
        // by the viewer, while this check rejects HTML/error pages.
        return text.startsWith('{') || text.startsWith('[');
      }
      return text.startsWith('<?xml') || text.startsWith('<svg');
    } catch (_) {
      return false;
    }
  }

  Future<File> ayahPage(int page) {
    _checkPage(page);
    return _download('$_ayahBase/${_page(page)}.svg',
        'ayah_${_page(page)}.svg', json: false);
  }

  Future<File> wordPage(int page) {
    _checkPage(page);
    return _download('$_wordsBase/pages/${_page(page)}.svg',
        'words_${_page(page)}.svg', json: false);
  }

  Future<File> wordIndex(int page) {
    _checkPage(page);
    return _download('$_wordsBase/index/by-page/${_page(page)}.json',
        'words_${_page(page)}.json', json: true);
  }

  void _checkPage(int page) {
    if (page < 1 || page > pageCount) {
      throw RangeError.range(page, 1, pageCount, 'page');
    }
  }

  Future<int> downloadedCount() async {
    var count = 0;
    for (var p = 1; p <= pageCount; p++) {
      for (final name in [
        'ayah_${_page(p)}.svg',
        'words_${_page(p)}.svg',
        'words_${_page(p)}.json',
      ]) {
        if (await _valid(await _file(name), json: name.endsWith('.json'))) {
          count++;
        }
      }
    }
    return count;
  }

  /// Download the complete two-layer Mushaf and all per-page word geometry.
  /// Assets are fetched sequentially to keep peak memory/network use low.
  Future<void> _downloadIfMissing(
    String name,
    bool json,
    Future<File> Function() load,
    void Function() onDone,
  ) async {
    if (!await _valid(await _file(name), json: json)) {
      await load();
      onDone();
    }
  }

  Future<void> downloadAll({
    required void Function(int completed, int total) onProgress,
  }) async {
    var completed = await downloadedCount();
    onProgress(completed, assetCount);
    for (var page = 1; page <= pageCount; page++) {
      final id = _page(page);
      await _downloadIfMissing('ayah_$id.svg', false, () => ayahPage(page), () {
        completed++;
        onProgress(completed, assetCount);
      });
      await _downloadIfMissing('words_$id.svg', false, () => wordPage(page), () {
        completed++;
        onProgress(completed, assetCount);
      });
      await _downloadIfMissing('words_$id.json', true, () => wordIndex(page), () {
        completed++;
        onProgress(completed, assetCount);
      });
    }
  }

  Future<void> deleteAll() async {
    final root = await _root();
    if (await root.exists()) await root.delete(recursive: true);
  }
}
