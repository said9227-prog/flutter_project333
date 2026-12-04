import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/app_localization.dart';
import '../../core/storage/app_database.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/utilities/arabic_text.dart';
import '../../core/widgets/ui.dart';
import '../islamic_library/library_controller.dart';
import 'book_sources.dart';

/// Reader for text books: page navigation, resume, bookmarks, notes, highlights,
/// search, font size and night mode. Progress is saved automatically.
class BookReaderScreen extends StatefulWidget {
  const BookReaderScreen({super.key, required this.source, this.initialPage});

  final BookSource source;
  final int? initialPage;

  @override
  State<BookReaderScreen> createState() => _BookReaderScreenState();
}

class _BookReaderScreenState extends State<BookReaderScreen> {
  PageController? _pages;
  int _count = 0;
  int _current = 0;
  double _font = 22;
  bool _night = false;
  String? _selection;
  final Set<int> _bookmarked = {};

  @override
  void initState() {
    super.initState();
    final prefs = context.read<PrefsStore>();
    _font = prefs.getDouble('reader_font', defaultValue: 22);
    _night = prefs.getBool('reader_night');
    _init();
  }

  Future<void> _init() async {
    final lib = context.read<LibraryController>();
    final count = await widget.source.pageCount();
    final saved = lib.progress[widget.source.id]?.page ?? 0;
    _current = (widget.initialPage ?? saved).clamp(0, count - 1);
    _count = count;
    _pages = PageController(initialPage: _current);
    await _loadBookmarks();
    if (mounted) setState(() {});
  }

  Future<void> _loadBookmarks() async {
    final rows = await context.read<AppDatabase>().rows(
      'bookmarks',
      where: 'kind = ? AND ref LIKE ?',
      args: ['book', '${widget.source.id}:%'],
    );
    _bookmarked
      ..clear()
      ..addAll(
        rows.map((r) => int.parse((r['ref'] as String).split(':').last)),
      );
  }

  @override
  void dispose() {
    if (_count > 0) {
      context.read<LibraryController>().saveProgress(
        widget.source.id,
        _current,
        _count,
      );
    }
    _pages?.dispose();
    super.dispose();
  }

  Future<void> _toggleBookmark() async {
    final db = context.read<AppDatabase>();
    final ref = '${widget.source.id}:$_current';
    if (_bookmarked.contains(_current)) {
      await db.remove(
        'bookmarks',
        where: 'kind = ? AND ref = ?',
        args: ['book', ref],
      );
    } else {
      await db.upsert('bookmarks', {
        'kind': 'book',
        'ref': ref,
        'title': '${widget.source.title} - ${_current + 1}',
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
    }
    await _loadBookmarks();
    if (mounted) setState(() {});
  }

  Future<void> _saveNote(String kind, String text) async {
    await context.read<AppDatabase>().upsert('book_notes', {
      'book_id': widget.source.id,
      'page': _current,
      'kind': kind,
      'text': text,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> _search() async {
    final q = await promptText(
      context,
      title: context.tr('بحث في الكتاب', 'Search in book'),
    );
    if (q == null || q.isEmpty || !mounted) return;
    final hits = await widget.source.search(q);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => hits.isEmpty
          ? SizedBox(
              height: 160,
              child: Center(child: Text(ctx.tr('لا توجد نتائج', 'No results'))),
            )
          : ListView(
              children: [
                for (final p in hits.take(200))
                  ListTile(
                    title: Text('${ctx.tr('الصفحة', 'Page')} ${p + 1}'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _pages?.jumpToPage(p);
                    },
                  ),
              ],
            ),
    );
  }

  Future<void> _showNotes() async {
    final rows = await context.read<AppDatabase>().rows(
      'book_notes',
      where: 'book_id = ?',
      args: [widget.source.id],
      orderBy: 'created_at DESC',
    );
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => rows.isEmpty
          ? SizedBox(
              height: 160,
              child: Center(
                child: Text(
                  ctx.tr('لا ملاحظات أو تظليلات', 'No notes or highlights'),
                ),
              ),
            )
          : ListView(
              children: [
                for (final r in rows)
                  ListTile(
                    leading: Icon(
                      r['kind'] == 'highlight'
                          ? Icons.border_color
                          : Icons.sticky_note_2_outlined,
                    ),
                    title: Text(
                      '${r['text']}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${ctx.tr('الصفحة', 'Page')} ${(r['page'] as int) + 1}',
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _pages?.jumpToPage(r['page'] as int);
                    },
                  ),
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = _night ? const Color(0xFF14110C) : null;
    final fg = _night ? const Color(0xFFE8DCC0) : null;
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        title: Text(
          widget.source.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            icon: Icon(
              _bookmarked.contains(_current)
                  ? Icons.bookmark
                  : Icons.bookmark_border,
            ),
            onPressed: _count == 0 ? null : _toggleBookmark,
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'search') {
                await _search();
                return;
              }
              if (v == 'notes') {
                await _showNotes();
                return;
              }
              if (v == 'night') {
                setState(() => _night = !_night);
                await context.read<PrefsStore>().setBool(
                  'reader_night',
                  _night,
                );
                return;
              }
              if (v == 'note') {
                final t = await promptText(
                  context,
                  title: context.tr(
                    'ملاحظة على هذه الصفحة',
                    'Note on this page',
                  ),
                  maxLines: 4,
                );
                if (t != null && t.isNotEmpty) await _saveNote('note', t);
              }
              if (v == 'highlight') {
                if (_selection == null || _selection!.trim().isEmpty) {
                  if (context.mounted) {
                    context.toast(
                      context.tr(
                        'حدّد نصاً أولاً ثم اختر التظليل',
                        'Select some text first, then choose highlight',
                      ),
                    );
                  }
                } else {
                  await _saveNote('highlight', _selection!.trim());
                  if (context.mounted) {
                    context.toast(
                      context.tr('تم حفظ التظليل', 'Highlight saved'),
                    );
                  }
                }
              }
              if (v == 'share' && widget.source.shareable && _count > 0) {
                final p = await widget.source.page(_current);
                await SharePlus.instance.share(
                  ShareParams(
                    text:
                        '${p.title}\n${p.body}\n\n[${widget.source.attribution}]',
                  ),
                );
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'search',
                child: Text(context.tr('بحث', 'Search')),
              ),
              PopupMenuItem(
                value: 'note',
                child: Text(context.tr('إضافة ملاحظة', 'Add note')),
              ),
              PopupMenuItem(
                value: 'highlight',
                child: Text(
                  context.tr('تظليل النص المحدد', 'Highlight selection'),
                ),
              ),
              PopupMenuItem(
                value: 'notes',
                child: Text(
                  context.tr('الملاحظات والتظليلات', 'Notes & highlights'),
                ),
              ),
              PopupMenuItem(
                value: 'night',
                child: Text(
                  _night
                      ? context.tr('الوضع النهاري', 'Day mode')
                      : context.tr('الوضع الليلي', 'Night mode'),
                ),
              ),
              if (widget.source.shareable)
                PopupMenuItem(
                  value: 'share',
                  child: Text(context.tr('مشاركة الصفحة', 'Share page')),
                ),
            ],
          ),
        ],
      ),
      body: _pages == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: SelectionArea(
                    onSelectionChanged: (c) => _selection = c?.plainText,
                    child: PageView.builder(
                      controller: _pages,
                      itemCount: _count,
                      onPageChanged: (i) {
                        setState(() => _current = i);
                        if (i % 5 == 0 || i == _count - 1) {
                          context.read<LibraryController>().saveProgress(
                            widget.source.id,
                            i,
                            _count,
                          );
                        }
                      },
                      itemBuilder: (context, i) => FutureBuilder<BookPage>(
                        future: widget.source.page(i),
                        builder: (context, snap) {
                          if (!snap.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          final p = snap.data!;
                          final arabic = ArabicText.containsArabic(p.body);
                          return ListView(
                            padding: const EdgeInsets.all(20),
                            children: [
                              Text(
                                p.title,
                                style: context.text.titleMedium?.copyWith(
                                  color: fg ?? context.cs.primary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                p.body,
                                textDirection: arabic
                                    ? TextDirection.rtl
                                    : TextDirection.ltr,
                                style: TextStyle(
                                  fontFamily: arabic ? 'AmiriQuran' : null,
                                  fontSize: _font,
                                  height: 1.9,
                                  color: fg,
                                ),
                              ),
                              if (p.bodySecondary != null &&
                                  p.bodySecondary!.isNotEmpty) ...[
                                const Divider(height: 32),
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    p.bodySecondary!,
                                    style: TextStyle(
                                      fontSize: _font * 0.72,
                                      height: 1.7,
                                      color: fg,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Text(
                                widget.source.attribution,
                                style: context.text.labelSmall?.copyWith(
                                  color: fg,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
                Container(
                  color: bg,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      IconButton(
                        color: fg,
                        icon: const Icon(Icons.text_decrease),
                        onPressed: () {
                          setState(() => _font = (_font - 2).clamp(14, 40));
                          context.read<PrefsStore>().setDouble(
                            'reader_font',
                            _font,
                          );
                        },
                      ),
                      IconButton(
                        color: fg,
                        icon: const Icon(Icons.text_increase),
                        onPressed: () {
                          setState(() => _font = (_font + 2).clamp(14, 40));
                          context.read<PrefsStore>().setDouble(
                            'reader_font',
                            _font,
                          );
                        },
                      ),
                      Expanded(
                        child: Slider(
                          value: _current.toDouble(),
                          max: (_count - 1).clamp(1, 100000).toDouble(),
                          onChanged: _count <= 1
                              ? null
                              : (v) => _pages?.jumpToPage(v.round()),
                        ),
                      ),
                      Text(
                        '${_current + 1}/$_count',
                        style: TextStyle(color: fg),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
