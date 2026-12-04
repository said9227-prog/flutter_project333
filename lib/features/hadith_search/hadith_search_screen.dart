import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../core/widgets/ui.dart';
import '../hadith/hadith_repository.dart';
import '../hadith/hadith_screens.dart';

/// Searches the bundled Forty Hadith and every collection the user downloaded.
class HadithSearchScreen extends StatefulWidget {
  const HadithSearchScreen({super.key});

  @override
  State<HadithSearchScreen> createState() => _HadithSearchScreenState();
}

class _HadithSearchScreenState extends State<HadithSearchScreen> {
  final _c = TextEditingController();
  List<HadithItem> _results = [];
  bool _busy = false;
  bool _searched = false;

  Future<void> _run() async {
    if (_c.text.trim().isEmpty) return;
    setState(() => _busy = true);
    final r = await context.read<HadithRepository>().search(_c.text);
    if (mounted) {
      setState(() {
        _results = r;
        _busy = false;
        _searched = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('بحث في الحديث', 'Search hadith'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _c,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _run(),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: context.tr(
                  'كلمة بالعربية أو English',
                  'Arabic or English word',
                ),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: _run,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              context.tr(
                'يشمل البحث الأربعين النووية والمجموعات المنزَّلة على جهازك فقط.',
                'Search covers the Forty Hadith and collections downloaded to this device only.',
              ),
              style: context.text.bodySmall,
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          Expanded(
            child: _results.isEmpty
                ? EmptyState(
                    icon: Icons.manage_search,
                    message: _searched
                        ? context.tr('لا توجد نتائج.', 'No results.')
                        : context.tr(
                            'اكتب كلمة للبحث.',
                            'Type a word to search.',
                          ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _results.length,
                    itemBuilder: (context, i) {
                      final h = _results[i];
                      final c = HadithRepository.info(h.collection);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(
                            h.arabic,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            textDirection: TextDirection.rtl,
                          ),
                          subtitle: Text(
                            '${context.tr(c.ar, c.en)} #${h.number}',
                          ),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => HadithDetailScreen(item: h),
                            ),
                          ),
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
