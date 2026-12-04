import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../app/app_router.dart';
import '../../core/errors/failures.dart';
import '../../core/widgets/ui.dart';
import '../book_reader/book_reader_screen.dart';
import '../book_reader/book_sources.dart';
import '../quran/data/quran_repository.dart';
import '../../core/services/content_service.dart';
import 'library_controller.dart';

const Map<String, List<String>> libraryCategories = {
  'tafsir': ['التفسير وعلوم القرآن', 'Tafsir & Quranic sciences'],
  'hadith': ['الحديث والسنة', 'Hadith & Sunnah'],
  'aqeedah': ['العقيدة', 'Aqeedah'],
  'seerah': ['السيرة والتاريخ', 'Seerah & history'],
  'fiqh': ['الفقه', 'Jurisprudence'],
  'spirituality': ['الرقائق والأخلاق', 'Spirituality & character'],
  'language': ['اللغة العربية', 'Arabic language'],
  'research': ['البحث والمراجع المتخصصة', 'Research & specialised references'],
};

const Map<String, List<String>> libraryLevels = {
  'beginner': ['مبتدئ', 'Beginner'],
  'intermediate': ['متوسط', 'Intermediate'],
  'advanced': ['متقدم', 'Advanced'],
  'specialized': ['متخصص', 'Specialized'],
};

BookSource? sourceFor(BuildContext context, String? key) {
  switch (key) {
    case 'nawawi40':
      return NawawiSource(context.read<ContentService>());
    case 'jalalayn':
      return JalalaynSource(context.read<QuranRepository>());
  }
  return null;
}

/// ALOUNI ISLAMIC LIBRARY: scientifically ordered catalog (beginner to
/// specialised) with honest availability and licence information.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String? _category;
  String? _level;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryController>();
    final order = libraryLevels.keys.toList();
    final books =
        lib.books.where((b) {
          if (_category != null && b['cat'] != _category) return false;
          if (_level != null && b['level'] != _level) return false;
          if (_query.isNotEmpty) {
            final q = _query.toLowerCase();
            return '${b['ar']} ${b['en']} ${b['author']}'
                .toLowerCase()
                .contains(q);
          }
          return true;
        }).toList()..sort(
          (a, b) => order
              .indexOf(a['level'] as String)
              .compareTo(order.indexOf(b['level'] as String)),
        );
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('المكتبة الإسلامية', 'Islamic library')),
        actions: [
          IconButton(
            tooltip: context.tr('مسارات القراءة', 'Reading paths'),
            icon: const Icon(Icons.route),
            onPressed: () => Navigator.pushNamed(context, Routes.readingPaths),
          ),
        ],
      ),
      body: PageList(
        children: [
          NoticeBanner(
            context.tr(
              'مرتبة من الأساسي إلى المتقدم. النصوص الكاملة لا تُضمَّن إلا إذا كان لها ترخيص (الأربعون النووية وتفسير الجلالين مضمَّنان). غير ذلك: بيانات تعريفية فقط ومصدر للبحث.',
              'Ordered from essential to advanced. Full texts are only bundled when licensing allows (Forty Hadith and Tafsir Al-Jalalayn are bundled). Everything else is metadata plus a place to look it up.',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: context.tr(
                'ابحث عن كتاب أو مؤلف',
                'Search a book or author',
              ),
            ),
            onChanged: (v) => setState(() => _query = v.trim()),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    label: Text(context.tr('كل التصنيفات', 'All categories')),
                    selected: _category == null,
                    onSelected: (_) => setState(() => _category = null),
                  ),
                ),
                for (final e in libraryCategories.entries)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text(context.tr(e.value[0], e.value[1])),
                      selected: _category == e.key,
                      onSelected: (_) => setState(() => _category = e.key),
                    ),
                  ),
              ],
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final e in libraryLevels.entries)
                FilterChip(
                  label: Text(context.tr(e.value[0], e.value[1])),
                  selected: _level == e.key,
                  onSelected: (on) =>
                      setState(() => _level = on ? e.key : null),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (final b in books)
            _BookCard(book: b, progress: lib.progress[b['id']]),
          SectionHeader(
            context.tr('كتبي المستوردة', 'My imported books'),
            actionLabel: context.tr('استيراد', 'Import'),
            onAction: () => _import(context),
          ),
          if (lib.imported.isEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                context.tr(
                  'يمكنك استيراد كتاب نصي (.txt) مرخّص من رابط https تحدده أنت.',
                  'You can import a licensed plain-text (.txt) book from an https link you choose.',
                ),
                style: context.text.bodySmall,
              ),
            ),
          for (final i in lib.imported)
            ListTile(
              leading: const Icon(Icons.article_outlined),
              title: Text(i.title),
              subtitle: Text(
                i.sourceUrl,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => lib.deleteImported(i),
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => BookReaderScreen(
                    source: TextFileSource(i.id, i.title, i.path),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _import(BuildContext context) async {
    final lib = context.read<LibraryController>();
    final title = await promptText(
      context,
      title: context.tr('عنوان الكتاب', 'Book title'),
    );
    if (title == null || title.isEmpty || !context.mounted) return;
    final url = await promptText(
      context,
      title: context.tr('رابط ملف .txt (https)', 'Link to a .txt file (https)'),
      keyboard: TextInputType.url,
    );
    if (url == null || url.isEmpty || !context.mounted) return;
    try {
      await lib.importFromUrl(title, url);
      if (context.mounted) {
        context.toast(context.tr('تم الاستيراد', 'Imported'));
      }
    } on Failure catch (e) {
      if (context.mounted) context.toast(e.message);
    }
  }
}

class _BookCard extends StatelessWidget {
  const _BookCard({required this.book, required this.progress});
  final Map<String, dynamic> book;
  final BookProgress? progress;

  @override
  Widget build(BuildContext context) {
    final level = libraryLevels[book['level']]!;
    final cat = libraryCategories[book['cat']]!;
    final readable = book['read'] != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        onTap: () => _details(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr(book['ar'] as String, book['en'] as String),
                    style: context.text.titleMedium,
                  ),
                ),
                Chip(
                  label: Text(context.tr(level[0], level[1])),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            Text(
              '${book['author']} (${book['died']})',
              style: context.text.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              context.tr(book['da'] as String, book['de'] as String),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  readable
                      ? Icons.menu_book
                      : (book['avail'] == 'online'
                            ? Icons.cloud_outlined
                            : Icons.info_outline),
                  size: 16,
                  color: context.cs.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    context.tr(cat[0], cat[1]),
                    style: context.text.labelSmall,
                  ),
                ),
                if (progress != null)
                  Text('${(progress!.fraction * 100).round()}%'),
              ],
            ),
            if (progress != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: LinearProgressIndicator(value: progress!.fraction),
              ),
          ],
        ),
      ),
    );
  }

  void _details(BuildContext context) {
    final libMeta = context.read<LibraryController>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        builder: (ctx, scroll) => FutureBuilder<Map<String, dynamic>>(
          future: libMeta.content.books(),
          builder: (ctx, snap) {
            final meta = snap.data;
            final lic = meta == null
                ? ''
                : (meta['${book['lic']}_license'] as String? ?? '');
            return ListView(
              controller: scroll,
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  ctx.tr(book['ar'] as String, book['en'] as String),
                  style: ctx.text.titleLarge,
                ),
                const SizedBox(height: 8),
                InfoRow('id', '${book['id']}'),
                InfoRow(ctx.tr('المؤلف', 'Author'), '${book['author']}'),
                InfoRow(ctx.tr('الوفاة', 'Died'), '${book['died']}'),
                InfoRow(
                  ctx.tr('التصنيف', 'Category'),
                  ctx.tr(
                    libraryCategories[book['cat']]![0],
                    libraryCategories[book['cat']]![1],
                  ),
                ),
                InfoRow(
                  ctx.tr('المستوى', 'Level'),
                  ctx.tr(
                    libraryLevels[book['level']]![0],
                    libraryLevels[book['level']]![1],
                  ),
                ),
                InfoRow(ctx.tr('اللغة', 'Language'), 'Arabic'),
                InfoRow(
                  ctx.tr('الوصف', 'Description'),
                  ctx.tr(book['da'] as String, book['de'] as String),
                ),
                InfoRow(ctx.tr('المصدر', 'Source'), '${book['src']}'),
                InfoRow(
                  ctx.tr('الناشر', 'Publisher'),
                  ctx.tr(
                    'غير محدد (يختلف بحسب الطبعة)',
                    'Not specified (edition dependent)',
                  ),
                ),
                InfoRow(
                  ctx.tr('الطبعة', 'Edition'),
                  ctx.tr('غير محددة', 'Not specified'),
                ),
                InfoRow(
                  ctx.tr('عدد الصفحات', 'Pages'),
                  ctx.tr('غير محدد', 'Not specified'),
                ),
                InfoRow(ctx.tr('الترخيص', 'Licence'), lic),
                InfoRow(ctx.tr('التوفر', 'Availability'), '${book['avail']}'),
                InfoRow(ctx.tr('الصيغة', 'Format'), '${book['fmt']}'),
                InfoRow(
                  ctx.tr('التقدم', 'Progress'),
                  progress == null
                      ? ctx.tr('لم يبدأ', 'Not started')
                      : '${(progress!.fraction * 100).round()}%',
                ),
                const SizedBox(height: 12),
                if (book['read'] != null)
                  FilledButton.icon(
                    icon: const Icon(Icons.chrome_reader_mode),
                    label: Text(
                      progress == null
                          ? ctx.tr('ابدأ القراءة', 'Start reading')
                          : ctx.tr('متابعة القراءة', 'Resume reading'),
                    ),
                    onPressed: () {
                      final src = sourceFor(ctx, book['read'] as String?);
                      Navigator.pop(ctx);
                      if (src != null) {
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => BookReaderScreen(source: src),
                          ),
                        );
                      }
                    },
                  )
                else if (book['avail'] == 'online')
                  FilledButton.icon(
                    icon: const Icon(Icons.cloud_outlined),
                    label: Text(
                      ctx.tr(
                        'افتح في قسم الحديث',
                        'Open in the Hadith section',
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.pushNamed(context, Routes.hadith);
                    },
                  )
                else
                  NoticeBanner(
                    ctx.tr(
                      'النص الكامل غير مضمَّن. استخدم المصدر المذكور بعد التحقق من ترخيص الطبعة، ثم يمكنك استيراد ملف نصي مرخّص من قسم "كتبي المستوردة".',
                      'The full text is not bundled. Use the source above after checking the edition licence, then import a licensed text file from "My imported books".',
                    ),
                    kind: NoticeKind.warning,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
