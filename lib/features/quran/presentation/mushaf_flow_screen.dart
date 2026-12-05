import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/app_localization.dart';
import '../../../core/utilities/arabic_text.dart';
import '../../quran_audio/quran_audio_controller.dart';
import '../../quran_tafsir/ayah_details_sheet.dart';
import '../../settings/settings_controller.dart';
import '../data/quran_repository.dart';
import '../domain/quran_models.dart';
import 'quran_controller.dart';

/// Continuous text Mushaf reader inspired by Quran Offline's flowing layout.
///
/// Arabic ayat are rendered as one RTL paragraph: verse boundaries are marked
/// inline, not as separate vertical cards. English translation is optional and
/// is kept in a separate, clearly labelled section so it never interrupts the
/// Arabic Mushaf flow.
class MushafFlowScreen extends StatefulWidget {
  const MushafFlowScreen({
    super.key,
    required this.surah,
    this.startAyah = 1,
  });

  final int surah;
  final int startAyah;

  @override
  State<MushafFlowScreen> createState() => _MushafFlowScreenState();
}

class _MushafFlowScreenState extends State<MushafFlowScreen> {
  final ScrollController _scroll = ScrollController();
  final Map<int, GlobalKey> _ayahAnchors = {};
  final Map<int, TapGestureRecognizer> _tapRecognizers = {};
  late final QuranRepository _repo;
  late final QuranController _quran;
  late final QuranAudioController _audio;
  late final Surah _surah;
  late final Future<List<String>> _translationFuture;
  int _visibleAyah = 1;
  int _lastFollowedAyah = 0;

  @override
  void initState() {
    super.initState();
    _repo = context.read<QuranRepository>();
    _quran = context.read<QuranController>();
    _audio = context.read<QuranAudioController>();
    _surah = _repo.surah(widget.surah);
    _visibleAyah = widget.startAyah.clamp(1, _surah.ayahCount).toInt();
    _translationFuture = _repo.translation(widget.surah);

    for (final ayah in _surah.ayahs) {
      _ayahAnchors[ayah.number] = GlobalKey(debugLabel: 'ayah-${widget.surah}-${ayah.number}');
      _tapRecognizers[ayah.number] = TapGestureRecognizer()
        ..onTap = () => _playAyah(ayah.number);
    }

    _audio.addListener(_followAudio);
    _scroll.addListener(_trackVisibleAyah);
    WidgetsBinding.instance.addPostFrameCallback((_) => _jumpTo(_visibleAyah));
  }

  Future<void> _playAyah(int ayah) async {
    _visibleAyah = ayah;
    await _quran.markRead(widget.surah, ayah);
    if (!mounted) return;
    await _audio.playSurah(widget.surah, startAyah: ayah);
  }

  void _followAudio() {
    if (!mounted ||
        !_audio.isActive ||
        _audio.surah != widget.surah ||
        _audio.ayah < 1 ||
        _audio.ayah == _lastFollowedAyah) {
      return;
    }
    _lastFollowedAyah = _audio.ayah;
    _visibleAyah = _audio.ayah;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _audio.isActive && _audio.surah == widget.surah) {
        _jumpTo(_audio.ayah);
      }
    });
  }

  void _jumpTo(int ayah) {
    final target = _ayahAnchors[ayah]?.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeInOut,
      alignment: 0.18,
    );
  }

  /// Track the first verse anchor at or below the reading viewport. This is
  /// used to save a meaningful last-read position without writing on every
  /// scroll event.
  void _trackVisibleAyah() {
    if (!mounted || !_scroll.hasClients) return;
    final top = MediaQuery.paddingOf(context).top + kToolbarHeight + 12;
    for (final ayah in _surah.ayahs) {
      final render = _ayahAnchors[ayah.number]?.currentContext?.findRenderObject();
      if (render is! RenderBox || !render.hasSize) continue;
      if (render.localToGlobal(Offset.zero).dy >= top) {
        _visibleAyah = ayah.number;
        return;
      }
    }
    _visibleAyah = _surah.ayahCount;
  }

  List<InlineSpan> _arabicSpans(ColorScheme colors) {
    final spans = <InlineSpan>[];
    for (final ayah in _surah.ayahs) {
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: SizedBox(
            key: _ayahAnchors[ayah.number],
            width: 1,
            height: 1,
          ),
        ),
      );

      final isCurrent = _audio.isActive &&
          _audio.surah == widget.surah &&
          _audio.ayah == ayah.number;
      final textColor = isCurrent ? colors.onPrimaryContainer : colors.onSurface;
      final markerColor = isCurrent ? colors.primary : colors.tertiary;
      spans.add(
        TextSpan(
          text: '${_repo.displayText(ayah)} ',
          style: TextStyle(
            color: textColor,
            backgroundColor: isCurrent ? colors.primaryContainer : null,
          ),
          recognizer: _tapRecognizers[ayah.number],
        ),
      );
      spans.add(
        TextSpan(
          text: '۝${ArabicText.toArabicDigits('${ayah.number}')} ',
          style: TextStyle(
            color: markerColor,
            fontSize: 0.78 * context.watch<SettingsController>().quranFontSize,
            fontWeight: FontWeight.w700,
            backgroundColor: isCurrent ? colors.primaryContainer : null,
          ),
          recognizer: _tapRecognizers[ayah.number],
        ),
      );
    }
    return spans;
  }

  Future<void> _openTextSettings(SettingsController settings) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: StatefulBuilder(
            builder: (context, setSheetState) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(context.tr('حجم الخط العربي', 'Arabic font size')),
                Slider(
                  min: 20,
                  max: 48,
                  divisions: 14,
                  value: settings.quranFontSize,
                  onChanged: (value) {
                    settings.setQuranFontSize(value);
                    setSheetState(() {});
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('إظهار الإنجليزية', 'Show English translation')),
                  value: settings.showTranslation,
                  onChanged: (value) {
                    settings.setShowTranslation(value);
                    setSheetState(() {});
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _audio.removeListener(_followAudio);
    _scroll.removeListener(_trackVisibleAyah);
    for (final recognizer in _tapRecognizers.values) {
      recognizer.dispose();
    }
    unawaited(_quran.markRead(widget.surah, _visibleAyah));
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final audio = context.watch<QuranAudioController>();
    final colors = Theme.of(context).colorScheme;
    final fontSize = settings.quranFontSize;

    return Scaffold(
      appBar: AppBar(
        title: Text(_surah.nameAr, style: const TextStyle(fontFamily: 'AmiriQuran')),
        actions: [
          IconButton(
            tooltip: settings.showTranslation
                ? context.tr('إخفاء الإنجليزية', 'Hide English')
                : context.tr('إظهار الإنجليزية', 'Show English'),
            icon: Icon(settings.showTranslation ? Icons.translate : Icons.g_translate),
            onPressed: () => settings.setShowTranslation(!settings.showTranslation),
          ),
          IconButton(
            tooltip: context.tr('إعدادات القراءة', 'Reading settings'),
            icon: const Icon(Icons.text_fields),
            onPressed: () => _openTextSettings(settings),
          ),
          IconButton(
            tooltip: audio.isActive && audio.surah == widget.surah
                ? context.tr('إيقاف مؤقت', 'Pause')
                : context.tr('تشغيل السورة', 'Play surah'),
            icon: Icon(
              audio.isPlaying && audio.surah == widget.surah
                  ? Icons.pause_circle_outline
                  : Icons.play_circle_outline,
            ),
            onPressed: () {
              if (audio.isActive && audio.surah == widget.surah) {
                audio.toggle();
              } else {
                audio.playSurah(widget.surah, startAyah: _visibleAyah);
              }
            },
          ),
        ],
      ),
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  Text(
                    _surah.nameAr,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'AmiriQuran',
                      fontSize: 30,
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_surah.nameEn} · ${_surah.ayahCount} ${context.tr('آية', 'ayahs')}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  if (_surah.hasSeparateBismillah)
                    Padding(
                      padding: const EdgeInsets.only(top: 20, bottom: 12),
                      child: Text(
                        _repo.bismillah,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'AmiriQuran',
                          fontSize: fontSize,
                          height: 2.0,
                          color: colors.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
            sliver: SliverToBoxAdapter(
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Text.rich(
                  TextSpan(children: _arabicSpans(colors)),
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.justify,
                  softWrap: true,
                  style: TextStyle(
                    fontFamily: 'AmiriQuran',
                    fontSize: fontSize,
                    height: 2.15,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ),
          ),
          if (settings.showTranslation) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(child: Divider(color: colors.outlineVariant)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        context.tr('الترجمة الإنجليزية — صحيح إنترناشونال', 'English translation — Saheeh International'),
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: colors.outlineVariant)),
                  ],
                ),
              ),
            ),
            FutureBuilder<List<String>>(
              future: _translationFuture,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        context.tr('تعذر تحميل الترجمة الإنجليزية.', 'Could not load the English translation.'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  );
                }
                final translations = snapshot.data!;
                return SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final ayah = _surah.ayahs[index];
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: colors.primaryContainer,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '${ayah.number}',
                                style: TextStyle(
                                  color: colors.onPrimaryContainer,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                translations[index],
                                textDirection: TextDirection.ltr,
                                textAlign: TextAlign.start,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  height: 1.55,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                    childCount: _surah.ayahCount,
                  ),
                );
              },
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 48)),
        ],
      ),
      bottomNavigationBar: audio.isActive && audio.surah == widget.surah
          ? SafeArea(
              top: false,
              child: Material(
                color: colors.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  child: Row(
                    children: [
                      Icon(Icons.graphic_eq, color: colors.onPrimaryContainer),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${context.tr('يتلو الآن', 'Now reciting')}: ${audio.ayah}',
                          style: TextStyle(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => showAyahDetails(context, widget.surah, audio.ayah),
                        child: Text(context.tr('تفاصيل الآية', 'Ayah details')),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : null,
    );
  }
}
