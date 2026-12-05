import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:path_provider/path_provider.dart';

/// Offline-first page data for the Madinah Hafs mushaf.
/// Only the visible page is fetched while reading; bulk download is sequential.
class MushafVectorStore {
  static const int pageCount = 604;
  static const String edition = 'hafs-kfqc';
  static const String version = 'v1.1.1';
  static const String source = 'https://cdn.quran.ws/svg/pages/$version/$edition';

  Future<Directory> _directory() async {
    final root = await getApplicationSupportDirectory();
    final directory = Directory(
      '${root.path}/mushaf_${edition}_${version.replaceAll('.', '_')}',
    );
    if (!await directory.exists()) await directory.create(recursive: true);
    return directory;
  }

  Future<File> _file(int page, String extension) async {
    if (page < 1 || page > pageCount) {
      throw RangeError.range(page, 1, pageCount, 'page');
    }
    final directory = await _directory();
    return File('${directory.path}/${page.toString().padLeft(3, '0')}.$extension');
  }

  Future<int> downloadedCount() async {
    final directory = await _directory();
    var count = 0;
    for (var page = 1; page <= pageCount; page++) {
      final stem = page.toString().padLeft(3, '0');
      if (await _validSvg(File('${directory.path}/$stem.svg')) &&
          await _validJson(File('${directory.path}/$stem.json'))) {
        count++;
      }
    }
    return count;
  }

  Future<MushafPageBundle> loadPage(int page) async {
    final svgFile = await _file(page, 'svg');
    final jsonFile = await _file(page, 'json');
    await _ensureAsset(svgFile, page, 'svg');
    await _ensureAsset(jsonFile, page, 'json');
    final svg = await svgFile.readAsString();
    final decoded = jsonDecode(await jsonFile.readAsString());
    if (decoded is! List) throw const FormatException('Ayah map must be a JSON array');
    final regions = decoded
        .whereType<Map<String, dynamic>>()
        .map(MushafAyahRegion.fromJson)
        .where((region) => region.contours.isNotEmpty)
        .toList(growable: false);
    if (regions.isEmpty) throw FormatException('No ayah regions for page $page');
    return MushafPageBundle(
      page: page,
      svgFile: svgFile,
      viewBox: _readViewBox(svg),
      regions: regions,
    );
  }

  Future<void> downloadAll({
    required void Function(int completed, int total) onProgress,
  }) async {
    for (var page = 1; page <= pageCount; page++) {
      Object? lastError;
      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          await _ensureAsset(await _file(page, 'svg'), page, 'svg');
          await _ensureAsset(await _file(page, 'json'), page, 'json');
          lastError = null;
          break;
        } catch (error) {
          lastError = error;
          await Future<void>.delayed(Duration(milliseconds: 500 * (attempt + 1)));
        }
      }
      if (lastError != null) {
        throw Exception('تعذر تنزيل صفحة $page بعد ثلاث محاولات: $lastError');
      }
      onProgress(page, pageCount);
    }
  }

  Future<void> _ensureAsset(File target, int page, String extension) async {
    final valid = extension == 'svg'
        ? await _validSvg(target)
        : await _validJson(target);
    if (valid) return;
    final temporary = File('${target.path}.part');
    if (await temporary.exists()) await temporary.delete();
    final client = HttpClient()..autoUncompress = true;
    client.connectionTimeout = const Duration(seconds: 25);
    try {
      final uri = Uri.parse('$source/${page.toString().padLeft(3, '0')}.$extension');
      final request = await client.getUrl(uri).timeout(const Duration(seconds: 35));
      request.headers.set(HttpHeaders.userAgentHeader, 'AlouniIslamic-Mushaf/1.0');
      final response = await request.close().timeout(const Duration(seconds: 45));
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('Quran.ws page $page.$extension HTTP ${response.statusCode}', uri: uri);
      }
      await response.pipe(temporary.openWrite()).timeout(const Duration(seconds: 60));
      final downloadedValid = extension == 'svg'
          ? await _validSvg(temporary)
          : await _validJson(temporary);
      if (!downloadedValid) {
        if (await temporary.exists()) await temporary.delete();
        throw FormatException('Invalid downloaded page $page.$extension');
      }
      if (await target.exists()) await target.delete();
      await temporary.rename(target.path);
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> _validSvg(File file) async {
    if (!await file.exists() || await file.length() < 1000) return false;
    final handle = await file.open();
    try {
      final header = utf8.decode(await handle.read(2048), allowMalformed: true);
      return header.contains('<svg') && header.contains('viewBox=');
    } finally {
      await handle.close();
    }
  }

  Future<bool> _validJson(File file) async {
    if (!await file.exists() || await file.length() < 3) return false;
    try {
      return jsonDecode(await file.readAsString()) is List;
    } catch (_) {
      return false;
    }
  }

  MushafViewBox _readViewBox(String svg) {
    final match = RegExp(r'viewBox="([^"]+)"').firstMatch(svg) ??
        RegExp(r"viewBox='([^']+)'").firstMatch(svg);
    if (match == null) throw const FormatException('SVG viewBox is missing');
    final values = match.group(1)!.trim().split(RegExp(r'\s+'))
        .map(double.parse).toList(growable: false);
    if (values.length != 4 || values[2] <= 0 || values[3] <= 0) {
      throw const FormatException('Invalid SVG viewBox');
    }
    return MushafViewBox(
      left: values[0], top: values[1], width: values[2], height: values[3],
    );
  }
}

class MushafPageBundle {
  const MushafPageBundle({
    required this.page, required this.svgFile,
    required this.viewBox, required this.regions,
  });
  final int page;
  final File svgFile;
  final MushafViewBox viewBox;
  final List<MushafAyahRegion> regions;
}

class MushafViewBox {
  const MushafViewBox({
    required this.left, required this.top,
    required this.width, required this.height,
  });
  final double left, top, width, height;
}

class MushafAyahRegion {
  const MushafAyahRegion({
    required this.surah, required this.ayah, required this.contours,
  });
  final int surah, ayah;
  final List<List<Offset>> contours;

  factory MushafAyahRegion.fromJson(Map<String, dynamic> json) {
    final polygon = json['polygon'];
    if (polygon is! String) throw const FormatException('Ayah polygon is missing');
    return MushafAyahRegion(
      surah: (json['surahNumber'] as num).toInt(),
      ayah: (json['ayahNumber'] as num).toInt(),
      contours: _parsePolygon(polygon),
    );
  }

  Path toPath(MushafViewBox viewBox, Size size) {
    final path = Path();
    final sx = size.width / viewBox.width;
    final sy = size.height / viewBox.height;
    for (final contour in contours) {
      if (contour.length < 3) continue;
      path.moveTo(
        (contour.first.dx - viewBox.left) * sx,
        (contour.first.dy - viewBox.top) * sy,
      );
      for (final point in contour.skip(1)) {
        path.lineTo((point.dx - viewBox.left) * sx, (point.dy - viewBox.top) * sy);
      }
      path.close();
    }
    return path;
  }

  static List<List<Offset>> _parsePolygon(String source) {
    final tokens = RegExp(
      r'[MLZ]|[-+]?(?:\d*\.\d+|\d+\.?\d*)(?:[eE][-+]?\d+)?',
    ).allMatches(source).map((match) => match.group(0)!).toList();
    if (tokens.any((token) => token == 'M' || token == 'L')) {
      final contours = <List<Offset>>[];
      var current = <Offset>[];
      var index = 0;
      while (index < tokens.length) {
        final command = tokens[index++];
        if (command == 'Z') {
          if (current.isNotEmpty) contours.add(current);
          current = <Offset>[];
        } else if (command == 'M' || command == 'L') {
          if (index + 1 >= tokens.length) break;
          final x = double.tryParse(tokens[index++]);
          final y = double.tryParse(tokens[index++]);
          if (x == null || y == null) continue;
          if (command == 'M' && current.isNotEmpty) {
            contours.add(current);
            current = <Offset>[];
          }
          current.add(Offset(x, y));
        }
      }
      if (current.isNotEmpty) contours.add(current);
      return contours.where((contour) => contour.length >= 3).toList();
    }
    final points = <Offset>[];
    for (final pair in source.trim().split(RegExp(r'\s+'))) {
      final coordinates = pair.split(',');
      if (coordinates.length != 2) continue;
      final x = double.tryParse(coordinates[0]);
      final y = double.tryParse(coordinates[1]);
      if (x != null && y != null) points.add(Offset(x, y));
    }
    return points.length >= 3 ? [points] : const [];
  }
}
