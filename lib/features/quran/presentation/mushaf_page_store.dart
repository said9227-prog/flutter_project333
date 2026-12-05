import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// On-demand cache for 604 published Madinah-style page PNGs.\n/// See assets/quran/MUSHAF_SOURCES.md for provenance and verification limits.
class MushafPageStore {
  static const int pageCount = 604;
  static const String source = 'https://raw.githubusercontent.com/Miftah-Fentaw/Quran_webp/main/png';

  Future<Directory> _directory() async {
    final root = await getApplicationSupportDirectory();
    final dir = Directory('${root.path}/mushaf_madinah_png');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<File> fileFor(int page) async {
    if (page < 1 || page > pageCount) throw RangeError.range(page, 1, pageCount, 'page');
    final dir = await _directory();
    return File('${dir.path}/$page.png');
  }

  Future<int> downloadedCount() async {
    final dir = await _directory();
    var count = 0;
    for (var page = 1; page <= pageCount; page++) {
      final f = File('${dir.path}/$page.png');
      if (await _validPng(f)) count++;
    }
    return count;
  }

  Future<File> ensurePage(int page) async {
    final target = await fileFor(page);
    if (await _validPng(target)) return target;
    final temp = File('${target.path}.part');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
    try {
      final request = await client.getUrl(Uri.parse('$source/$page.png')).timeout(const Duration(seconds: 35));
      request.headers.set(HttpHeaders.userAgentHeader, 'AlouniIslamic-Mushaf/1.0');
      final response = await request.close().timeout(const Duration(seconds: 40));
      if (response.statusCode != HttpStatus.ok) throw HttpException('Page $page HTTP ${response.statusCode}');
      final sink = temp.openWrite();
      await response.pipe(sink).timeout(const Duration(seconds: 45));
      if (!await _validPng(temp)) {
        if (await temp.exists()) await temp.delete();
        throw const FormatException('Downloaded page is not a valid PNG');
      }
      if (await target.exists()) await target.delete();
      return await temp.rename(target.path);
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> _validPng(File file) async {
    if (!await file.exists() || await file.length() < 1000) return false;
    final raf = await file.open();
    try {
      final b = await raf.read(8);
      return b.length == 8 && b[0] == 137 && b[1] == 80 && b[2] == 78 && b[3] == 71 && b[4] == 13 && b[5] == 10 && b[6] == 26 && b[7] == 10;
    } finally {
      await raf.close();
    }
  }

  /// Downloads missing/corrupt pages only, one at a time to limit RAM/network pressure.
  Future<void> downloadAll({required void Function(int completed, int total) onProgress}) async {
    for (var page = 1; page <= pageCount; page++) {
      final file = await fileFor(page);
      if (!await _validPng(file)) {
        Object? error;
        for (var attempt = 0; attempt < 3; attempt++) {
          try {
            await ensurePage(page);
            error = null;
            break;
          } catch (e) {
            error = e;
            await Future<void>.delayed(Duration(milliseconds: 350 * (attempt + 1)));
          }
        }
        if (error != null) throw Exception('Page $page failed after 3 attempts: $error');
      }
      onProgress(page, pageCount);
    }
  }
}
