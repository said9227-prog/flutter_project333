import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../app/app_router.dart';
import '../../core/services/content_service.dart';
import '../../core/storage/app_database.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utilities/arabic_text.dart';
import '../../core/widgets/ui.dart';
import '../hadith/hadith_repository.dart';
import '../hadith/hadith_screens.dart';
import '../islamic_knowledge/knowledge_screens.dart';
import '../quran/data/quran_repository.dart';
import '../quran/presentation/quran_home_screen.dart';
import '../quran/presentation/surah_reader_screen.dart';

enum SearchType { quran, tafsir, hadith, adhkar, books, knowledge }

class SearchHit {
  const SearchHit(
    this.type,
    this.title,
    this.snippet,
    this.source, {
    this.payload,
  });
  final SearchType type;
  final String title;
  final String snippet;
  final String source;
  final Object? payload;
}

/// Searches every bundled/downloaded source and always returns the reference of
/// the match. Nothing is generated.
class UniversalSearchService {
  UniversalSearchService(this._quran, this._hadith, this._content);

  final QuranRepository _quran;
  final HadithRepository _hadith;
  final ContentService _content;

  Future<List<SearchHit>> search(
    String query,
    Set<SearchType> types, {
    int perType = 15,
  }) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final isAr = ArabicText.containsArabic(q);
    final nq = isAr ? ArabicText.normalize(q) : q.toLowerCase();
    bool match(String s) => isAr
        ? ArabicText.normalize(s).contains(nq)
        : s.toLowerCase().contains(nq);
    final out = <SearchHit>[];

    if (types.contains(SearchType.quran)) {
      await _quran.load();
      if (isAr) {
        for (final a in _quran.searchArabic(q, limit: perType)) {
          out.add(
            SearchHit(
              SearchType.quran,
              '${_quran.surah(a.surah).nameAr} ${a.surah}:${a.number}',
              _quran.displayText(a),
              'Quran (Tanzil Uthmani)',
              payload: [a.surah, a.number],
            ),
          );
        }
      } else {
        for (final h in await _quran.searchTranslation(q, limit: perType)) {
          out.add(
            SearchHit(
              SearchType.quran,
              '${_quran.surah(h.surah).nameEn} ${h.surah}:${h.ayah}',
              h.text,
              'Saheeh International',
              payload: [h.surah, h.ayah],
            ),
          );
        }
      }
    }
    if (types.contains(SearchType.tafsir) && isAr) {
      await _quran.load();
      for (final h in await _quran.searchTafsir(
        'muyassar',
        q,
        limit: perType,
      )) {
        out.add(
          SearchHit(
            SearchType.tafsir,
            '${_quran.surah(h.surah).nameAr} ${h.surah}:${h.ayah}',
            h.text,
            'التفسير الميسر',
            payload: [h.surah, h.ayah],
          ),
        );
      }
    }
    if (types.contains(SearchType.hadith)) {
      for (final h in (await _hadith.search(q, limit: perType))) {
        out.add(
          SearchHit(
            SearchType.hadith,
            '${HadithRepository.info(h.collection).en} #${h.number}',
            isAr ? h.arabic : h.english,
            'hadith-api',
            payload: h,
          ),
        );
      }
    }
    if (types.contains(SearchType.adhkar)) {
      final data = await _content.adhkar();
      var n = 0;
      for (final c in data['categories'] as List) {
        for (final it in (c as Map)['items'] as List) {
          final m = it as Map;
          final text =
              (m['q'] != null
                      ? _quran.refText(m['q'] as String)
                      : (m['ar'] ?? ''))
                  as String;
          if (n < perType &&
              (match(text) ||
                  match('${m['en']}') ||
                  match('${c['ar']} ${c['en']}'))) {
            out.add(
              SearchHit(
                SearchType.adhkar,
                '${c['ar']} · ${c['en']}',
                text,
                '${m['src']}',
                payload: c['id'],
              ),
            );
            n++;
          }
        }
      }
    }
    if (types.contains(SearchType.books)) {
      for (final b in (await _content.bookList())) {
        if (match(
          '${b['ar']} ${b['en']} ${b['author']} ${b['da']} ${b['de']}',
        )) {
          out.add(
            SearchHit(
              SearchType.books,
              '${b['ar']} · ${b['en']}',
              '${b['author']} (${b['died']})',
              'Library catalog',
              payload: b['id'],
            ),
          );
        }
      }
    }
    if (types.contains(SearchType.knowledge)) {
      for (final section in [
        'fiqh',
        'aqeedah',
        'seerah',
        'history',
        'prophets',
      ]) {
        for (final t in await _content.topics(section)) {
          if (match('${t['ar']} ${t['en']} ${t['body_ar']} ${t['body_en']}')) {
            out.add(
              SearchHit(
                SearchType.knowledge,
                '${t['ar']} · ${t['en']}',
                '${t['body_ar']}',
                section,
                payload: t,
              ),
            );
          }
        }
      }
    }
    return out;
  }
}

void openSearchHit(BuildContext context, SearchHit h) {
  switch (h.type) {
    case SearchType.quran || SearchType.tafsir:
      final p = h.payload as List;
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => SurahReaderScreen(
            surah: p[0] as int,
            startAyah: p[1] as int,
            showAyahDetailsOnOpen: true,
          ),
        ),
      );
    case SearchType.hadith:
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => HadithDetailScreen(item: h.payload as HadithItem),
        ),
      );
    case SearchType.adhkar:
      Navigator.pushNamed(context, Routes.adhkar);
    case SearchType.books:
      Navigator.pushNamed(context, Routes.library);
    case SearchType.knowledge:
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              TopicDetailScreen(topic: h.payload as Map<String, dynamic>),
        ),
      );
  }
}

String searchTypeLabel(BuildContext context, SearchType t) => switch (t) {
  SearchType.quran => context.tr('القرآن', 'Quran'),
  SearchType.tafsir => context.tr('التفسير', 'Tafsir'),
  SearchType.hadith => context.tr('الحديث', 'Hadith'),
  SearchType.adhkar => context.tr('الأذكار', 'Adhkar'),
  SearchType.books => context.tr('الكتب', 'Books'),
  SearchType.knowledge => context.tr('المعرفة', 'Knowledge'),
};

/// ALOUNI UNIVERSAL SEARCH.
class UniversalSearchScreen extends StatefulWidget {
  const UniversalSearchScreen({super.key});

  @override
  State<UniversalSearchScreen> createState() => _UniversalSearchScreenState();
}

class _UniversalSearchScreenState extends State<UniversalSearchScreen> {
  final _c = TextEditingController();
  final Set<SearchType> _types = {...SearchType.values};
  List<SearchHit> _hits = [];
  bool _busy = false;
  bool _searched = false;
  List<String> _recent = [];
  List<String> _saved = [];

  @override
  void initState() {
    super.initState();
    _loadLists();
  }

  Future<void> _loadLists() async {
    final rows = await context.read<AppDatabase>().rows(
      'saved_searches',
      orderBy: 'saved_at DESC',
    );
    if (!mounted) return;
    setState(() {
      _recent = context.read<PrefsStore>().getStringList(
        PrefKeys.recentSearches,
      );
      _saved = [for (final r in rows) r['query'] as String];
    });
  }

  Future<void> _run([String? q]) async {
    if (q != null) _c.text = q;
    final text = _c.text.trim();
    if (text.isEmpty) return;
    setState(() => _busy = true);
    final prefs = context.read<PrefsStore>();
    final searchService = context.read<UniversalSearchService>();
    final recent = [
      text,
      ...prefs.getStringList(PrefKeys.recentSearches).where((e) => e != text),
    ].take(10).toList();
    await prefs.setStringList(PrefKeys.recentSearches, recent);
    final hits = await searchService.search(text, _types);
    if (!mounted) return;
    setState(() {
      _hits = hits;
      _busy = false;
      _searched = true;
      _recent = recent;
    });
  }

  Future<void> _saveSearch() async {
    final t = _c.text.trim();
    if (t.isEmpty) return;
    await context.read<AppDatabase>().upsert('saved_searches', {
      'query': t,
      'saved_at': DateTime.now().millisecondsSinceEpoch,
    });
    _loadLists();
  }

  @override
  Widget build(BuildContext context) {
    final suggestions = context.isAr
        ? ['الصلاة', 'الصبر', 'الزكاة', 'الهجرة', 'التوحيد']
        : ['prayer', 'patience', 'zakat', 'migration', 'forgiveness'];
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('البحث الشامل', 'Universal search')),
        actions: [
          IconButton(
            icon: const Icon(Icons.star_border),
            tooltip: context.tr('حفظ البحث', 'Save search'),
            onPressed: _saveSearch,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: _c,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _run(),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: context.tr(
                  'ابحث في القرآن والحديث والأذكار والكتب...',
                  'Search Quran, hadith, adhkar, books...',
                ),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: _run,
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                for (final t in SearchType.values)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: FilterChip(
                      label: Text(searchTypeLabel(context, t)),
                      selected: _types.contains(t),
                      onSelected: (on) =>
                          setState(() => on ? _types.add(t) : _types.remove(t)),
                    ),
                  ),
              ],
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          Expanded(
            child: !_searched
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        context.tr('اقتراحات', 'Suggestions'),
                        style: context.text.titleSmall,
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final s in suggestions)
                            ActionChip(
                              label: Text(s),
                              onPressed: () => _run(s),
                            ),
                        ],
                      ),
                      if (_recent.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          context.tr('عمليات البحث الأخيرة', 'Recent searches'),
                          style: context.text.titleSmall,
                        ),
                        for (final r in _recent)
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.history),
                            title: Text(r),
                            onTap: () => _run(r),
                          ),
                      ],
                      if (_saved.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(
                          context.tr('عمليات البحث المحفوظة', 'Saved searches'),
                          style: context.text.titleSmall,
                        ),
                        for (final r in _saved)
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.star),
                            title: Text(r),
                            onTap: () => _run(r),
                          ),
                      ],
                      const SizedBox(height: 16),
                      Text(
                        '${context.tr('المصادر', 'Sources')}: ${AppConstants.appNameEn} Trust Center',
                        style: context.text.labelSmall,
                      ),
                    ],
                  )
                : _hits.isEmpty
                ? EmptyState(
                    icon: Icons.search_off,
                    message: context.tr(
                      'لا نتائج. جرّب كلمة أخرى أو فعّل مصادر أكثر.',
                      'No results. Try another word or enable more sources.',
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _hits.length,
                    itemBuilder: (context, i) {
                      final h = _hits[i];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(h.title, style: context.text.titleSmall),
                          subtitle: Text(
                            h.snippet,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Chip(
                            label: Text(searchTypeLabel(context, h.type)),
                            visualDensity: VisualDensity.compact,
                          ),
                          isThreeLine: true,
                          onTap: () => openSearchHit(context, h),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
