import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../app/app_router.dart';
import '../../core/services/playback_service.dart';
import '../../core/utilities/formatters.dart';
import '../../core/widgets/ui.dart';
import '../radio_recordings/recording_controller.dart';
import '../radio_recordings/stream_recorder.dart';
import 'radio_controller.dart';
import 'radio_models.dart';

/// ALOUNI RADIO: stations by category, favourites, history, live player,
/// sleep timer and recording controls.
class RadioScreen extends StatefulWidget {
  const RadioScreen({super.key});

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> {
  RadioCategory? _category;

  String _statusText(
    BuildContext context,
    RadioController r,
  ) => switch (r.status) {
    RadioStatus.idle => context.tr('متوقف', 'Stopped'),
    RadioStatus.connecting => context.tr('جارٍ الاتصال...', 'Connecting...'),
    RadioStatus.playing => context.tr('بث مباشر', 'Live'),
    RadioStatus.paused => context.tr('متوقف مؤقتاً', 'Paused'),
    RadioStatus.reconnecting => context.tr(
      'إعادة الاتصال...',
      'Reconnecting...',
    ),
    RadioStatus.error => context.tr('تعذر تشغيل البث', 'Stream unavailable'),
  };

  Future<void> _record(
    BuildContext context,
    RadioController r,
    RecordingController rec,
  ) async {
    if (r.current == null) return;
    if (!rec.hasConsent) {
      final ok = await confirm(
        context,
        context.tr(
          'سيُسجَّل بث المحطة الرقمي نفسه (وليس الميكروفون) ويُحفظ على جهازك فقط. التسجيل للاستخدام الشخصي وبما يتوافق مع حقوق النشر وسياسة المحطة. لا تعمل الميزة مع كل صيغ البث. سيظهر مؤشر تسجيل واضح طوال المدة.',
          'The station\'s digital stream itself (not the microphone) will be recorded and stored only on this device. Recording is for personal use, within copyright and the station\'s policy. It does not work with every stream format. A clear recording indicator stays visible the whole time.',
        ),
        title: context.tr('التسجيل من الإذاعة', 'Recording radio'),
      );
      if (!ok) return;
      await rec.giveConsent();
    }
    final variant = r.variantLabel == null
        ? null
        : r.current!.variants[r.variantLabel];
    final err = await rec.start(r.current!, variantUrl: variant);
    if (err != null && context.mounted) context.toast(err);
  }

  @override
  Widget build(BuildContext context) {
    final r = context.watch<RadioController>();
    final rec = context.watch<RecordingController>();
    final pb = context.watch<PlaybackService>();
    final isAr = context.isAr;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('إذاعة العوني', 'ALOUNI Radio')),
          actions: [
            IconButton(
              tooltip: context.tr('التسجيلات', 'Recordings'),
              icon: const Icon(Icons.library_music_outlined),
              onPressed: () => Navigator.pushNamed(context, Routes.recordings),
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: context.tr('المحطات', 'Stations')),
              Tab(text: context.tr('المفضلة', 'Favorites')),
              Tab(text: context.tr('السجل', 'History')),
            ],
          ),
        ),
        body: Column(
          children: [
            if (r.current != null)
              _NowPlaying(
                r: r,
                rec: rec,
                pb: pb,
                statusText: _statusText(context, r),
                onRecord: () => _record(context, r, rec),
              ),
            Expanded(
              child: TabBarView(
                children: [
                  _stations(context, r, isAr),
                  _favorites(context, r),
                  _history(context, r),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stations(BuildContext context, RadioController r, bool isAr) {
    final list =
        (_category == null
                ? r.all
                : r.all.where((s) => s.category == _category))
            .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  label: Text(context.tr('الكل', 'All')),
                  selected: _category == null,
                  onSelected: (_) => setState(() => _category = null),
                ),
              ),
              for (final c in RadioCategory.values)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    label: Text(context.tr(c.ar, c.en)),
                    selected: _category == c,
                    onSelected: (_) => setState(() => _category = c),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (r.error != null && r.status == RadioStatus.idle)
          NoticeBanner(
            context.tr(
              'تعذر تحميل القائمة عبر الإنترنت: ${r.error}',
              'Could not load the online list: ${r.error}',
            ),
            kind: NoticeKind.warning,
          ),
        for (final s in list) _stationTile(context, r, s, isAr),
        const SizedBox(height: 8),
        if (r.onlineStations.isEmpty)
          OutlinedButton.icon(
            onPressed: () => r.loadOnlineStations(arabic: isAr),
            icon: const Icon(Icons.cloud_download_outlined),
            label: Text(
              context.tr(
                'تحميل كل إذاعات القراء (mp3quran.net)',
                'Load all reciter radios (mp3quran.net)',
              ),
            ),
          ),
        const SizedBox(height: 8),
        Text(
          '${context.tr('آخر تحقق من الروابط', 'Links last verified')}: ${r.verifiedOn}. ${context.tr('قد تتغير الروابط أو تتوقف؛ سيعرض التطبيق الخطأ بوضوح.', 'Streams may change or stop; the app shows errors clearly.')}',
          style: context.text.bodySmall,
        ),
      ],
    );
  }

  Widget _stationTile(
    BuildContext context,
    RadioController r,
    RadioStation s,
    bool isAr,
  ) {
    final active = r.current?.id == s.id && r.isActive;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: active
            ? context.cs.primary
            : context.cs.primaryContainer,
        child: Icon(
          active && r.isPlaying ? Icons.graphic_eq : Icons.radio,
          color: active ? context.cs.onPrimary : context.cs.primary,
        ),
      ),
      title: Text(
        isAr ? s.nameAr : s.nameEn,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${context.tr(s.category.ar, s.category.en)} · ${s.source}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: IconButton(
        icon: Icon(
          r.favorites.contains(s.id) ? Icons.favorite : Icons.favorite_border,
          color: r.favorites.contains(s.id) ? Colors.redAccent : null,
        ),
        onPressed: () => r.toggleFavorite(s),
      ),
      onTap: () => r.play(s),
    );
  }

  Widget _favorites(BuildContext context, RadioController r) {
    final favs = r.favoriteStations;
    if (favs.isEmpty) {
      return EmptyState(
        icon: Icons.favorite_border,
        message: context.tr(
          'أضف محطات إلى المفضلة للتبديل السريع بينها.',
          'Add stations to favorites for quick switching.',
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      children: [
        for (final s in favs) _stationTile(context, r, s, context.isAr),
      ],
    );
  }

  Widget _history(BuildContext context, RadioController r) {
    if (r.history.isEmpty) {
      return EmptyState(
        icon: Icons.history,
        message: context.tr(
          'لا يوجد سجل استماع بعد.',
          'No listening history yet.',
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: r.clearHistory,
            child: Text(context.tr('مسح السجل', 'Clear history')),
          ),
        ),
        for (final h in r.history)
          ListTile(
            leading: const Icon(Icons.history),
            title: Text('${h['title']}'),
            subtitle: Text(
              DateTime.fromMillisecondsSinceEpoch(
                h['ts'] as int,
              ).toString().substring(0, 16),
            ),
            onTap: () {
              final id = h['ref'] as String?;
              final s = r.all.where((x) => x.id == id).firstOrNull;
              if (s != null) r.play(s);
            },
          ),
      ],
    );
  }
}

class _NowPlaying extends StatelessWidget {
  const _NowPlaying({
    required this.r,
    required this.rec,
    required this.pb,
    required this.statusText,
    required this.onRecord,
  });

  final RadioController r;
  final RecordingController rec;
  final PlaybackService pb;
  final String statusText;
  final VoidCallback onRecord;

  @override
  Widget build(BuildContext context) {
    final s = r.current!;
    final recording = rec.recorder.isRecording;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: HeroPanel(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              context.isAr ? s.nameAr : s.nameEn,
              style: context.text.titleMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 2),
            Text(statusText, style: const TextStyle(color: Colors.white70)),
            if (r.nowPlaying != null)
              Text(
                r.nowPlaying!,
                style: const TextStyle(color: Colors.white),
                textAlign: TextAlign.center,
              ),
            if (r.status == RadioStatus.error ||
                (r.error != null && r.status == RadioStatus.reconnecting))
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  r.error ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.amberAccent,
                    fontSize: 12,
                  ),
                ),
              ),
            if (s.variants.length > 1)
              Wrap(
                spacing: 6,
                children: [
                  for (final v in s.variants.keys)
                    ChoiceChip(
                      label: Text(v),
                      selected: r.variantLabel == v,
                      onSelected: (_) => r.play(s, variant: v),
                    ),
                ],
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  color: Colors.white,
                  tooltip: context.tr('المحطة السابقة', 'Previous station'),
                  icon: const Icon(Icons.skip_previous),
                  onPressed: () => r.switchTo(-1),
                ),
                IconButton(
                  color: Colors.white,
                  iconSize: 40,
                  icon: Icon(
                    r.status == RadioStatus.playing
                        ? Icons.pause_circle
                        : Icons.play_circle,
                  ),
                  onPressed: r.toggle,
                ),
                IconButton(
                  color: Colors.white,
                  tooltip: context.tr('إيقاف', 'Stop'),
                  icon: const Icon(Icons.stop_circle_outlined),
                  onPressed: r.stop,
                ),
                IconButton(
                  color: Colors.white,
                  tooltip: context.tr('المحطة التالية', 'Next station'),
                  icon: const Icon(Icons.skip_next),
                  onPressed: () => r.switchTo(1),
                ),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                PopupMenuButton<int?>(
                  tooltip: context.tr('مؤقت النوم', 'Sleep timer'),
                  onSelected: (m) =>
                      pb.setSleepTimer(m == null ? null : Duration(minutes: m)),
                  itemBuilder: (_) => [
                    for (final m in const [15, 30, 45, 60, 90])
                      PopupMenuItem(
                        value: m,
                        child: Text(context.tr('$m دقيقة', '$m minutes')),
                      ),
                    PopupMenuItem(
                      value: null,
                      child: Text(context.tr('إلغاء المؤقت', 'Cancel timer')),
                    ),
                  ],
                  child: Chip(
                    avatar: const Icon(Icons.bedtime_outlined, size: 18),
                    label: Text(
                      pb.sleepEndsAt == null
                          ? context.tr('مؤقت النوم', 'Sleep timer')
                          : formatDuration(
                              pb.sleepEndsAt!.difference(DateTime.now()),
                            ),
                    ),
                  ),
                ),
                if (r.status == RadioStatus.error)
                  ActionChip(
                    avatar: const Icon(Icons.refresh, size: 18),
                    label: Text(context.tr('إعادة المحاولة', 'Retry')),
                    onPressed: r.retryNow,
                  ),
                if (!recording)
                  ActionChip(
                    avatar: const Icon(
                      Icons.fiber_manual_record,
                      size: 18,
                      color: Colors.redAccent,
                    ),
                    label: Text(context.tr('تسجيل', 'Record')),
                    onPressed: onRecord,
                  )
                else ...[
                  Chip(
                    avatar: const Icon(
                      Icons.fiber_manual_record,
                      size: 14,
                      color: Colors.redAccent,
                    ),
                    label: Text(
                      '${formatDuration(rec.recorder.elapsed)} · ${formatBytes(rec.recorder.bytes)}',
                    ),
                  ),
                  ActionChip(
                    avatar: Icon(
                      rec.recorder.state == RecorderState.paused
                          ? Icons.play_arrow
                          : Icons.pause,
                      size: 18,
                    ),
                    label: Text(
                      rec.recorder.state == RecorderState.paused
                          ? context.tr('استئناف', 'Resume')
                          : context.tr('إيقاف مؤقت', 'Pause'),
                    ),
                    onPressed: () => rec.recorder.state == RecorderState.paused
                        ? rec.recorder.resume()
                        : rec.recorder.pause(),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.stop, size: 18),
                    label: Text(context.tr('إنهاء وحفظ', 'Stop & save')),
                    onPressed: () async {
                      final saved = await rec.stopAndSave();
                      if (context.mounted) {
                        context.toast(
                          saved == null
                              ? context.tr(
                                  'لم يُحفظ تسجيل',
                                  'Nothing was saved',
                                )
                              : context.tr(
                                  'تم الحفظ في التسجيلات',
                                  'Saved to recordings',
                                ),
                        );
                      }
                    },
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
