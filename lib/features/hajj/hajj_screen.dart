import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_localization.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/content_service.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/widgets/ui.dart';
import '../quran/data/quran_repository.dart';

/// Shared guide used by both the Hajj and Umrah screens: ordered steps with a
/// persistent checklist, miqats, verified duas and map links.
class RitualGuide extends StatefulWidget {
  const RitualGuide({super.key, required this.kind});

  /// 'hajj' or 'umrah'
  final String kind;

  @override
  State<RitualGuide> createState() => _RitualGuideState();
}

class _RitualGuideState extends State<RitualGuide> {
  late Set<String> _done;

  @override
  void initState() {
    super.initState();
    _done = context
        .read<PrefsStore>()
        .getStringList('guide_${widget.kind}')
        .toSet();
  }

  Future<void> _toggle(String id) async {
    setState(() => _done.contains(id) ? _done.remove(id) : _done.add(id));
    await context.read<PrefsStore>().setStringList(
      'guide_${widget.kind}',
      _done.toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isHajj = widget.kind == 'hajj';
    final repo = context.read<QuranRepository>();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          isHajj
              ? context.tr('دليل الحج', 'Hajj guide')
              : context.tr('دليل العمرة', 'Umrah guide'),
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: context.read<ContentService>().hajjUmrah(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final d = snap.data!;
          final steps = (d[widget.kind] as List).cast<Map<String, dynamic>>();
          final doneCount = [
            for (var i = 0; i < steps.length; i++)
              if (_done.contains('s$i')) i,
          ].length;
          return PageList(
            children: [
              NoticeBanner(
                context.tr(
                  d['disclaimer_ar'] as String,
                  d['disclaimer_en'] as String,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${context.tr('قائمة المناسك', 'Checklist')}: $doneCount/${steps.length}',
                style: context.text.titleMedium,
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: steps.isEmpty ? 0 : doneCount / steps.length,
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < steps.length; i++)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: CheckboxListTile(
                    value: _done.contains('s$i'),
                    onChanged: (_) => _toggle('s$i'),
                    title: isHajj
                        ? Text(
                            context.tr(
                              steps[i]['day'] as String,
                              steps[i]['day_en'] as String,
                            ),
                            style: context.text.titleSmall,
                          )
                        : Text('${i + 1}'),
                    subtitle: Text(
                      context.tr(
                        steps[i]['ar'] as String,
                        steps[i]['en'] as String,
                      ),
                      style: context.text.bodyMedium?.copyWith(height: 1.6),
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                ),
              if (isHajj) ...[
                SectionHeader(context.tr('أنواع النسك', 'Modes of Hajj')),
                for (final m
                    in (d['modes'] as List).cast<Map<String, dynamic>>())
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.circle, size: 8),
                    title: Text(
                      context.tr(m['ar'] as String, m['en'] as String),
                    ),
                  ),
              ],
              SectionHeader(context.tr('المواقيت المكانية', 'Miqats')),
              for (final m
                  in (d['miqats'] as List).cast<Map<String, dynamic>>())
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.place_outlined),
                  title: Text(context.tr(m['ar'] as String, m['en'] as String)),
                ),
              SectionHeader(context.tr('أدعية وأذكار موثقة', 'Verified duas')),
              for (final u in (d['duas'] as List).cast<Map<String, dynamic>>())
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    child: Column(
                      children: [
                        Text(
                          context.tr(
                            u['title_ar'] as String,
                            u['title_en'] as String,
                          ),
                          style: context.text.titleSmall,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          u['q'] != null
                              ? repo.refText(u['q'] as String)
                              : u['ar'] as String,
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            fontFamily: 'AmiriQuran',
                            fontSize: 22,
                            height: 2,
                          ),
                        ),
                        Text(
                          '${context.tr('المصدر', 'Source')}: ${u['src']}',
                          style: context.text.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ),
              SectionHeader(context.tr('الخرائط', 'Maps')),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p
                      in (d['map_points'] as List).cast<Map<String, dynamic>>())
                    ActionChip(
                      avatar: const Icon(Icons.map_outlined, size: 18),
                      label: Text(
                        context.tr(p['ar'] as String, p['en'] as String),
                      ),
                      onPressed: () => launchUrl(
                        Uri.parse(
                          'https://www.google.com/maps/search/?api=1&query=${p['lat']},${p['lng']}',
                        ),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 12),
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

class HajjScreen extends StatelessWidget {
  const HajjScreen({super.key});

  @override
  Widget build(BuildContext context) => const RitualGuide(kind: 'hajj');
}
