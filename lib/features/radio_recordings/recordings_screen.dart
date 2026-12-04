import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../core/services/playback_service.dart';
import '../../core/utilities/formatters.dart';
import '../../core/widgets/ui.dart';
import 'recording_controller.dart';
import 'stream_recorder.dart';

/// ALOUNI RADIO RECORDINGS: library of saved stream recordings organised by
/// station, with play / share / rename / delete.
class RecordingsScreen extends StatefulWidget {
  const RecordingsScreen({super.key});

  @override
  State<RecordingsScreen> createState() => _RecordingsScreenState();
}

class _RecordingsScreenState extends State<RecordingsScreen> {
  @override
  void initState() {
    super.initState();
    context.read<RecordingController>().load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<RecordingController>();
    final pb = context.watch<PlaybackService>();
    final groups = c.byStation;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('تسجيلات الإذاعة', 'Radio recordings')),
        actions: [
          if (c.recordings.isNotEmpty)
            IconButton(
              tooltip: context.tr('حذف الكل', 'Delete all'),
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () async {
                if (await confirm(
                  context,
                  context.tr(
                    'حذف جميع التسجيلات نهائياً؟',
                    'Permanently delete all recordings?',
                  ),
                )) {
                  await c.deleteAll();
                }
              },
            ),
        ],
      ),
      body: PageList(
        children: [
          if (c.recorder.isRecording)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppCard(
                color: context.cs.errorContainer,
                child: Row(
                  children: [
                    const Icon(Icons.fiber_manual_record, color: Colors.red),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${context.tr('يجري التسجيل', 'Recording')}: ${c.recorder.stationName}\n${formatDuration(c.recorder.elapsed)} · ${formatBytes(c.recorder.bytes)}',
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        c.recorder.state == RecorderState.paused
                            ? Icons.play_arrow
                            : Icons.pause,
                      ),
                      onPressed: () => c.recorder.state == RecorderState.paused
                          ? c.recorder.resume()
                          : c.recorder.pause(),
                    ),
                    IconButton(
                      icon: const Icon(Icons.stop),
                      onPressed: c.stopAndSave,
                    ),
                  ],
                ),
              ),
            ),
          if (c.message != null)
            NoticeBanner(c.message!, kind: NoticeKind.warning),
          NoticeBanner(
            context.tr(
              'تُسجَّل البث الرقمي للمحطة مباشرة (ليس الميكروفون). الملفات خاصة بالتطبيق ولا تُرفع. لا يعمل التسجيل مع كل صيغ البث، واحترم حقوق النشر وسياسة المحطة.',
              'Recordings capture the station\'s digital stream directly (not the microphone). Files are private to the app and never uploaded. Recording does not work with every stream format; respect copyright and station policy.',
            ),
          ),
          if (c.recordings.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 80),
              child: EmptyState(
                icon: Icons.library_music_outlined,
                message: context.tr(
                  'لا توجد تسجيلات. ابدأ التسجيل من شاشة الإذاعة.',
                  'No recordings yet. Start one from the radio screen.',
                ),
              ),
            ),
          for (final entry in groups.entries) ...[
            SectionHeader('${entry.key} (${entry.value.length})'),
            for (final r in entry.value)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(
                    r.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${r.startedAt.toString().substring(0, 16)} · ${formatDuration(r.duration)} · ${formatBytes(r.sizeBytes)} · ${r.format.toUpperCase()}',
                  ),
                  leading: IconButton(
                    icon: Icon(
                      pb.mode == PlaybackMode.recording && pb.title == r.title
                          ? Icons.stop_circle_outlined
                          : Icons.play_circle_outline,
                      size: 32,
                    ),
                    onPressed: () =>
                        pb.mode == PlaybackMode.recording && pb.title == r.title
                        ? pb.stop()
                        : c.play(r),
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'share') {
                        await c.share(r);
                        return;
                      }
                      if (v == 'rename') {
                        final t = await promptText(
                          context,
                          title: context.tr('إعادة تسمية', 'Rename'),
                          initial: r.title,
                        );
                        if (t != null) await c.rename(r, t);
                      }
                      if (v == 'delete' &&
                          context.mounted &&
                          await confirm(
                            context,
                            context.tr(
                              'حذف هذا التسجيل؟',
                              'Delete this recording?',
                            ),
                          )) {
                        await c.delete(r);
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'share',
                        child: Text(context.tr('مشاركة', 'Share')),
                      ),
                      PopupMenuItem(
                        value: 'rename',
                        child: Text(context.tr('إعادة تسمية', 'Rename')),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(context.tr('حذف', 'Delete')),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
