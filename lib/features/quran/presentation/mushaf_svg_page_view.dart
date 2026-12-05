import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'mushaf_svg_asset_store.dart';

class MushafSvgPageData {
  const MushafSvgPageData({required this.svg, required this.words});
  final String svg;
  final List<MushafWordBox> words;
}

class MushafWordBox {
  const MushafWordBox(this.key, this.left, this.top, this.right, this.bottom);
  final String key;
  final double left;
  final double top;
  final double right;
  final double bottom;

  factory MushafWordBox.fromJson(Map<String, dynamic> json) {
    final box = (json['box'] as List).map((v) => (v as num).toDouble()).toList();
    if (box.length != 4) throw const FormatException('Word box must have 4 values');
    return MushafWordBox(json['word_key'] as String, box[0], box[1], box[2], box[3]);
  }
}

/// Displays the upstream KFGQPC vector page with ayah and word geometry.
/// Both artwork and geometry are downloaded into app-private storage.
class MushafSvgPageView extends StatefulWidget {
  const MushafSvgPageView({
    super.key,
    required this.page,
    required this.surah,
    required this.ayah,
    required this.store,
  });

  final int page;
  final int surah;
  final int ayah;
  final MushafSvgAssetStore store;

  @override
  State<MushafSvgPageView> createState() => _MushafSvgPageViewState();
}

class _MushafSvgPageViewState extends State<MushafSvgPageView> {
  Future<MushafSvgPageData>? _future;
  String? _selectedWord;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant MushafSvgPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page ||
        oldWidget.surah != widget.surah ||
        oldWidget.ayah != widget.ayah) {
      _selectedWord = null;
      _future = _load();
    }
  }

  Future<MushafSvgPageData> _load() async {
    final files = await Future.wait([
      widget.store.ayahPage(widget.page),
      widget.store.wordPage(widget.page),
      widget.store.wordIndex(widget.page),
    ]);
    final ayahSvg = await files[0].readAsString();
    final wordsSvg = await files[1].readAsString();
    final index = jsonDecode(await files[2].readAsString()) as Map<String, dynamic>;
    final rawWords = index['words'] as List<dynamic>? ?? const [];
    final words = rawWords
        .whereType<Map<String, dynamic>>()
        .map(MushafWordBox.fromJson)
        .toList(growable: false);
    return MushafSvgPageData(
      svg: _mergeAyahLayer(wordsSvg, ayahSvg, widget.surah, widget.ayah,
          selectedWord: _selectedWord),
      words: words,
    );
  }

  String _mergeAyahLayer(String base, String ayahSource, int surah, int ayah,
      {String? selectedWord}) {
    final polygonTags = RegExp(r'''<path\b[^>]*class=["'][^"']*ayahPolygon[^"']*["'][^>]*>''')
        .allMatches(ayahSource);
    String? activePolygon;
    for (final match in polygonTags) {
      final tag = match.group(0)!;
      final s = RegExp(r'''\bsurah=["'](\d+)["']''').firstMatch(tag);
      final a = RegExp(r'''\bayah=["'](\d+)["']''').firstMatch(tag);
      if (s != null && a != null &&
          int.tryParse(s.group(1)!) == surah &&
          int.tryParse(a.group(1)!) == ayah) {
        activePolygon = tag
            .replaceFirst(RegExp(r'''\bfill-opacity=["'][^"']*["']'''), 'fill-opacity="0.24"')
            .replaceFirst(RegExp(r'''\bfill=["'][^"']*["']'''), 'fill="#D7A84B"');
        if (!activePolygon.contains('fill=')) {
          activePolygon = activePolygon.replaceFirst('class=', 'fill="#D7A84B" class=');
        }
        if (!activePolygon.contains('fill-opacity=')) {
          activePolygon = activePolygon.replaceFirst('class=', 'fill-opacity="0.24" class=');
        }
        break;
      }
    }
    var result = base;
    if (activePolygon != null) {
      result = result.replaceFirst('</svg>', '$activePolygon</svg>');
    }
    if (selectedWord != null) result = _paintWord(result, selectedWord);
    return result;
  }

  String _paintWord(String svg, String key) {
    final escaped = RegExp.escape(key);
    final marker = RegExp(r'''data-word-key=["']'''+escaped+r'''["']''').firstMatch(svg);
    if (marker == null) return svg;
    final start = svg.lastIndexOf('<g', marker.start);
    if (start < 0) return svg;
    var depth = 0;
    var end = -1;
    final tags = RegExp(r'<\/?g\b[^>]*>').allMatches(svg, start);
    for (final tag in tags) {
      if (tag.group(0)!.startsWith('</')) {
        depth--;
        if (depth == 0) {
          end = tag.end;
          break;
        }
      } else if (!tag.group(0)!.endsWith('/>')) {
        depth++;
      }
    }
    if (end <= start) return svg;
    var group = svg.substring(start, end);
    group = group.replaceAll(
      RegExp(r'''\bfill=["'][^"']+["']'''),
      'fill="#D7A84B"',
    );
    return svg.replaceRange(start, end, group);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MushafSvgPageData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('تعذر تحميل بيانات الصفحة: ${snapshot.error}',
                textAlign: TextAlign.center),
          ));
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final data = snapshot.data!;
        final viewBox = _viewBox(data.svg);
        return LayoutBuilder(builder: (context, constraints) {
          final fit = _fitRect(viewBox, Size(constraints.maxWidth, constraints.maxHeight));
          return Stack(children: [
            Positioned.fill(
              child: SvgPicture.string(
                data.svg,
                fit: BoxFit.contain,
                alignment: Alignment.center,
                key: ValueKey('${widget.page}-${widget.surah}-${widget.ayah}-$_selectedWord'),
              ),
            ),
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTapUp: (details) {
                  final scale = fit.width / viewBox.width;
                  final x = (details.localPosition.dx - fit.left) / scale + viewBox.left;
                  final y = (details.localPosition.dy - fit.top) / scale + viewBox.top;
                  for (final word in data.words.reversed) {
                    if (x >= word.left && x <= word.right &&
                        y >= word.top && y <= word.bottom) {
                      setState(() {
                        _selectedWord = _selectedWord == word.key ? null : word.key;
                        _future = _load();
                      });
                      return;
                    }
                  }
                },
                child: CustomPaint(
                  painter: _WordBoxPainter(
                    words: data.words,
                    viewBox: viewBox,
                    selectedWord: _selectedWord,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ]);
        });
      },
    );
  }

  _MushafViewBox _viewBox(String svg) {
    final match = RegExp(r'''viewBox=["']([^"']+)["']''').firstMatch(svg);
    final values = match?.group(1)?.trim().split(RegExp(r'\s+'));
    if (values == null || values.length != 4) {
      return const _MushafViewBox(0, 0, 345, 550);
    }
    final n = values.map(double.parse).toList();
    return _MushafViewBox(n[0], n[1], n[2], n[3]);
  }

  Rect _fitRect(_MushafViewBox box, Size size) {
    final scale = (size.width / box.width).clamp(0.0, size.height / box.height).toDouble();
    final width = box.width * scale;
    final height = box.height * scale;
    return Rect.fromLTWH((size.width - width) / 2, (size.height - height) / 2,
        width, height);
  }
}

class _MushafViewBox {
  const _MushafViewBox(this.left, this.top, this.width, this.height);
  final double left;
  final double top;
  final double width;
  final double height;
}

class _WordBoxPainter extends CustomPainter {
  const _WordBoxPainter({
    required this.words,
    required this.viewBox,
    required this.selectedWord,
  });
  final List<MushafWordBox> words;
  final _MushafViewBox viewBox;
  final String? selectedWord;

  @override
  void paint(Canvas canvas, Size size) {
    if (selectedWord == null) return;
    final scale = (size.width / viewBox.width).clamp(0.0, size.height / viewBox.height).toDouble();
    final fittedWidth = viewBox.width * scale;
    final fittedHeight = viewBox.height * scale;
    final dx = (size.width - fittedWidth) / 2;
    final dy = (size.height - fittedHeight) / 2;
    final word = words.where((w) => w.key == selectedWord).firstOrNull;
    if (word == null) return;
    final rect = Rect.fromLTRB(
      dx + (word.left - viewBox.left) * scale,
      dy + (word.top - viewBox.top) * scale,
      dx + (word.right - viewBox.left) * scale,
      dy + (word.bottom - viewBox.top) * scale,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3)),
      Paint()..color = const Color(0x55D7A84B),
    );
  }

  @override
  bool shouldRepaint(covariant _WordBoxPainter oldDelegate) =>
      oldDelegate.selectedWord != selectedWord ||
      oldDelegate.words != words ||
      oldDelegate.viewBox != viewBox;
}
