import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/app_localization.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/network/http_service.dart';
import '../../core/widgets/ui.dart';
import '../quran/data/quran_repository.dart';
import '../quran/presentation/quran_controller.dart';
import '../quran_audio/quran_audio_controller.dart';
import '../quran_tajweed/tajweed_text.dart';
import '../settings/settings_controller.dart';

class WordMeaning {
  const WordMeaning(this.arabic, this.translation, this.transliteration);
  final String arabic;
  final String translation;
  final String transliteration;
}

void showAyahDetails(BuildContext context, int surah, int ayah) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (ctx, scroll) =>
          AyahDetailsSheet(surah: surah, ayah: ayah, controller: scroll),
    ),
  );
}

/// Translation, tafsir, word-by-word meanings and tajweed for one ayah plus
/// quick actions (listen, repeat, bookmark, copy, share).
class AyahDetailsSheet extends StatefulWidget {
  const AyahDetailsSheet({
    super.key,
    required this.surah,
    required this.ayah,
    required this.controller,
  });

  final int surah;
  final int ayah;
  final ScrollController controller;

  @override
  State<AyahDetailsSheet> createState() => _AyahDetailsSheetState();
}

class _AyahDetailsSheetState extends State<AyahDetailsSheet> {
  String _tab = 'translation';
  List<WordMeaning>? _words;
  String? _tajweed;
  String? _error;
  bool _loading = false;

  Future<void> _loadOnline(String kind) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final http = context.read<HttpService>();
    final key = '${widget.surah}:${widget.ayah}';
    try {
      if (kind == 'words') {
        final r = await http.getJson(
          '${AppConstants.quranComApi}/verses/by_key/$key?words=true&word_fields=text_uthmani&language=en',
          cacheKey: 'words_${widget.surah}_${widget.ayah}',
        );
        final words = ((r.data as Map)['verse'] as Map)['words'] as List;
        _words = [
          for (final w in words)
            if ((w as Map)['char_type_name'] == 'word')
              WordMeaning(
                (w['text_uthmani'] ?? w['text'] ?? '').toString(),
                ((w['translation'] as Map?)?['text'] ?? '').toString(),
                ((w['transliteration'] as Map?)?['text'] ?? '').toString(),
              ),
        ];
      } else {
        final r = await http.getJson(
          '${AppConstants.quranComApi}/verses/by_key/$key?fields=text_uthmani_tajweed',
          cacheKey: 'tajweed_${widget.surah}_${widget.ayah}',
        );
        _tajweed =
            ((r.data as Map)['verse'] as Map)['text_uthmani_tajweed']
                as String?;
      }
    } on Failure catch (e) {
      _error = e.message;
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  void _select(String tab) {
    setState(() => _tab = tab);
    if (tab == 'words' && _words == null) _loadOnline('words');
    if (tab == 'tajweed' && _tajweed == null) _loadOnline('tajweed');
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<QuranRepository>();
    final quran = context.watch<QuranController>();
    final settings = context.watch<SettingsController>();
    final audio = context.read<QuranAudioController>();
    final a = repo.ayah(widget.surah, widget.ayah);
    final surah = repo.surah(widget.surah);
    final arabic = repo.displayText(a);

    return ListView(
      controller: widget.controller,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        Text(
          '${surah.nameAr} · ${context.tr('الآية', 'Ayah')} ${a.number}',
          textAlign: TextAlign.center,
          style: context.text.titleMedium,
        ),
        Text(
          '${context.tr('الجزء', 'Juz')} ${a.juz} · ${context.tr('الحزب', 'Hizb')} ${a.hizb} · ${context.tr('الصفحة', 'Page')} ${a.page}',
          textAlign: TextAlign.center,
          style: context.text.bodySmall,
        ),
        const SizedBox(height: 12),
        Text(
          arabic,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: 'AmiriQuran',
            fontSize: settings.quranFontSize,
            height: 2,
          ),
        ),
        if (a.sajda)
          Center(
            child: Chip(
              label: Text(
                context.tr(
                  'موضع سجدة تلاوة',
                  'Prostration of recitation (sajdah)',
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(Icons.play_arrow, size: 18),
              label: Text(context.tr('استماع', 'Listen')),
              onPressed: () {
                audio.playSurah(a.surah, startAyah: a.number);
                Navigator.pop(context);
              },
            ),
            ActionChip(
              avatar: const Icon(Icons.repeat_one, size: 18),
              label: Text(context.tr('تكرار الآية', 'Repeat ayah')),
              onPressed: () async {
                await audio.setRepeat(QuranRepeatMode.ayah, count: 0);
                await audio.playAyah(a.surah, a.number, repeat: true);
                if (context.mounted) Navigator.pop(context);
              },
            ),
            ActionChip(
              avatar: Icon(
                quran.isBookmarked(a.surah, a.number)
                    ? Icons.bookmark
                    : Icons.bookmark_border,
                size: 18,
              ),
              label: Text(context.tr('إشارة', 'Bookmark')),
              onPressed: () => quran.toggleBookmark(a.surah, a.number),
            ),
            ActionChip(
              avatar: const Icon(Icons.copy, size: 18),
              label: Text(context.tr('نسخ', 'Copy')),
              onPressed: () {
                Clipboard.setData(
                  ClipboardData(text: '$arabic\n[${surah.nameAr} ${a.number}]'),
                );
                context.toast(context.tr('تم النسخ', 'Copied'));
              },
            ),
            ActionChip(
              avatar: const Icon(Icons.share, size: 18),
              label: Text(context.tr('مشاركة', 'Share')),
              onPressed: () => SharePlus.instance.share(
                ShareParams(
                  text:
                      '$arabic\n[${surah.nameAr} ${a.number}] - ALOUNI ISLAMIC',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: 'translation',
              label: Text(context.tr('ترجمة', 'Translation')),
            ),
            ButtonSegment(
              value: 'tafsir',
              label: Text(context.tr('تفسير', 'Tafsir')),
            ),
            ButtonSegment(
              value: 'words',
              label: Text(context.tr('كلمات', 'Words')),
            ),
            ButtonSegment(
              value: 'tajweed',
              label: Text(context.tr('تجويد', 'Tajweed')),
            ),
          ],
          selected: {_tab},
          onSelectionChanged: (s) => _select(s.first),
        ),
        const SizedBox(height: 12),
        if (_tab == 'translation')
          FutureBuilder<List<String>>(
            future: repo.translation(a.surah),
            builder: (c, snap) => snap.hasData
                ? _sourceBlock(
                    context,
                    snap.data![a.number - 1],
                    'Saheeh International (Tanzil / alquran.cloud)',
                    ltr: true,
                  )
                : const Center(child: CircularProgressIndicator()),
          ),
        if (_tab == 'tafsir') ...[
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(context.tr('الميسر', 'Al-Muyassar')),
                selected: settings.tafsirEdition == 'muyassar',
                onSelected: (_) => settings.setTafsirEdition('muyassar'),
              ),
              ChoiceChip(
                label: Text(context.tr('الجلالين', 'Al-Jalalayn')),
                selected: settings.tafsirEdition == 'jalalayn',
                onSelected: (_) => settings.setTafsirEdition('jalalayn'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FutureBuilder<List<String>>(
            future: repo.tafsir(settings.tafsirEdition, a.surah),
            builder: (c, snap) => snap.hasData
                ? _sourceBlock(
                    context,
                    snap.data![a.number - 1],
                    settings.tafsirEdition == 'muyassar'
                        ? 'التفسير الميسر - مجمع الملك فهد (alquran.cloud)'
                        : 'تفسير الجلالين - المحلي والسيوطي (alquran.cloud)',
                  )
                : const Center(child: CircularProgressIndicator()),
          ),
          const SizedBox(height: 8),
          NoticeBanner(
            context.tr(
              'التفسير نص منسوب لمصدره وليس رأياً شخصياً من التطبيق. للمسائل الدقيقة راجع أهل العلم.',
              'Tafsir is quoted from its source, not an opinion of the app. For complex matters consult qualified scholars.',
            ),
          ),
        ],
        if (_tab == 'words') ...[
          if (_loading) const Center(child: CircularProgressIndicator()),
          if (_error != null)
            NoticeBanner(
              context.tr(
                'معاني الكلمات تحتاج إنترنت (Quran.com): $_error',
                'Word meanings need internet (Quran.com): $_error',
              ),
              kind: NoticeKind.warning,
            ),
          if (_words != null)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              textDirection: TextDirection.rtl,
              children: [
                for (final w in _words!)
                  Container(
                    width: 104,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: context.cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Text(
                          w.arabic,
                          style: const TextStyle(
                            fontFamily: 'AmiriQuran',
                            fontSize: 24,
                          ),
                          textDirection: TextDirection.rtl,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          w.transliteration,
                          style: context.text.labelSmall,
                          textAlign: TextAlign.center,
                        ),
                        Text(
                          w.translation,
                          style: context.text.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
        if (_tab == 'tajweed') ...[
          if (_loading) const Center(child: CircularProgressIndicator()),
          if (_error != null)
            NoticeBanner(
              context.tr(
                'التجويد يحتاج إنترنت (Quran.com): $_error',
                'Tajweed colouring needs internet (Quran.com): $_error',
              ),
              kind: NoticeKind.warning,
            ),
          if (_tajweed != null)
            TajweedText(markup: _tajweed!, fontSize: settings.quranFontSize),
        ],
      ],
    );
  }

  Widget _sourceBlock(
    BuildContext context,
    String text,
    String source, {
    bool ltr = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Directionality(
          textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
          child: Text(
            text,
            style: context.text.bodyLarge?.copyWith(height: 1.8),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${context.tr('المصدر', 'Source')}: $source',
          style: context.text.labelSmall,
        ),
      ],
    );
  }
}
