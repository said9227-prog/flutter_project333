import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/app_localization.dart';
import '../../../app/app_router.dart';
import '../../../core/widgets/ui.dart';
import '../data/quran_repository.dart';
import 'mushaf_page_screen.dart';
import 'quran_controller.dart';
import 'quran_search_screen.dart';
import 'surah_reader_screen.dart';

/// Quran hub: surahs, juz, hizb, pages and saved items.
class QuranHomeScreen extends StatelessWidget {
  const QuranHomeScreen({super.key});

  /// Opens the authentic page-based Madinah Mushaf at the selected ayah.
  /// The default Quran reading flow never places translation under Quran text.
  static void openSurah(BuildContext context, int surah, [int? ayah]) {
    final repo = context.read<QuranRepository>();
    final safeAyah = (ayah ?? 1)
        .clamp(1, repo.surah(surah).ayahCount)
        .toInt();
    final page = repo.ayah(surah, safeAyah).page;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => MushafPageScreen(initialPage: page),
      ),
    );
  }

  /// Keeps the verse-by-verse text and translation reader available separately.
  static void openSurahText(BuildContext context, int surah, [int? ayah]) =>
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => SurahReaderScreen(surah: surah, startAyah: ayah),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final quran = context.watch<QuranController>();
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('القرآن الكريم', 'The Quran')),
          actions: [
            IconButton(
              tooltip: context.tr('بحث', 'Search'),
              icon: const Icon(Icons.search),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const QuranSearchScreen(),
                ),
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'open_surah') {
                  QuranHomeScreen.openSurahText(
                    context,
                    quran.lastSurah ?? 1,
                    quran.lastAyah,
                  );
                } else if (v == 'open_mushaf') {
                  final last = quran.lastSurah;
                  final page = last == null
                      ? 1
                      : quran.repository.ayah(
                          last,
                          (quran.lastAyah ?? 1).clamp(
                            1,
                            quran.repository.surah(last).ayahCount,
                          ).toInt(),
                        ).page;
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => MushafPageScreen(initialPage: page),
                    ),
                  );
                } else {
                  Navigator.pushNamed(context, v);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'open_mushaf',
                  child: Text(context.tr(
                    'المصحف العثماني · حفص · 604 صفحة',
                    'Uthmani Mushaf · Hafs · 604 pages',
                  )),
                ),
                PopupMenuItem(
                  value: 'open_surah',
                  child: Text(context.tr(
                    'القراءة النصية والترجمة',
                    'Text reading and translation',
                  )),
                ),
                PopupMenuItem(
                  value: Routes.quranPlayer,
                  child: Text(context.tr('مشغّل التلاوة', 'Audio player')),
                ),
                PopupMenuItem(
                  value: Routes.memorization,
                  child: Text(context.tr('الحفظ', 'Memorization')),
                ),
                PopupMenuItem(
                  value: Routes.tajweed,
                  child: Text(context.tr('التجويد', 'Tajweed')),
                ),
              ],
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: context.tr('السور', 'Surahs')),
              Tab(text: context.tr('الأجزاء', 'Juz')),
              Tab(text: context.tr('الأحزاب', 'Hizb')),
              Tab(text: context.tr('الصفحات', 'Pages')),
              Tab(text: context.tr('المحفوظات', 'Saved')),
            ],
          ),
        ),
        body: !quran.repository.isLoaded
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _SurahList(quran: quran),
                  const _JuzList(),
                  const _HizbList(),
                  const _PageGrid(),
                  _SavedTab(quran: quran),
                ],
              ),
      ),
    );
  }
}

class _SurahList extends StatefulWidget {
  const _SurahList({required this.quran});
  final QuranController quran;

  @override
  State<_SurahList> createState() => _SurahListState();
}

class _SurahListState extends State<_SurahList> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final repo = widget.quran.repository;
    final last = widget.quran.lastSurah;
    final filtered = repo.surahs.where((s) {
      if (_q.isEmpty) return true;
      final q = _q.toLowerCase();
      return s.nameEn.toLowerCase().contains(q) ||
          s.nameAr.contains(_q) ||
          '${s.number}' == _q;
    }).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
      children: [
        if (last != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: HeroPanel(
              child: InkWell(
                onTap: () => QuranHomeScreen.openSurah(
                  context,
                  last,
                  widget.quran.lastAyah,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.menu_book, color: Colors.white),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('متابعة القراءة', 'Continue reading'),
                            style: const TextStyle(color: Colors.white70),
                          ),
                          Text(
                            '${repo.surah(last).nameAr} · ${context.tr('الآية', 'ayah')} ${widget.quran.lastAyah ?? 1}',
                            style: context.text.titleMedium?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: Colors.white),
                  ],
                ),
              ),
            ),
          ),
        TextField(
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.filter_list),
            hintText: context.tr('تصفية السور', 'Filter surahs'),
          ),
          onChanged: (v) => setState(() => _q = v.trim()),
        ),
        const SizedBox(height: 8),
        for (final s in filtered)
          ListTile(
            leading: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.cs.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Text('${s.number}', style: context.text.labelLarge),
            ),
            title: Text(
              s.nameAr,
              style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 22),
            ),
            subtitle: Text(
              '${s.nameEn} · ${s.translation} · ${s.ayahCount} ${context.tr('آية', 'ayahs')}',
            ),
            trailing: Text(
              s.isMeccan
                  ? context.tr('مكية', 'Meccan')
                  : context.tr('مدنية', 'Medinan'),
              style: context.text.labelSmall,
            ),
            onTap: () => QuranHomeScreen.openSurah(context, s.number),
          ),
      ],
    );
  }
}

class _JuzList extends StatelessWidget {
  const _JuzList();

  @override
  Widget build(BuildContext context) {
    final repo = context.read<QuranRepository>();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
      itemCount: 30,
      itemBuilder: (context, i) {
        final a = repo.firstAyahOfJuz(i + 1);
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: context.cs.primaryContainer,
            child: Text('${i + 1}'),
          ),
          title: Text('${context.tr('الجزء', 'Juz')} ${i + 1}'),
          subtitle: Text(
            '${repo.surah(a.surah).nameAr} · ${a.number} · ${context.tr('صفحة', 'p.')} ${a.page}',
          ),
          onTap: () => QuranHomeScreen.openSurah(context, a.surah, a.number),
        );
      },
    );
  }
}

class _HizbList extends StatelessWidget {
  const _HizbList();

  @override
  Widget build(BuildContext context) {
    final repo = context.read<QuranRepository>();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
      itemCount: 60,
      itemBuilder: (context, i) {
        final a = repo.firstAyahOfHizb(i + 1);
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: context.cs.primaryContainer,
            child: Text('${i + 1}'),
          ),
          title: Text('${context.tr('الحزب', 'Hizb')} ${i + 1}'),
          subtitle: Text(
            '${repo.surah(a.surah).nameAr} · ${a.number} · ${context.tr('الجزء', 'Juz')} ${a.juz}',
          ),
          onTap: () => QuranHomeScreen.openSurah(context, a.surah, a.number),
        );
      },
    );
  }
}

class _PageGrid extends StatelessWidget {
  const _PageGrid();

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 64,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: QuranRepository.pageCount,
      itemBuilder: (context, i) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => MushafPageScreen(initialPage: i + 1),
          ),
        ),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: context.cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text('${i + 1}'),
        ),
      ),
    );
  }
}

class _SavedTab extends StatelessWidget {
  const _SavedTab({required this.quran});
  final QuranController quran;

  @override
  Widget build(BuildContext context) {
    final repo = quran.repository;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
      children: [
        SectionHeader(context.tr('الإشارات المرجعية', 'Bookmarks')),
        if (quran.bookmarks.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              context.tr(
                'اضغط على أيقونة الإشارة بجانب أي آية.',
                'Tap the bookmark icon next to any ayah.',
              ),
            ),
          ),
        for (final b in quran.bookmarks)
          ListTile(
            leading: const Icon(Icons.bookmark),
            title: Text('${repo.surah(b.surah).nameAr} - ${b.ayah}'),
            subtitle: Text(
              repo.displayText(repo.ayah(b.surah, b.ayah)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.rtl,
            ),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () => quran.toggleBookmark(b.surah, b.ayah),
            ),
            onTap: () => QuranHomeScreen.openSurah(context, b.surah, b.ayah),
          ),
        SectionHeader(
          context.tr('سجل القراءة', 'Reading history'),
          actionLabel: quran.history.isEmpty
              ? null
              : context.tr('مسح', 'Clear'),
          onAction: quran.clearHistory,
        ),
        if (quran.history.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(context.tr('لا يوجد سجل بعد.', 'No history yet.')),
          ),
        for (final h in quran.history)
          ListTile(
            leading: const Icon(Icons.history),
            title: Text('${repo.surah(h.surah).nameAr} - ${h.ayah}'),
            subtitle: Text(h.time.toString().substring(0, 16)),
            onTap: () => QuranHomeScreen.openSurah(context, h.surah, h.ayah),
          ),
      ],
    );
  }
}
