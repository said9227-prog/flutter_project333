import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

dynamic _decodeJson(String raw) => jsonDecode(raw);

/// Loads bundled JSON assets. Large files are decoded in a background isolate
/// and cached in memory after the first read (lazy loading).
class AssetLoader {
  AssetLoader({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final Map<String, Future<dynamic>> _cache = {};

  Future<dynamic> json(String path) => _cache.putIfAbsent(path, () async {
    final raw = await _bundle.loadString(path);
    return raw.length > 50000 ? compute(_decodeJson, raw) : jsonDecode(raw);
  });

  Future<Map<String, dynamic>> map(String path) async =>
      (await json(path)) as Map<String, dynamic>;

  Future<List<dynamic>> list(String path) async =>
      (await json(path)) as List<dynamic>;

  void evict(String path) => _cache.remove(path);
}
