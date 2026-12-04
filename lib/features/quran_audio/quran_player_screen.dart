import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../core/utilities/formatters.dart';
import '../../core/widgets/ui.dart';
import '../quran/data/quran_repository.dart';
import 'quran_audio_controller.dart';
import 'reciters.dart';

/// Full Quran audio player: transport, seek bar, speed, repeat modes,
/// reciter/quality, and optional offline download.
class QuranPlayerScreen extends StatefulWidget {
  const QuranPlayerScreen({super.key});

  @override
  State<QuranPlayerScreen> createState() => _QuranPlayerScreenState();
}

class _QuranPlayerScreenState extends State<QuranPlayerScreen> {
  int _pickSurah = 1;
  bool _downloaded = false;

  @override
  void initState() {
    super.initState();
    final a = context.read<QuranAudioController>();
    if (a.surah > 0) _pickSurah = a.surah;
    _checkDownloaded();
  }

  Future<void> _checkDownloaded() async {
    final d = await context.read<QuranAudioController>().isDownloaded(
      _pickSurah,
    );
    if (mounted) setState(() => _downloaded = d);
  }

  @override
  Widget build(BuildContext context) {
    final a = context.watch<QuranAudioController>();
    final repo = context.read<QuranRepository>();
    final current = a.isActive ? repo.surah(a.surah) : repo.surah(_pickSurah);
    final progress = a.downloadProgress[_pickSurah];
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('تلاوة القرآن', 'Quran audio'))),
      body: PageList(
        children: [
          HeroPanel(
            child: Column(
              children: [
                Text(
                  current.nameAr,
                  style: const TextStyle(
                    fontFamily: 'AmiriQuran',
                    fontSize: 34,
                    color: Colors.white,
                  ),
                ),
                Text(
                  current.nameEn,
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 4),
                Text(
                  a.isActive && a.ayah > 0
                      ? '${context.tr('الآية', 'Ayah')} ${a.ayah} / ${current.ayahCount}'
                      : context.tr('لم يبدأ التشغيل', 'Not playing'),
                  style: const TextStyle(color: Colors.white),
                ),
                Text(
                  context.tr(a.reciter.nameAr, a.reciter.nameEn),
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (a.isActive && a.playback.hasPlayer)
            _SeekBar(player: a.playback.player),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: context.tr('السورة السابقة', 'Previous surah'),
                icon: const Icon(Icons.skip_previous),
                onPressed: a.previousSurah,
              ),
              IconButton(
                tooltip: context.tr('الآية السابقة', 'Previous ayah'),
                icon: const Icon(Icons.fast_rewind),
                onPressed: a.previousAyah,
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  shape: const CircleBorder(),
                  padding: const EdgeInsets.all(18),
                ),
                onPressed: () =>
                    a.isActive ? a.toggle() : a.playSurah(_pickSurah),
                child: Icon(
                  a.isPlaying ? Icons.pause : Icons.play_arrow,
                  size: 32,
                ),
              ),
              IconButton(
                tooltip: context.tr('إيقاف', 'Stop'),
                icon: const Icon(Icons.stop_circle_outlined, size: 30),
                onPressed: a.stop,
              ),
              IconButton(
                tooltip: context.tr('الآية التالية', 'Next ayah'),
                icon: const Icon(Icons.fast_forward),
                onPressed: a.nextAyah,
              ),
              IconButton(
                tooltip: context.tr('السورة التالية', 'Next surah'),
                icon: const Icon(Icons.skip_next),
                onPressed: a.nextSurah,
              ),
            ],
          ),
          SectionHeader(context.tr('اختيار السورة', 'Choose surah')),
          AppCard(
            child: Column(
              children: [
                DropdownButton<int>(
                  isExpanded: true,
                  value: _pickSurah,
                  items: [
                    for (final s in repo.surahs)
                      DropdownMenuItem(
                        value: s.number,
                        child: Text(
                          '${s.number}. ${s.nameAr} - ${s.nameEn}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) {
                    setState(() => _pickSurah = v!);
                    _checkDownloaded();
                  },
                ),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => a.playSurah(_pickSurah),
                        icon: const Icon(Icons.play_arrow),
                        label: Text(context.tr('تشغيل السورة', 'Play surah')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => a.resumeLast(),
                      icon: const Icon(Icons.history),
                      label: Text(context.tr('استئناف', 'Resume')),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SectionHeader(context.tr('القارئ والجودة', 'Reciter & quality')),
          AppCard(
            child: Column(
              children: [
                DropdownButton<String>(
                  isExpanded: true,
                  value: a.reciter.id,
                  items: [
                    for (final r in Reciters.all)
                      DropdownMenuItem(
                        value: r.id,
                        child: Text(context.tr(r.nameAr, r.nameEn)),
                      ),
                  ],
                  onChanged: (v) async {
                    await a.setReciter(Reciters.byId(v));
                    _checkDownloaded();
                  },
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final q in a.reciter.qualities)
                      ChoiceChip(
                        label: Text('$q kbps'),
                        selected: a.quality == q,
                        onSelected: (_) async {
                          await a.setQuality(q);
                          _checkDownloaded();
                        },
                      ),
                  ],
                ),
                if (a.reciter.qualities.length == 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      context.tr(
                        'هذا القارئ يوفّر جودة واحدة.',
                        'This reciter offers a single quality.',
                      ),
                      style: context.text.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
          SectionHeader(context.tr('السرعة', 'Playback speed')),
          Wrap(
            spacing: 8,
            children: [
              for (final s in const [0.75, 1.0, 1.25, 1.5, 2.0])
                ChoiceChip(
                  label: Text('${s}x'),
                  selected: a.speed == s,
                  onSelected: (_) => a.setSpeed(s),
                ),
            ],
          ),
          SectionHeader(
            context.tr('التكرار والاستمرار', 'Repeat & continuity'),
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SegmentedButton<QuranRepeatMode>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: QuranRepeatMode.off,
                      label: Text(context.tr('بدون', 'Off')),
                    ),
                    ButtonSegment(
                      value: QuranRepeatMode.ayah,
                      label: Text(context.tr('آية', 'Ayah')),
                    ),
                    ButtonSegment(
                      value: QuranRepeatMode.range,
                      label: Text(context.tr('مقطع', 'Range')),
                    ),
                    ButtonSegment(
                      value: QuranRepeatMode.surah,
                      label: Text(context.tr('سورة', 'Surah')),
                    ),
                  ],
                  selected: {a.repeatMode},
                  onSelectionChanged: (s) => a.setRepeat(s.first),
                ),
                if (a.repeatMode == QuranRepeatMode.ayah ||
                    a.repeatMode == QuranRepeatMode.range) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final c in const [1, 3, 5, 10, 0])
                        ChoiceChip(
                          label: Text(c == 0 ? context.tr('∞', '∞') : '$c×'),
                          selected: a.repeatCount == c,
                          onSelected: (_) =>
                              a.setRepeat(a.repeatMode, count: c),
                        ),
                    ],
                  ),
                ],
                if (a.repeatMode == QuranRepeatMode.range)
                  _RangePicker(
                    controller: a,
                    count: repo
                        .surah(a.isActive ? a.surah : _pickSurah)
                        .ayahCount,
                    surah: a.isActive ? a.surah : _pickSurah,
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    context.tr(
                      'تشغيل متواصل (السورة التالية)',
                      'Continuous play (next surah)',
                    ),
                  ),
                  value: a.continuous,
                  onChanged: a.setContinuous,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    context.tr(
                      'البسملة قبل السورة',
                      'Play Bismillah before the surah',
                    ),
                  ),
                  value: a.bismillahFirst,
                  onChanged: a.setBismillahFirst,
                ),
              ],
            ),
          ),
          SectionHeader(
            context.tr('التحميل (اختياري)', 'Offline download (optional)'),
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${repo.surah(_pickSurah).nameAr} · ${a.reciter.nameAr} · ${a.quality} kbps',
                ),
                const SizedBox(height: 8),
                if (progress != null) ...[
                  LinearProgressIndicator(value: progress),
                  TextButton(
                    onPressed: () => a.cancelDownload(_pickSurah),
                    child: Text(context.tr('إلغاء', 'Cancel')),
                  ),
                ] else if (_downloaded)
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.delete_outline),
                    label: Text(context.tr('حذف التنزيل', 'Delete download')),
                    onPressed: () async {
                      await a.deleteDownload(_pickSurah);
                      _checkDownloaded();
                    },
                  )
                else
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.download),
                    label: Text(
                      context.tr(
                        'تنزيل السورة للاستماع بلا إنترنت',
                        'Download surah for offline listening',
                      ),
                    ),
                    onPressed: () async {
                      try {
                        await a.download(_pickSurah);
                      } catch (e) {
                        if (context.mounted) {
                          context.toast(
                            context.tr(
                              'فشل التنزيل: $e',
                              'Download failed: $e',
                            ),
                          );
                        }
                      }
                      _checkDownloaded();
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          NoticeBanner(
            context.tr(
              'الصوت من EveryAyah (ملف لكل آية). الحقوق للقراء والناشرين؛ للاستماع الشخصي.',
              'Audio is streamed from EveryAyah (one file per ayah). Rights belong to the reciters/publishers; for personal listening.',
            ),
          ),
        ],
      ),
    );
  }
}

class _RangePicker extends StatelessWidget {
  const _RangePicker({
    required this.controller,
    required this.count,
    required this.surah,
  });
  final QuranAudioController controller;
  final int count;
  final int surah;

  @override
  Widget build(BuildContext context) {
    final start = controller.rangeStart.clamp(1, count);
    final end = controller.rangeEnd.clamp(start, count);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Text(context.tr('من', 'From')),
          const SizedBox(width: 8),
          DropdownButton<int>(
            value: start,
            items: [
              for (var i = 1; i <= count; i++)
                DropdownMenuItem(value: i, child: Text('$i')),
            ],
            onChanged: (v) => controller.setRange(v!, end < v ? v : end),
          ),
          const SizedBox(width: 16),
          Text(context.tr('إلى', 'To')),
          const SizedBox(width: 8),
          DropdownButton<int>(
            value: end,
            items: [
              for (var i = start; i <= count; i++)
                DropdownMenuItem(value: i, child: Text('$i')),
            ],
            onChanged: (v) => controller.setRange(start, v!),
          ),
          const Spacer(),
          FilledButton.tonal(
            onPressed: () =>
                controller.playSurah(surah, startAyah: start, endAyah: end),
            child: Text(context.tr('تشغيل', 'Play')),
          ),
        ],
      ),
    );
  }
}

class _SeekBar extends StatelessWidget {
  const _SeekBar({required this.player});
  final AudioPlayer player;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration?>(
      stream: player.durationStream,
      builder: (context, durSnap) {
        final duration = durSnap.data ?? Duration.zero;
        return StreamBuilder<Duration>(
          stream: player.positionStream,
          builder: (context, posSnap) {
            final pos = posSnap.data ?? Duration.zero;
            final max = duration.inMilliseconds.toDouble();
            return Column(
              children: [
                Slider(
                  value: max <= 0
                      ? 0
                      : pos.inMilliseconds
                            .clamp(0, duration.inMilliseconds)
                            .toDouble(),
                  max: max <= 0 ? 1 : max,
                  onChanged: max <= 0
                      ? null
                      : (v) => player.seek(Duration(milliseconds: v.round())),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(formatDuration(pos)),
                        Text(formatDuration(duration)),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
