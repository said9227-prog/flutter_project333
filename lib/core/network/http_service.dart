import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../constants/app_constants.dart';
import '../errors/failures.dart';

/// Result of a JSON request. [fromCache] is true when the network failed and a
/// previously cached copy was returned instead.
class JsonResult {
  const JsonResult(this.data, {this.fromCache = false, this.fetchedAt});
  final dynamic data;
  final bool fromCache;
  final DateTime? fetchedAt;
}

/// HTTPS-only network client with an on-disk response cache.
/// No polling happens here: every request is triggered by an explicit user
/// action or a one-off refresh.
class HttpService {
  HttpService({http.Client? client, Future<Directory> Function()? cacheDir})
    : _client = client ?? http.Client(),
      _cacheDir = cacheDir ?? _defaultCacheDir;

  final http.Client _client;
  final Future<Directory> Function() _cacheDir;

  static Future<Directory> _defaultCacheDir() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/http_cache');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Uri _secure(String url) {
    final uri = Uri.parse(url);
    if (uri.scheme != 'https') {
      throw const NetworkFailure('Only HTTPS requests are allowed.');
    }
    return uri;
  }

  Future<File> _file(String key) async {
    final dir = await _cacheDir();
    return File(
      '${dir.path}/${key.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_')}.json',
    );
  }

  Future<JsonResult?> readCache(String key) async {
    try {
      final f = await _file(key);
      if (!await f.exists()) return null;
      return JsonResult(
        jsonDecode(await f.readAsString()),
        fromCache: true,
        fetchedAt: await f.lastModified(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<JsonResult> getJson(
    String url, {
    String? cacheKey,
    Duration timeout = const Duration(seconds: 15),
    Map<String, String>? headers,
    bool preferCache = false,
  }) async {
    if (preferCache && cacheKey != null) {
      final cached = await readCache(cacheKey);
      if (cached != null) return cached;
    }
    try {
      final response = await _client
          .get(
            _secure(url),
            headers: {
              'User-Agent': AppConstants.userAgent,
              'Accept': 'application/json',
              ...?headers,
            },
          )
          .timeout(timeout);
      if (response.statusCode != 200) {
        throw NetworkFailure('HTTP ${response.statusCode} for $url');
      }
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (cacheKey != null) {
        try {
          await (await _file(cacheKey)).writeAsString(jsonEncode(data));
        } catch (_) {
          // Caching is best effort.
        }
      }
      return JsonResult(data, fetchedAt: DateTime.now());
    } catch (e) {
      if (cacheKey != null) {
        final cached = await readCache(cacheKey);
        if (cached != null) return cached;
      }
      if (e is Failure) rethrow;
      throw NetworkFailure(e.toString());
    }
  }

  Future<dynamic> postJson(
    String url, {
    required Object body,
    Map<String, String>? headers,
    Duration timeout = const Duration(seconds: 40),
    bool form = false,
  }) async {
    try {
      final response = await _client
          .post(
            _secure(url),
            headers: {
              'User-Agent': AppConstants.userAgent,
              if (!form) 'Content-Type': 'application/json',
              ...?headers,
            },
            body: form ? body : jsonEncode(body),
          )
          .timeout(timeout);
      if (response.statusCode != 200) {
        throw NetworkFailure('HTTP ${response.statusCode}');
      }
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (e) {
      if (e is Failure) rethrow;
      throw NetworkFailure(e.toString());
    }
  }

  /// Creates a streamed GET request (used by the radio recorder and the
  /// audio downloader).
  Future<http.StreamedResponse> openStream(
    String url, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final request = http.Request('GET', _secure(url))
      ..headers['User-Agent'] = AppConstants.userAgent
      ..headers['Icy-MetaData'] = '0';
    try {
      return await _client.send(request).timeout(timeout);
    } catch (e) {
      throw NetworkFailure(e.toString());
    }
  }

  Future<void> clearCache() async {
    final dir = await _cacheDir();
    if (await dir.exists()) {
      await for (final f in dir.list()) {
        if (f is File) await f.delete();
      }
    }
  }
}
