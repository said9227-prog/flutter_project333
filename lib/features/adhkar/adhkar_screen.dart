import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/app_localization.dart';
import '../../core/services/content_service.dart';
import '../../core/widgets/ui.dart';
import '../quran/data/quran_repository.dart';

/// ALOUNI ADHKAR: categories of adhkar and duas with counters. Quranic items
/// are rendered from the bundled Quran text; others cite their hadith source.
class AdhkarScreen extends StatelessWidget {
  const AdhkarScreen({super.key, this.initialCategory});
  final String? initialCategory;

  @override
  Widget build(BuildContext context) {
    final content = context.read<ContentService>();
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('الأذكار والأدعية', 'Adhkar & duas')),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: content.adhkar(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final cats = (snap.data!['categories'] as List)
              .cast<Map<String, dynamic>>();
          return PageList(
            children: [
              NoticeBanner(
                context.tr(
                  snap.data!['note_ar'] as String,
                  snap.data!['note_en'] as String,
                ),
              ),
              const SizedBox(height: 12),
              for (final c in cats)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => AdhkarCategoryScreen(category: c),
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: context.cs.primaryContainer,
                          child: Icon(
                            _icon(c['id'] as String),
                            color: context.cs.primary,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            context.tr(c['ar'] as String, c['en'] as String),
                            style: context.text.titleMedium,
                          ),
                        ),
                        Text('${(c['items'] as List).length}'),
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

  static IconData _icon(String id) => switch (id) {
    'morning' => Icons.wb_sunny_outlined,
    'evening' => Icons.nights_stay_outlined,
    'after_prayer' => Icons.mosque_outlined,
    'sleep' => Icons.bedtime_outlined,
    'waking' => Icons.alarm,
    'travel' => Icons.flight_takeoff,
    'food' => Icons.restaurant_outlined,
    'ruqyah' => Icons.shield_outlined,
    _ => Icons.auto_awesome_outlined,
  };
}

class AdhkarCategoryScreen extends StatefulWidget {
  const AdhkarCategoryScreen({super.key, required this.category});
  final Map<String, dynamic> category;

  @override
  State<AdhkarCategoryScreen> createState() => _AdhkarCategoryScreenState();
}

class _AdhkarCategoryScreenState extends State<AdhkarCategoryScreen> {
  final Map<int, int> _counts = {};

  @override
  Widget build(BuildContext context) {
    final repo = context.read<QuranRepository>();
    final items = (widget.category['items'] as List)
        .cast<Map<String, dynamic>>();
    final c = widget.category;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr(c['ar'] as String, c['en'] as String)),
        actions: [
          IconButton(
            tooltip: context.tr('تصفير', 'Reset'),
            icon: const Icon(Icons.restart_alt),
            onPressed: () => setState(_counts.clear),
          ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        itemCount: items.length,
        itemBuilder: (context, i) {
          final it = items[i];
          final target = it['count'] as int;
          final count = _counts[i] ?? 0;
          final done = count >= target;
          final text = it['q'] != null
              ? repo.refText(it['q'] as String)
              : it['ar'] as String;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              color: done ? context.cs.primaryContainer : null,
              onTap: () => setState(() {
                if (count < target) _counts[i] = count + 1;
              }),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    text,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      fontFamily: 'AmiriQuran',
                      fontSize: 24,
                      height: 2,
                    ),
                  ),
                  if ((it['en'] as String? ?? '').isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        it['en'] as String,
                        textAlign: TextAlign.center,
                        style: context.text.bodySmall,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    '${context.tr('المصدر', 'Source')}: ${it['src']}',
                    style: context.text.labelSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        done ? Icons.check_circle : Icons.touch_app_outlined,
                        color: context.cs.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Text('$count / $target', style: context.text.titleSmall),
                      const Spacer(),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.copy, size: 18),
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: '$text\n[${it['src']}]'),
                          );
                          context.toast(context.tr('تم النسخ', 'Copied'));
                        },
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.share, size: 18),
                        onPressed: () => SharePlus.instance.share(
                          ShareParams(text: '$text\n[${it['src']}]'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
