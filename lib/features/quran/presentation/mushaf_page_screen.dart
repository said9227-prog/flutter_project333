import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/app_localization.dart';
import '../../../core/utilities/arabic_text.dart';
import '../../quran_audio/quran_audio_controller.dart';
import '../../quran_tafsir/ayah_details_sheet.dart';
import '../../settings/settings_controller.dart';
import '../data/quran_repository.dart';
import 'quran_controller.dart';

/// Page-by-page reading (604 pages, same pagination as the Madinah mushaf
/// metadata of the data source). Swipe to turn pages; tap an ayah for details.
class MushafPageScreen extends StatefulWidget {
  const MushafPageScreen({super.key, this.initialPage = 1});

  final int initialPage;

  @override
  State<MushafPageScreen> createState() => _MushafPageScreenState();
}

class _MushafPageScreenState extends State<MushafPageScreen> {
  late final PageController _pages = PageController(
    initialPage: widget.initialPage - 1,
  );
  late int _current = widget.initialPage;
  final Map<int, Future<List<String>>> _translationCache = {};

  Future<List<String>> _translationFor(int surah) =>
      _translationCache.putIfAbsent(
        surah,
        () => context.read<QuranRepository>().translation(surah),
      );

  @override
  void dispose() {
    final repo = context.read<QuranRepository>();
    final first = repo.pageAyahs(_current).firstOrNull;
    if (first != null) {
      context.read<QuranController>().markRead(first.surah, first.number);
    }
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<QuranRepository>();
    final settings = context.watch<SettingsController>();
    final audio = context.watch<QuranAudioController>();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${context.tr('صفحة', 'Page')} $_current / ${QuranRepository.pageCount}',
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.format_size),
            onPressed: () => settings.setQuranFontSize(
              settings.quranFontSize >= 40 ? 24 : settings.quranFontSize + 4,
            ),
          ),
        ],
      ),
      body: PageView.builder(
        controller: _pages,
        itemCount: QuranRepository.pageCount,
        onPageChanged: (i) => setState(() => _current = i + 1),
        itemBuilder: (context, index) {
          final ayahs = repo.pageAyahs(index + 1);
          if (ayahs.isEmpty) return const SizedBox.shrink();
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
            child: Column(
              children: [
                Text(
                  '${context.tr('مصحف المدينة · رواية حفص', 'Madinah Mushaf · Hafs')}  •  ${context.tr('الجزء', 'Juz')} ${ayahs.first.juz}',
                  style: context.text.labelMedium,
                ),
                const SizedBox(height: 8),
                for (final a in ayahs) ...[
                  if (a.number == 1)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: context.cs.primaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              repo.surah(a.surah).nameAr,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: 'AmiriQuran',
                                fontSize: 24,
                              ),
                            ),
                          ),
                          if (repo.surah(a.surah).hasSeparateBismillah)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                repo.bismillah,
                                textDirection: TextDirection.rtl,
                                style: TextStyle(
                                  fontFamily: 'AmiriQuran',
                                  fontSize: settings.quranFontSize,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  InkWell(
                    onTap: () => showAyahDetails(context, a.surah, a.number),
                    child: Container(
                      width: double.infinity,
                      color:
                          audio.isActive &&
                              audio.surah == a.surah &&
                              audio.ayah == a.number
                          ? context.cs.primaryContainer
                          : null,
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: repo.displayText(a)),
                            TextSpan(
                              text:
                                  ' \uFD3F${ArabicText.toArabicDigits('${a.number}')}\uFD3E ',
                              style: TextStyle(color: context.cs.tertiary),
                            ),
                          ],
                        ),
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.justify,
                        style: TextStyle(
                          fontFamily: 'AmiriQuran',
                          fontSize: settings.quranFontSize,
                          height: 2.1,
                        ),
                      ),
                    ),
                  ),
                  if (settings.showTranslation)
                    FutureBuilder<List<String>>(
                      future: _translationFor(a.surah),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData ||
                            a.number > snapshot.data!.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(8, 2, 8, 12),
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              snapshot.data![a.number - 1],
                              textAlign: TextAlign.start,
                              style: context.text.bodyMedium?.copyWith(
                                color: context.cs.onSurfaceVariant,
                                height: 1.6,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
