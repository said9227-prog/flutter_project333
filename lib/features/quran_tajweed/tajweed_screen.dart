import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/network/http_service.dart';
import '../../core/widgets/ui.dart';
import '../quran/data/quran_repository.dart';
import 'tajweed_text.dart';

/// Tajweed colour legend plus a live viewer for any ayah (online, Quran.com).
class TajweedScreen extends StatefulWidget {
  const TajweedScreen({super.key});

  @override
  State<TajweedScreen> createState() => _TajweedScreenState();
}

class _TajweedScreenState extends State<TajweedScreen> {
  int _surah = 1;
  int _ayah = 1;
  String? _markup;
  String? _error;
  bool _loading = false;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await context.read<HttpService>().getJson(
        '${AppConstants.quranComApi}/verses/by_key/$_surah:$_ayah?fields=text_uthmani_tajweed',
        cacheKey: 'tajweed_${_surah}_$_ayah',
      );
      final verse = (r.data as Map)['verse'] as Map;
      setState(() => _markup = verse['text_uthmani_tajweed'] as String?);
    } on Failure catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<QuranRepository>();
    final count = repo.surah(_surah).ayahCount;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('أحكام التجويد', 'Tajweed'))),
      body: PageList(
        children: [
          NoticeBanner(
            context.tr(
              'التلوين من واجهة Quran.com البرمجية ويحتاج إلى إنترنت لأول مرة ثم يُخزَّن. هو أداة تعليمية وليس بديلاً عن المعلّم المتقن.',
              'Colouring comes from the Quran.com API: it needs internet the first time and is cached afterwards. It is a learning aid, not a substitute for a qualified teacher.',
            ),
          ),
          SectionHeader(context.tr('عرض آية', 'View an ayah')),
          AppCard(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButton<int>(
                        isExpanded: true,
                        value: _surah,
                        items: [
                          for (final s in repo.surahs)
                            DropdownMenuItem(
                              value: s.number,
                              child: Text(
                                '${s.number}. ${context.tr(s.nameAr, s.nameEn)}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) => setState(() {
                          _surah = v!;
                          _ayah = 1;
                          _markup = null;
                        }),
                      ),
                    ),
                    const SizedBox(width: 12),
                    DropdownButton<int>(
                      value: _ayah.clamp(1, count),
                      items: [
                        for (var a = 1; a <= count; a++)
                          DropdownMenuItem(value: a, child: Text('$a')),
                      ],
                      onChanged: (v) => setState(() {
                        _ayah = v!;
                        _markup = null;
                      }),
                    ),
                  ],
                ),
                FilledButton.icon(
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.palette_outlined),
                  label: Text(context.tr('عرض بالتلوين', 'Show colour-coded')),
                ),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: NoticeBanner(
                      context.tr(
                        'تعذر التحميل (يلزم إنترنت): $_error',
                        'Could not load (internet required): $_error',
                      ),
                      kind: NoticeKind.warning,
                    ),
                  ),
                if (_markup != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: TajweedText(markup: _markup!, fontSize: 30),
                  ),
              ],
            ),
          ),
          SectionHeader(context.tr('دليل الألوان', 'Colour legend')),
          for (final r in TajweedRules.all)
            ListTile(
              dense: true,
              leading: CircleAvatar(radius: 9, backgroundColor: r.color),
              title: Text(context.tr(r.ar, r.en)),
            ),
        ],
      ),
    );
  }
}
