import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/app_localization.dart';
import '../../core/errors/failures.dart';
import '../../core/storage/app_database.dart';
import '../../core/widgets/ui.dart';
import '../hadith_search/hadith_search_screen.dart';
import 'hadith_repository.dart';

/// Hadith home: collections, bookmarks and search.
class HadithHomeScreen extends StatelessWidget {
  const HadithHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('الحديث الشريف', 'Hadith')),
          actions: [
            IconButton(
              icon: const Icon(Icons.search),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const HadithSearchScreen(),
                ),
              ),
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: context.tr('المجموعات', 'Collections')),
              Tab(text: context.tr('المحفوظات', 'Saved')),
            ],
          ),
        ),
        body: const TabBarView(children: [_Collections(), _SavedHadith()]),
      ),
    );
  }
}

class _Collections extends StatelessWidget {
  const _Collections();

  @override
  Widget build(BuildContext context) {
    final repo = context.read<HadithRepository>();
    return PageList(
      children: [
        NoticeBanner(
          context.tr(
            'النصوص من مجموعات الحديث المنشورة (Hadith API). لا يضيف التطبيق أي حديث ولا يعطي درجة إلا إذا وردت في المصدر. الأربعون النووية مضمَّنة للقراءة بلا إنترنت، والباقي يُقرأ عبر الإنترنت مع إمكانية التنزيل.',
            'Texts come from published hadith collections (Hadith API). The app never adds a hadith and shows a grade only when the source provides one. The Forty Hadith are bundled for offline reading; other collections stream online with optional download.',
          ),
        ),
        const SizedBox(height: 12),
        for (final c in HadithRepository.collections)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => c.bundled
                      ? const HadithListScreen(
                          collection: 'nawawi',
                          section: 1,
                          sectionTitle: 'الأربعون النووية',
                        )
                      : HadithSectionsScreen(collection: c),
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: context.cs.primaryContainer,
                    child: Icon(Icons.menu_book, color: context.cs.primary),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(c.ar, c.en),
                          style: context.text.titleMedium,
                        ),
                        FutureBuilder<bool>(
                          future: repo.isDownloaded(c.key),
                          builder: (_, s) => Text(
                            c.bundled
                                ? context.tr(
                                    'مضمَّن - بلا إنترنت',
                                    'Bundled - offline',
                                  )
                                : (s.data == true
                                      ? context.tr(
                                          'منزَّل - بلا إنترنت',
                                          'Downloaded - offline',
                                        )
                                      : context.tr('عبر الإنترنت', 'Online')),
                            style: context.text.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class HadithSectionsScreen extends StatefulWidget {
  const HadithSectionsScreen({super.key, required this.collection});
  final HadithCollectionInfo collection;

  @override
  State<HadithSectionsScreen> createState() => _HadithSectionsScreenState();
}

class _HadithSectionsScreenState extends State<HadithSectionsScreen> {
  double? _progress;
  bool _downloaded = false;
  late final Future<List<Map<String, dynamic>>> _sections = context
      .read<HadithRepository>()
      .sections(widget.collection.key);

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final d = await context.read<HadithRepository>().isDownloaded(
      widget.collection.key,
    );
    if (mounted) setState(() => _downloaded = d);
  }

  Future<void> _download() async {
    final repo = context.read<HadithRepository>();
    setState(() => _progress = 0);
    try {
      await repo.downloadCollection(
        widget.collection.key,
        onProgress: (p) => setState(() => _progress = p),
      );
    } on Failure catch (e) {
      if (mounted) {
        context.toast(
          context.tr(
            'فشل التنزيل: ${e.message}',
            'Download failed: ${e.message}',
          ),
        );
      }
    }
    if (mounted) setState(() => _progress = null);
    _check();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.collection;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr(c.ar, c.en))),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _sections,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final secs = snap.data!;
          return PageList(
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('القراءة بلا إنترنت', 'Offline reading'),
                      style: context.text.titleSmall,
                    ),
                    const SizedBox(height: 6),
                    if (_progress != null)
                      LinearProgressIndicator(value: _progress)
                    else if (_downloaded)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.delete_outline),
                        label: Text(
                          context.tr(
                            'حذف النسخة المنزّلة',
                            'Delete downloaded copy',
                          ),
                        ),
                        onPressed: () async {
                          await context
                              .read<HadithRepository>()
                              .deleteCollection(c.key);
                          _check();
                        },
                      )
                    else
                      FilledButton.tonalIcon(
                        icon: const Icon(Icons.download),
                        label: Text(
                          context.tr(
                            'تنزيل المجموعة (عدة ميغابايت)',
                            'Download collection (several MB)',
                          ),
                        ),
                        onPressed: _download,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              for (final s in secs)
                ListTile(
                  title: Text(
                    context.isAr && (s['ar'] as String).isNotEmpty
                        ? s['ar'] as String
                        : s['en'] as String,
                  ),
                  subtitle: Text(
                    '${context.tr('الأحاديث', 'Hadith')} ${s['first']} - ${s['last']}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => HadithListScreen(
                        collection: c.key,
                        section: s['n'] as int,
                        sectionTitle:
                            context.isAr && (s['ar'] as String).isNotEmpty
                            ? s['ar'] as String
                            : s['en'] as String,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class HadithListScreen extends StatelessWidget {
  const HadithListScreen({
    super.key,
    required this.collection,
    required this.section,
    required this.sectionTitle,
  });
  final String collection;
  final int section;
  final String sectionTitle;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(sectionTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: FutureBuilder<List<HadithItem>>(
        future: context.read<HadithRepository>().section(collection, section),
        builder: (context, snap) {
          if (snap.hasError) {
            return EmptyState(
              icon: Icons.cloud_off,
              message: context.tr(
                'تعذر تحميل هذا القسم. تحقق من الإنترنت أو نزّل المجموعة للقراءة بلا اتصال.',
                'Could not load this section. Check your connection or download the collection for offline reading.',
              ),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snap.data!;
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            itemCount: items.length,
            separatorBuilder: (_, _) => const Divider(height: 24),
            itemBuilder: (context, i) => _HadithPreview(item: items[i]),
          );
        },
      ),
    );
  }
}

class _HadithPreview extends StatelessWidget {
  const _HadithPreview({required this.item});
  final HadithItem item;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => HadithDetailScreen(item: item)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${HadithRepository.info(item.collection).en} #${item.number}',
            style: context.text.labelMedium?.copyWith(
              color: context.cs.primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            item.arabic,
            maxLines: 5,
            overflow: TextOverflow.ellipsis,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              fontFamily: 'AmiriQuran',
              fontSize: 20,
              height: 1.9,
            ),
          ),
          if (item.english.isNotEmpty) ...[
            const SizedBox(height: 6),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                item.english,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: context.text.bodySmall,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Full hadith: text, narrator (if stated), source reference, grade (if the
/// dataset has one), bookmark/note/share.
class HadithDetailScreen extends StatefulWidget {
  const HadithDetailScreen({super.key, required this.item});
  final HadithItem item;

  @override
  State<HadithDetailScreen> createState() => _HadithDetailScreenState();
}

class _HadithDetailScreenState extends State<HadithDetailScreen> {
  Map<String, Object?>? _bookmark;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await context.read<AppDatabase>().rows(
      'bookmarks',
      where: 'kind = ? AND ref = ?',
      args: ['hadith', widget.item.key],
    );
    if (mounted) setState(() => _bookmark = rows.firstOrNull);
  }

  Future<void> _toggle() async {
    final db = context.read<AppDatabase>();
    if (_bookmark != null) {
      await db.remove(
        'bookmarks',
        where: 'kind = ? AND ref = ?',
        args: ['hadith', widget.item.key],
      );
    } else {
      await db.upsert('bookmarks', {
        'kind': 'hadith',
        'ref': widget.item.key,
        'title':
            '${HadithRepository.info(widget.item.collection).en} #${widget.item.number}',
        'note': widget.item.arabic,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
    }
    _load();
  }

  Future<void> _note() async {
    final t = await promptText(
      context,
      title: context.tr('ملاحظتي', 'My note'),
      maxLines: 4,
    );
    if (t == null || !mounted) return;
    await context.read<AppDatabase>().upsert('bookmarks', {
      'kind': 'hadith_note',
      'ref': widget.item.key,
      'title':
          '${HadithRepository.info(widget.item.collection).en} #${widget.item.number}',
      'note': t,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    if (mounted) context.toast(context.tr('تم حفظ الملاحظة', 'Note saved'));
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.item;
    final c = HadithRepository.info(h.collection);
    final share =
        '${h.arabic}\n\n${h.english}\n\n[${c.en} #${h.number}] - ALOUNI ISLAMIC';
    return Scaffold(
      appBar: AppBar(
        title: Text('${context.tr(c.ar, c.en)} · ${h.number}'),
        actions: [
          IconButton(
            icon: Icon(
              _bookmark != null ? Icons.bookmark : Icons.bookmark_border,
            ),
            onPressed: _toggle,
          ),
          IconButton(
            icon: const Icon(Icons.note_add_outlined),
            onPressed: _note,
          ),
          IconButton(
            icon: const Icon(Icons.copy),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: share));
              context.toast(context.tr('تم النسخ', 'Copied'));
            },
          ),
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () => SharePlus.instance.share(ShareParams(text: share)),
          ),
        ],
      ),
      body: PageList(
        children: [
          AppCard(
            child: SelectableText(
              h.arabic,
              textDirection: TextDirection.rtl,
              style: const TextStyle(
                fontFamily: 'AmiriQuran',
                fontSize: 24,
                height: 2,
              ),
            ),
          ),
          if (h.english.isNotEmpty) ...[
            const SizedBox(height: 12),
            AppCard(
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: SelectableText(
                  h.english,
                  style: context.text.bodyLarge?.copyWith(height: 1.7),
                ),
              ),
            ),
          ],
          SectionHeader(context.tr('التوثيق', 'Reference')),
          AppCard(
            child: Column(
              children: [
                InfoRow(context.tr('الكتاب', 'Book'), '${c.ar} - ${c.en}'),
                InfoRow(
                  context.tr('رقم الحديث', 'Hadith number'),
                  '${h.number}',
                ),
                if (h.section != null && h.collection != 'nawawi')
                  InfoRow(
                    context.tr('رقم الباب', 'Chapter no.'),
                    '${h.section}',
                  ),
                InfoRow(
                  context.tr('الراوي', 'Narrator'),
                  h.narrator ??
                      context.tr(
                        'مذكور في متن الحديث',
                        'Stated within the text',
                      ),
                ),
                InfoRow(
                  context.tr('الدرجة', 'Grading'),
                  h.grades.isEmpty
                      ? context.tr(
                          'لا توفّر المصدر درجة لهذا الحديث. لا يضيف التطبيق درجات من عنده.',
                          'The source provides no grading for this hadith. The app never adds gradings itself.',
                        )
                      : h.grades
                            .map((g) => '${g.grade} (${g.scholar})')
                            .join('\n'),
                ),
                InfoRow(
                  context.tr('المصدر', 'Data source'),
                  'hadith-api (fawazahmed0)',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          NoticeBanner(
            context.tr(
              'الشرح التفصيلي والحكم الفقهي يؤخذان من شروح أهل العلم المعتمدة.',
              'Detailed explanation and legal rulings should be taken from recognised scholarly commentaries.',
            ),
          ),
        ],
      ),
    );
  }
}

class _SavedHadith extends StatelessWidget {
  const _SavedHadith();

  @override
  Widget build(BuildContext context) {
    final db = context.read<AppDatabase>();
    return FutureBuilder<List<Map<String, Object?>>>(
      future: db.raw.query(
        'bookmarks',
        where: "kind IN ('hadith','hadith_note')",
        orderBy: 'created_at DESC',
      ),
      builder: (context, snap) {
        final rows = snap.data ?? const [];
        if (rows.isEmpty) {
          return EmptyState(
            icon: Icons.bookmark_border,
            message: context.tr(
              'لا توجد أحاديث أو ملاحظات محفوظة.',
              'No saved hadith or notes.',
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final r in rows)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(
                    r['kind'] == 'hadith'
                        ? Icons.bookmark
                        : Icons.sticky_note_2_outlined,
                  ),
                  title: Text('${r['title']}'),
                  subtitle: Text(
                    '${r['note'] ?? ''}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
