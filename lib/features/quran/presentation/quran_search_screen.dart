import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/app_localization.dart';
import '../../../core/utilities/arabic_text.dart';
import '../../../core/widgets/ui.dart';
import '../data/quran_repository.dart';
import '../domain/quran_models.dart';
import 'mushaf_page_screen.dart';
import 'surah_reader_screen.dart';

/// Search the Quran text (Arabic, diacritics ignored), the English
/// translation, or the bundled tafsir.
class QuranSearchScreen extends StatefulWidget {
  const QuranSearchScreen({super.key});

  @override
  State<QuranSearchScreen> createState() => _QuranSearchScreenState();
}

class _QuranSearchScreenState extends State<QuranSearchScreen> {
  final _controller = TextEditingController();
  String _scope = 'quran';
  List<TextHit> _hits = [];
  bool _busy = false;
  bool _searched = false;

  Future<void> _search() async {
    final repo = context.read<QuranRepository>();
    final q = _controller.text.trim();
    if (q.isEmpty) return;
    setState(() => _busy = true);
    List<TextHit> hits;
    if (_scope == 'quran') {
      if (ArabicText.containsArabic(q)) {
        hits = [
          for (final a in repo.searchArabic(q))
            TextHit(a.surah, a.number, repo.displayText(a)),
        ];
      } else {
        hits = await repo.searchTranslation(q);
      }
    } else {
      hits = await repo.searchTafsir(_scope, q);
    }
    if (!mounted) return;
    setState(() {
      _hits = hits;
      _busy = false;
      _searched = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<QuranRepository>();
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('بحث في القرآن', 'Search the Quran')),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: _controller,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _search(),
                  decoration: InputDecoration(
                    hintText: context.tr(
                      'كلمة أو عبارة (عربي أو English)',
                      'Word or phrase (Arabic or English)',
                    ),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.arrow_forward),
                      onPressed: _search,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: 'quran',
                      label: Text(context.tr('الآيات', 'Ayahs')),
                    ),
                    ButtonSegment(
                      value: 'muyassar',
                      label: Text(context.tr('الميسر', 'Muyassar')),
                    ),
                    ButtonSegment(
                      value: 'jalalayn',
                      label: Text(context.tr('الجلالين', 'Jalalayn')),
                    ),
                  ],
                  selected: {_scope},
                  onSelectionChanged: (s) => setState(() => _scope = s.first),
                ),
              ],
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          Expanded(
            child: _hits.isEmpty
                ? EmptyState(
                    icon: Icons.manage_search,
                    message: _searched
                        ? context.tr('لا توجد نتائج.', 'No results.')
                        : context.tr(
                            'ابحث في النص العثماني بدون الحاجة إلى التشكيل.',
                            'Search the Uthmani text without needing diacritics.',
                          ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _hits.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final h = _hits[i];
                      final arabic =
                          _scope != 'quran' ||
                          ArabicText.containsArabic(h.text);
                      return ListTile(
                        title: Text(
                          h.text,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          textDirection: arabic
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                          style: arabic && _scope == 'quran'
                              ? const TextStyle(
                                  fontFamily: 'AmiriQuran',
                                  fontSize: 20,
                                  height: 1.9,
                                )
                              : null,
                        ),
                        subtitle: Text(
                          '${repo.surah(h.surah).nameAr} (${h.surah}:${h.ayah})',
                        ),
                        onTap: () {
                          if (_scope == 'quran') {
                            final page = repo.ayah(h.surah, h.ayah).page;
                            Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => MushafPageScreen(
                                  initialPage: page,
                                ),
                              ),
                            );
                          } else {
                            Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => SurahReaderScreen(
                                  surah: h.surah,
                                  startAyah: h.ayah,
                                  showAyahDetailsOnOpen: true,
                                ),
                              ),
                            );
                          }
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
