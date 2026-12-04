import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../app/app_router.dart';
import '../../core/services/playback_service.dart';

/// Always-available mini player: pause/resume and a real Stop button for
/// Quran, radio and recordings. Playback never continues after Stop.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PlaybackService>();
    if (!p.isActive || !p.hasPlayer) return const SizedBox.shrink();
    final route = switch (p.mode) {
      PlaybackMode.quran => Routes.quranPlayer,
      PlaybackMode.radio => Routes.radio,
      _ => Routes.recordings,
    };
    return Material(
      color: context.cs.primaryContainer,
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, route),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              Icon(switch (p.mode) {
                PlaybackMode.quran => Icons.menu_book,
                PlaybackMode.radio => Icons.radio,
                _ => Icons.graphic_eq,
              }, color: context.cs.onPrimaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      p.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleSmall,
                    ),
                    if (p.subtitle.isNotEmpty)
                      Text(
                        p.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall,
                      ),
                  ],
                ),
              ),
              StreamBuilder<PlayerState>(
                stream: p.player.playerStateStream,
                builder: (context, snap) {
                  final playing = snap.data?.playing ?? false;
                  final loading =
                      snap.data?.processingState == ProcessingState.loading ||
                      snap.data?.processingState == ProcessingState.buffering;
                  return loading
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton(
                          tooltip: playing
                              ? context.tr('إيقاف مؤقت', 'Pause')
                              : context.tr('تشغيل', 'Play'),
                          icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                          onPressed: () =>
                              playing ? p.player.pause() : p.player.play(),
                        );
                },
              ),
              IconButton(
                tooltip: context.tr('إيقاف', 'Stop'),
                icon: const Icon(Icons.stop),
                onPressed: p.stop,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
