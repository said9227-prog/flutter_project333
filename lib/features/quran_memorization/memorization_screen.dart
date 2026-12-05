import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../core/storage/app_database.dart';
import '../../core/widgets/ui.dart';
import '../quran/data/quran_repository.dart';
import '../quran/presentation/mushaf_flow_screen.dart';
import '../quran_audio/quran_audio_controller.dart';

/// Quran memorization: choose a passage, repeat it with the recitation, hide
/// the text and test yourself, and keep a private progress log.
class MemorizationScreen extends StatefulWidget {
  const MemorizationScreen({super.key});

  @override
  State<MemorizationScreen> createState() => _MemorizationScreenState();
}

class _MemorizationScreenState extends State<MemorizationScreen> {
  int _surah = 1;
  int _from = 1;
  int _to = 7;
  int _reps = 5;
  bool _hidden = false;
  bool _stepByStep = false;
  int _stepAyah = 1;
  final Set<int> _revealed = {};
  List<Map<String, Object?>> _sessions = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await context.read<AppDatabase>().rows(
      'memorization_sessions',
      orderBy: 'ts DESC',
      limit: 50,
    );
    if (mounted) setState(() => _sessions = rows);
  }

  int get _memorizedAyahs {
    final seen = <String>{};
    for (final r in _sessions) {
      if (r['status'] == 'memorized') {
        for (var a = r['from_ayah'] as int; a <= (r['to_ayah'] as int); a++) {
          seen.add('${r['surah']}:$a');
        }
      }
    }
    return seen.length;
  }

  Future<void> _save(String status) async {
    await context.read<AppDatabase>().upsert('memorization_sessions', {
      'surah': _surah,
      'from_ayah': _from,
      'to_ayah': _to,
      'repetitions': _reps,
      'status': status,
      'ts': DateTime.now().millisecondsSinceEpoch,
    });
    await _load();
    if (mounted) context.toast(context.tr('تم حفظ الجلسة', 'Session saved'));
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<QuranRepository>();
    final audio = context.watch<QuranAudioController>();
    final s = repo.surah(_surah);
    final from = _from.clamp(1, s.ayahCount);
    final to = _to.clamp(from, s.ayahCount);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('حفظ القرآن', 'Memorization'))),
      body: PageList(
        children: [
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: context.tr('آيات محفوظة', 'Ayahs memorized'),
                  value: '$_memorizedAyahs',
                  icon: Icons.verified_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatTile(
                  label: context.tr('من 6236', 'of 6,236'),
                  value:
                      '${(_memorizedAyahs / 6236 * 100).toStringAsFixed(1)}%',
                  icon: Icons.donut_large,
                ),
              ),
            ],
          ),
          SectionHeader(context.tr('اختر المقطع', 'Choose the passage')),
          AppCard(
            child: Column(
              children: [
                DropdownButton<int>(
                  isExpanded: true,
                  value: _surah,
                  items: [
                    for (final x in repo.surahs)
                      DropdownMenuItem(
                        value: x.number,
                        child: Text('${x.number}. ${x.nameAr} - ${x.nameEn}'),
                      ),
                  ],
                  onChanged: (v) => setState(() {
                    _surah = v!;
                    _from = 1;
                    _to = repo.surah(v).ayahCount.clamp(1, 7);
                    _revealed.clear();
                    _stepAyah = 1;
                  }),
                ),
                Row(
                  children: [
                    Text(context.tr('من', 'From')),
                    const SizedBox(width: 8),
                    DropdownButton<int>(
                      value: from,
                      items: [
                        for (var i = 1; i <= s.ayahCount; i++)
                          DropdownMenuItem(value: i, child: Text('$i')),
                      ],
                      onChanged: (v) => setState(() {
                        _from = v!;
                        if (_to < v) _to = v;
                        _revealed.clear();
                        _stepAyah = _from;
                      }),
                    ),
                    const SizedBox(width: 16),
                    Text(context.tr('إلى', 'To')),
                    const SizedBox(width: 8),
                    DropdownButton<int>(
                      value: to,
                      items: [
                        for (var i = from; i <= s.ayahCount; i++)
                          DropdownMenuItem(value: i, child: Text('$i')),
                      ],
                      onChanged: (v) => setState(() {
                        _to = v!;
                        _revealed.clear();
                        _stepAyah = _from;
                      }),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Text(context.tr('عدد التكرار', 'Repetitions')),
                    Expanded(
                      child: Slider(
                        min: 1,
                        max: 20,
                        divisions: 19,
                        label: '$_reps',
                        value: _reps.toDouble(),
                        onChanged: (v) => setState(() => _reps = v.round()),
                      ),
                    ),
                    Text('$_reps×'),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.menu_book),
                      label: Text(context.tr('فتح المقطع في المصحف', 'Open passage in Mushaf')),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => MushafFlowScreen(
                            surah: _surah,
                            startAyah: from,
                          ),
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      icon: const Icon(Icons.repeat),
                      label: Text(context.tr('تكرار المقطع', 'Repeat passage')),
                      onPressed: () async {
                        await audio.setRepeat(
                          QuranRepeatMode.range,
                          count: _reps,
                        );
                        await audio.playSurah(
                          _surah,
                          startAyah: from,
                          endAyah: to,
                        );
                      },
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.repeat_one),
                      label: Text(
                        context.tr('تكرار كل آية', 'Repeat each ayah'),
                      ),
                      onPressed: () async {
                        await audio.setRepeat(
                          QuranRepeatMode.ayah,
                          count: _reps,
                        );
                        await audio.playSurah(
                          _surah,
                          startAyah: from,
                          endAyah: to,
                        );
                      },
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.stop),
                      label: Text(context.tr('إيقاف', 'Stop')),
                      onPressed: audio.stop,
                    ),
                  ],
                ),
              ],
            ),
          ),
          SectionHeader(context.tr('اختبر نفسك', 'Test yourself')),
          Row(
            children: [
              Expanded(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('إخفاء النص', 'Hide text')),
                  value: _hidden,
                  onChanged: (v) => setState(() {
                    _hidden = v;
                    _revealed.clear();
                  }),
                ),
              ),
              TextButton(
                onPressed: () => setState(
                  () => _revealed.addAll([for (var i = from; i <= to; i++) i]),
                ),
                child: Text(context.tr('إظهار الكل', 'Reveal all')),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.tr('آية واحدة في كل مرة', 'One ayah at a time')),
            subtitle: Text(context.tr(
              'اعرض آية واحدة ثم انتقل إلى التالية بعد إتمام المراجعة.',
              'Show one ayah, then move to the next after reviewing it.',
            )),
            value: _stepByStep,
            onChanged: (v) => setState(() {
              _stepByStep = v;
              _stepAyah = from;
              _revealed.clear();
            }),
          ),
          if (_stepByStep)
            Row(
              children: [
                Text('${context.tr('الآية', 'Ayah')} ${_stepAyah.clamp(from, to).toInt()} / $to'),
                const Spacer(),
                OutlinedButton(
                  onPressed: _stepAyah > from
                      ? () => setState(() {
                            _stepAyah--;
                            _revealed.clear();
                          })
                      : null,
                  child: Text(context.tr('السابقة', 'Previous')),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _stepAyah < to
                      ? () => setState(() {
                            _stepAyah++;
                            _revealed.clear();
                          })
                      : null,
                  child: Text(context.tr('الآية التالية', 'Next ayah')),
                ),
              ],
            ),
          for (var a = _stepByStep ? _stepAyah.clamp(from, to) : from;
              a <= (_stepByStep ? _stepAyah.clamp(from, to) : to);
              a++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                color:
                    audio.isActive && audio.surah == _surah && audio.ayah == a
                    ? context.cs.primaryContainer
                    : null,
                onTap: (_hidden || _stepByStep)
                    ? () => setState(
                        () => _revealed.contains(a)
                            ? _revealed.remove(a)
                            : _revealed.add(a),
                      )
                    : null,
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      child: Text('$a', style: const TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: (_hidden || _stepByStep) && !_revealed.contains(a)
                          ? Text(
                              context.tr(
                                'اضغط لإظهار الآية بعد المحاولة',
                                'Tap to reveal after trying to recite',
                              ),
                              style: context.text.bodySmall,
                            )
                          : Text(
                              repo.displayText(repo.ayah(_surah, a)),
                              textDirection: TextDirection.rtl,
                              style: const TextStyle(
                                fontFamily: 'AmiriQuran',
                                fontSize: 24,
                                height: 1.9,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _save('learning'),
                  child: Text(
                    context.tr('حفظ كجلسة مراجعة', 'Save as review session'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: () => _save('memorized'),
                  child: Text(context.tr('تم حفظه', 'Mark memorized')),
                ),
              ),
            ],
          ),
          SectionHeader(context.tr('الجلسات المحفوظة', 'Saved sessions')),
          if (_sessions.isEmpty)
            Text(
              context.tr(
                'لا توجد جلسات بعد. بياناتك خاصة ومحفوظة على جهازك.',
                'No sessions yet. Your data is private and stored on this device.',
              ),
            ),
          for (final r in _sessions)
            ListTile(
              dense: true,
              leading: Icon(
                r['status'] == 'memorized'
                    ? Icons.verified
                    : Icons.pending_outlined,
              ),
              title: Text(
                '${repo.surah(r['surah'] as int).nameAr}: ${r['from_ayah']}-${r['to_ayah']}',
              ),
              subtitle: Text(
                '${r['repetitions']}× · ${DateTime.fromMillisecondsSinceEpoch(r['ts'] as int).toString().substring(0, 16)}',
              ),
            ),
        ],
      ),
    );
  }
}
