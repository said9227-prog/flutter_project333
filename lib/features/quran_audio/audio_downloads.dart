import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/http_service.dart';

/// Optional offline copies of Quran audio. Nothing is downloaded
/// automatically; users download one surah at a time and can delete it again.
class AudioDownloads {
  AudioDownloads(this._http, {Future<Directory> Function()? rootProvider})
    : _rootProvider = rootProvider ?? _defaultRoot;

  final HttpService _http;
  final Future<Directory> Function() _rootProvider;

  static Future<Directory> _defaultRoot() async {
    final base = await getApplicationDocumentsDirectory();
    return Directory('${base.path}/quran_audio');
  }

  static String pad3(int n) => n.toString().padLeft(3, '0');
  static String fileName(int surah, int ayah) =>
      '${pad3(surah)}${pad3(ayah)}.mp3';
  static String remoteUrl(String folder, int surah, int ayah) =>
      '${AppConstants.everyAyahBase}/$folder/${fileName(surah, ayah)}';

  Future<File> fileFor(String folder, int surah, int ayah) async {
    final root = await _rootProvider();
    return File('${root.path}/$folder/${fileName(surah, ayah)}');
  }

  Future<bool> isSurahDownloaded(
    String folder,
    int surah,
    int ayahCount,
  ) async {
    for (var a = 1; a <= ayahCount; a++) {
      if (!await (await fileFor(folder, surah, a)).exists()) return false;
    }
    return true;
  }

  /// Downloads every ayah file of [surah]. [onProgress] reports 0..1.
  /// Returns false when cancelled through [isCancelled].
  Future<bool> downloadSurah(
    String folder,
    int surah,
    int ayahCount, {
    void Function(double)? onProgress,
    bool Function()? isCancelled,
  }) async {
    for (var a = 1; a <= ayahCount; a++) {
      if (isCancelled?.call() ?? false) return false;
      final target = await fileFor(folder, surah, a);
      if (!await target.exists()) {
        await target.parent.create(recursive: true);
        final tmp = File('${target.path}.part');
        final response = await _http.openStream(remoteUrl(folder, surah, a));
        if (response.statusCode != 200) {
          throw HttpException('HTTP ${response.statusCode}');
        }
        final sink = tmp.openWrite();
        try {
          await response.stream.pipe(sink);
        } finally {
          await sink.close();
        }
        await tmp.rename(target.path);
      }
      onProgress?.call(a / ayahCount);
    }
    return true;
  }

  Future<void> deleteSurah(String folder, int surah, int ayahCount) async {
    for (var a = 1; a <= ayahCount; a++) {
      final f = await fileFor(folder, surah, a);
      if (await f.exists()) await f.delete();
    }
  }

  Future<int> totalBytes() async {
    final root = await _rootProvider();
    if (!await root.exists()) return 0;
    var sum = 0;
    await for (final e in root.list(recursive: true)) {
      if (e is File) sum += await e.length();
    }
    return sum;
  }

  Future<void> deleteAll() async {
    final root = await _rootProvider();
    if (await root.exists()) await root.delete(recursive: true);
  }
}
