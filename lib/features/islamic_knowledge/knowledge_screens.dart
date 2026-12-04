import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../app/app_router.dart';
import '../../core/services/content_service.dart';
import '../../core/storage/app_database.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/constants/app_constants.dart';
import '../../core/widgets/ui.dart';
import '../islamic_library/library_controller.dart';
import '../quran/presentation/quran_home_screen.dart';

/// Topic list for one knowledge section (fiqh, aqeedah, seerah, history,
/// prophets). Content is bundled and works offline.
class KnowledgeScreen extends StatelessWidget {
  const KnowledgeScreen({
    super.key,
    required this.section,
    required this.titleAr,
    required this.titleEn,
    this.icon = Icons.school_outlined,
  });

  final String section;
  final String titleAr;
  final String titleEn;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final content = context.read<ContentService>();
    return Scaffold(
      appBar: AppBar(title: Text(context.tr(titleAr, titleEn))),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: content.topics(section),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return PageList(
            children: [
              FutureBuilder<Map<String, dynamic>>(
                future: content.knowledge(),
                builder: (_, k) => NoticeBanner(
                  k.hasData
                      ? context.tr(
                          k.data!['disclaimer_ar'] as String,
                          k.data!['disclaimer_en'] as String,
                        )
                      : '',
                ),
              ),
              const SizedBox(height: 12),
              for (final t in snap.data!)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => TopicDetailScreen(topic: t),
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: context.cs.primaryContainer,
                          child: Icon(icon, color: context.cs.primary),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.tr(
                                  t['ar'] as String,
                                  t['en'] as String,
                                ),
                                style: context.text.titleMedium,
                              ),
                              Text(
                                context.tr(
                                  t['body_ar'] as String,
                                  t['body_en'] as String,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.bodySmall,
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
        },
      ),
    );
  }
}

class TopicDetailScreen extends StatefulWidget {
  const TopicDetailScreen({super.key, required this.topic});
  final Map<String, dynamic> topic;

  @override
  State<TopicDetailScreen> createState() => _TopicDetailScreenState();
}

class _TopicDetailScreenState extends State<TopicDetailScreen> {
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await context.read<AppDatabase>().rows(
      'bookmarks',
      where: 'kind = ? AND ref = ?',
      args: ['topic', widget.topic['id']],
    );
    if (mounted) setState(() => _saved = rows.isNotEmpty);
  }

  Future<void> _toggle() async {
    final db = context.read<AppDatabase>();
    if (_saved) {
      await db.remove(
        'bookmarks',
        where: 'kind = ? AND ref = ?',
        args: ['topic', widget.topic['id']],
      );
    } else {
      await db.upsert('bookmarks', {
        'kind': 'topic',
        'ref': widget.topic['id'],
        'title': widget.topic['ar'],
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.topic;
    final open = t['open'] as List?;
    final diff = context.tr(
      (t['diff_ar'] ?? '') as String,
      (t['diff_en'] ?? '') as String,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr(t['ar'] as String, t['en'] as String)),
        actions: [
          IconButton(
            icon: Icon(_saved ? Icons.bookmark : Icons.bookmark_border),
            onPressed: _toggle,
          ),
        ],
      ),
      body: PageList(
        children: [
          AppCard(
            child: SelectableText(
              context.tr(t['body_ar'] as String, t['body_en'] as String),
              style: context.text.bodyLarge?.copyWith(height: 1.9),
            ),
          ),
          if (diff.isNotEmpty) ...[
            SectionHeader(
              context.tr(
                'الخلاف المعتبر بين العلماء',
                'Recognised scholarly differences',
              ),
            ),
            NoticeBanner(diff, icon: Icons.balance),
          ],
          SectionHeader(context.tr('المراجع', 'References')),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in (t['refs'] as List? ?? const []))
                Chip(label: Text('$r')),
            ],
          ),
          if (open != null) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.menu_book),
              label: Text(
                context.tr(
                  'افتح الآية في المصحف',
                  'Open the verse in the Quran',
                ),
              ),
              onPressed: () => QuranHomeScreen.openSurah(
                context,
                open[0] as int,
                open[1] as int,
              ),
            ),
          ],
          const SizedBox(height: 12),
          NoticeBanner(
            context.tr(
              'للمسائل الدقيقة أو الخاصة راجع عالماً مؤهلاً.',
              'For complex or personal matters consult a qualified scholar.',
            ),
          ),
        ],
      ),
    );
  }
}

/// Names of Allah with search.
class NamesScreen extends StatefulWidget {
  const NamesScreen({super.key});

  @override
  State<NamesScreen> createState() => _NamesScreenState();
}

class _NamesScreenState extends State<NamesScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('أسماء الله الحسنى', 'Names of Allah')),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: context.read<ContentService>().names(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snap.data!;
          final names =
              [
                    for (final n in data['names'] as List)
                      (n as List).cast<String>(),
                  ]
                  .where(
                    (n) =>
                        _q.isEmpty ||
                        n[0].contains(_q) ||
                        n[1].toLowerCase().contains(_q.toLowerCase()),
                  )
                  .toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: context.tr('ابحث', 'Search'),
                  ),
                  onChanged: (v) => setState(() => _q = v.trim()),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  context.tr(
                    data['note_ar'] as String,
                    data['note_en'] as String,
                  ),
                  style: context.text.bodySmall,
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.7,
                  ),
                  itemCount: names.length,
                  itemBuilder: (context, i) => AppCard(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          names[i][0],
                          style: const TextStyle(
                            fontFamily: 'AmiriQuran',
                            fontSize: 26,
                          ),
                        ),
                        Text(
                          names[i][1],
                          style: context.text.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                      ],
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

/// Guided reading paths with persistent step tracking.
class ReadingPathsScreen extends StatefulWidget {
  const ReadingPathsScreen({super.key});

  @override
  State<ReadingPathsScreen> createState() => _ReadingPathsScreenState();
}

class _ReadingPathsScreenState extends State<ReadingPathsScreen> {
  late Set<String> _done;

  @override
  void initState() {
    super.initState();
    _done = context
        .read<PrefsStore>()
        .getStringList(PrefKeys.pathProgress)
        .toSet();
  }

  Future<void> _toggle(String key) async {
    setState(() => _done.contains(key) ? _done.remove(key) : _done.add(key));
    await context.read<PrefsStore>().setStringList(
      PrefKeys.pathProgress,
      _done.toList(),
    );
  }

  void _open(BuildContext context, Map<String, dynamic> step) {
    final ref = step['ref'] as String;
    switch (step['t']) {
      case 'topic':
        context.read<ContentService>().topicById(ref).then((t) {
          if (t != null && context.mounted) {
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => TopicDetailScreen(topic: t),
              ),
            );
          }
        });
      case 'quran':
        QuranHomeScreen.openSurah(context, int.parse(ref));
      case 'adhkar':
        Navigator.pushNamed(context, Routes.adhkar);
      default:
        Navigator.pushNamed(context, Routes.library);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('مسارات القراءة', 'Reading paths')),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: context.read<ContentService>().paths(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snap.data!;
          return PageList(
            children: [
              NoticeBanner(
                context.tr(
                  data['note_ar'] as String,
                  data['note_en'] as String,
                ),
              ),
              const SizedBox(height: 12),
              for (final p in data['paths'] as List)
                _pathCard(context, p as Map<String, dynamic>),
            ],
          );
        },
      ),
    );
  }

  Widget _pathCard(BuildContext context, Map<String, dynamic> p) {
    final steps = (p['steps'] as List).cast<Map<String, dynamic>>();
    final done = steps
        .where((s) => _done.contains('${p['id']}:${s['ref']}'))
        .length;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        shape: const Border(),
        title: Text(
          context.tr(p['ar'] as String, p['en'] as String),
          style: context.text.titleMedium,
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: LinearProgressIndicator(
            value: steps.isEmpty ? 0 : done / steps.length,
          ),
        ),
        children: [
          for (var i = 0; i < steps.length; i++)
            CheckboxListTile(
              value: _done.contains('${p['id']}:${steps[i]['ref']}'),
              onChanged: (_) => _toggle('${p['id']}:${steps[i]['ref']}'),
              title: Text(
                '${i + 1}. ${context.tr(steps[i]['ar'] as String, steps[i]['en'] as String)}',
              ),
              secondary: IconButton(
                icon: const Icon(Icons.open_in_new),
                onPressed: () => _open(context, steps[i]),
              ),
            ),
        ],
      ),
    );
  }
}

/// ALOUNI KNOWLEDGE MAP: books started/completed, paths and saved references.
class KnowledgeMapScreen extends StatelessWidget {
  const KnowledgeMapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryController>();
    final done = context.read<PrefsStore>().getStringList(
      PrefKeys.pathProgress,
    );
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('خريطة المعرفة', 'Knowledge map'))),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: context.read<AppDatabase>().raw.query(
          'bookmarks',
          where: "kind IN ('topic','hadith','book','quran')",
          orderBy: 'created_at DESC',
          limit: 40,
        ),
        builder: (context, snap) {
          return PageList(
            children: [
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      label: context.tr('كتب بدأتها', 'Books started'),
                      value: '${lib.startedCount}',
                      icon: Icons.auto_stories,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatTile(
                      label: context.tr('كتب أنهيتها', 'Books completed'),
                      value: '${lib.completedCount}',
                      icon: Icons.task_alt,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              StatTile(
                label: context.tr(
                  'خطوات مسارات منجزة',
                  'Learning-path steps completed',
                ),
                value: '${done.length}',
                icon: Icons.route,
              ),
              SectionHeader(context.tr('تقدم القراءة', 'Reading progress')),
              if (lib.progress.isEmpty)
                Text(
                  context.tr(
                    'لم تبدأ قراءة كتاب بعد.',
                    'You have not started a book yet.',
                  ),
                ),
              for (final e in lib.progress.entries)
                ListTile(
                  title: Text(e.key),
                  subtitle: LinearProgressIndicator(value: e.value.fraction),
                  trailing: Text('${(e.value.fraction * 100).round()}%'),
                ),
              SectionHeader(context.tr('المراجع المحفوظة', 'Saved references')),
              if ((snap.data ?? const []).isEmpty)
                Text(
                  context.tr(
                    'احفظ آيات وأحاديث ومواضيع لتظهر هنا.',
                    'Save verses, hadith and topics and they appear here.',
                  ),
                ),
              for (final r in snap.data ?? const <Map<String, Object?>>[])
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.bookmark_outline),
                  title: Text('${r['title'] ?? r['ref']}'),
                  subtitle: Text('${r['kind']}'),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () =>
                    Navigator.pushNamed(context, Routes.readingPaths),
                icon: const Icon(Icons.route),
                label: Text(context.tr('مسارات القراءة', 'Reading paths')),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  AppConstants.appNameEn,
                  style: context.text.labelSmall,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
