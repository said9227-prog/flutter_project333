import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/app_localization.dart';
import '../../../core/utilities/arabic_text.dart';
import '../../../core/widgets/ui.dart';
import '../../quran_audio/quran_audio_controller.dart';
import '../../quran_audio/reciters.dart';
import '../../quran_tafsir/ayah_details_sheet.dart';
import '../../settings/settings_controller.dart';
import '../data/quran_repository.dart';
import '../domain/quran_models.dart';
import 'quran_controller.dart';

/// Verse-by-verse reader. The ayah that is currently being recited is
/// highlighted and scrolled into view; the last reading position is saved.
class SurahReaderScreen extends StatefulWidget {
  const SurahReaderScreen({super.key, required this.surah, this.startAyah, this.showAyahDetailsOnOpen = false});

  final int surah;
  final int? startAyah;
  final bool showAyahDetailsOnOpen;

  @override
  State<SurahReaderScreen> createState() => _SurahReaderScreenState();
}

class _SurahReaderScreenState extends State<SurahReaderScreen> {
  final ScrollController _scroll = ScrollController();
  late final Map<int, GlobalKey> _keys;
  late final QuranAudioController _audio;
  late final QuranController _quran;
  int _lastScrolledAyah = 0;
  int _visibleAyah = 1;
  Future<List<String>>? _translation;

  @override
  void initState() {
    super.initState();
    final repo = context.read<QuranRepository>();
    _keys = {
      for (var i = 1; i <= repo.surah(widget.surah).ayahCount; i++)
        i: GlobalKey(),
    };
    _audio = context.read<QuranAudioController>();
    _quran = context.read<QuranController>();
    _translation = repo.translation(widget.surah);
    _audio.addListener(_followAudio);
    _scroll.addListener(_trackVisibleAyah);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final a = widget.startAyah;
      if (a == null) return;
      await Future<void>.delayed(const Duration(milliseconds: 180));
      if (!mounted) return;
      _jumpTo(a);
      if (widget.showAyahDetailsOnOpen) {
        await Future<void>.delayed(const Duration(milliseconds: 420));
        if (mounted) showAyahDetails(context, widget.surah, a);
      }
    });
  }

  void _jumpTo(int ayah) {
    final ctx = _keys[ayah]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        alignment: 0.1,
      );
    }
  }

  void _followAudio() {
    if (_audio.isActive &&
        _audio.surah == widget.surah &&
        _audio.ayah > 0 &&
        _audio.ayah != _lastScrolledAyah) {
      _lastScrolledAyah = _audio.ayah;
      _jumpTo(_audio.ayah);
    }
  }

  /// Resolve the actual first visible ayah from its rendered position.
  /// This avoids estimating an ayah from scroll percentage when tile heights
  /// differ because of long verses, font scaling, or translations.
  void _trackVisibleAyah() {
    if (!mounted || !_scroll.hasClients) return;
    final viewportTop = MediaQuery.of(context).padding.top + kToolbarHeight;
    for (var number = 1; number <= _keys.length; number++) {
      final tileContext = _keys[number]?.currentContext;
      final renderObject = tileContext?.findRenderObject();
      if (renderObject is! RenderBox || !renderObject.hasSize) continue;
      final top = renderObject.localToGlobal(Offset.zero).dy;
      final bottom = top + renderObject.size.height;
      if (bottom > viewportTop) {
        _visibleAyah = number;
        return;
      }
    }
  }

  @override
  void dispose() {
    _audio.removeListener(_followAudio);
    _scroll.removeListener(_trackVisibleAyah);
    _quran.markRead(widget.surah, _visibleAyah);
    _scroll.dispose();
    super.dispose();
  }

  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Consumer<SettingsController>(
        builder: (ctx, s, _) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(context.tr('حجم الخط', 'Font size')),
              Slider(
                min: 20,
                max: 48,
                divisions: 14,
                value: s.quranFontSize,
                onChanged: s.setQuranFontSize,
              ),
              SwitchListTile(
                title: Text(context.tr('إظهار الترجمة', 'Show translation')),
                value: s.showTranslation,
                onChanged: s.setShowTranslation,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<QuranRepository>();
    final settings = context.watch<SettingsController>();
    final quran = context.watch<QuranController>();
    final audio = context.watch<QuranAudioController>();
    final surah = repo.surah(widget.surah);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr(surah.nameAr, surah.nameEn)),
        actions: [
          IconButton(
            tooltip: context.tr('استماع للسورة', 'Play surah'),
            icon: Icon(
              audio.isPlaying && audio.surah == surah.number
                  ? Icons.pause_circle_outline
                  : Icons.play_circle_outline,
            ),
            onPressed: () {
              if (audio.isActive && audio.surah == surah.number) {
                audio.toggle();
              } else {
                audio.playSurah(surah.number, startAyah: widget.startAyah ?? 1);
              }
            },
          ),
          PopupMenuButton<String>(
            tooltip: context.tr('اختيار القارئ', 'Choose reciter'),
            icon: const Icon(Icons.record_voice_over_outlined),
            onSelected: (id) => _audio.setReciter(Reciters.byId(id)),
            itemBuilder: (_) => [
              for (final r in Reciters.all)
                PopupMenuItem<String>(
                  value: r.id,
                  child: Text(context.tr(r.nameAr, r.nameEn)),
                ),
            ],
          ),
          IconButton(
            tooltip: context.tr('إعدادات القراءة', 'Reading settings'),
            icon: const Icon(Icons.text_fields),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: FutureBuilder<List<String>>(
        future: _translation,
        builder: (context, snap) {
          final translations = snap.data;
          return SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              _SurahHeader(
                surah: surah,
                bismillah: repo.bismillah,
                fontSize: settings.quranFontSize,
              ),
              for (final a in surah.ayahs)
                _AyahTile(
                  key: _keys[a.number],
                  ayah: a,
                  text: repo.displayText(a),
                  translation: settings.showTranslation && translations != null
                      ? translations[a.number - 1]
                      : null,
                  fontSize: settings.quranFontSize,
                  playing:
                      audio.isActive &&
                      audio.surah == a.surah &&
                      audio.ayah == a.number,
                  bookmarked: quran.isBookmarked(a.surah, a.number),
                  onTap: () {
                    quran.markRead(a.surah, a.number);
                    showAyahDetails(context, a.surah, a.number);
                  },
                  onPlay: () => audio.playSurah(a.surah, startAyah: a.number),
                  onBookmark: () => quran.toggleBookmark(a.surah, a.number),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SurahHeader extends StatelessWidget {
  const _SurahHeader({
    required this.surah,
    required this.bismillah,
    required this.fontSize,
  });
  final Surah surah;
  final String bismillah;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        HeroPanel(
          child: Column(
            children: [
              Text(
                surah.nameAr,
                style: const TextStyle(
                  fontFamily: 'AmiriQuran',
                  fontSize: 32,
                  color: Colors.white,
                ),
              ),
              Text(
                '${surah.nameEn} · ${surah.translation}',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 4),
              Text(
                '${surah.isMeccan ? context.tr('مكية', 'Meccan') : context.tr('مدنية', 'Medinan')} · ${surah.ayahCount} ${context.tr('آية', 'ayahs')}',
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
        if (surah.hasSeparateBismillah)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              bismillah,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: 'AmiriQuran',
                fontSize: fontSize,
                color: context.cs.primary,
              ),
            ),
          ),
      ],
    );
  }
}

class _AyahTile extends StatelessWidget {
  const _AyahTile({
    super.key,
    required this.ayah,
    required this.text,
    required this.translation,
    required this.fontSize,
    required this.playing,
    required this.bookmarked,
    required this.onTap,
    required this.onPlay,
    required this.onBookmark,
  });

  final Ayah ayah;
  final String text;
  final String? translation;
  final double fontSize;
  final bool playing;
  final bool bookmarked;
  final VoidCallback onTap;
  final VoidCallback onPlay;
  final VoidCallback onBookmark;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: playing ? cs.primaryContainer : null,
        borderRadius: BorderRadius.circular(16),
        border: Border(
          bottom: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.4)),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: text),
                    TextSpan(
                      text:
                          ' \uFD3F${ArabicText.toArabicDigits('${ayah.number}')}\uFD3E ',
                      style: TextStyle(
                        color: cs.tertiary,
                        fontSize: fontSize * 0.8,
                      ),
                    ),
                  ],
                ),
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.justify,
                style: TextStyle(
                  fontFamily: 'AmiriQuran',
                  fontSize: fontSize,
                  height: 2.0,
                ),
              ),
              if (translation != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      translation!,
                      style: context.text.bodyMedium?.copyWith(
                        color: cs.onSurfaceVariant,
                        height: 1.6,
                      ),
                    ),
                  ),
                ),
              Row(
                children: [
                  if (ayah.sajda)
                    Icon(Icons.arrow_downward, size: 16, color: cs.tertiary),
                  const Spacer(),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    iconSize: 20,
                    icon: const Icon(Icons.play_arrow_outlined),
                    onPressed: onPlay,
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    iconSize: 20,
                    icon: Icon(
                      bookmarked ? Icons.bookmark : Icons.bookmark_border,
                      color: bookmarked ? cs.tertiary : null,
                    ),
                    onPressed: onBookmark,
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    iconSize: 20,
                    icon: const Icon(Icons.more_horiz),
                    onPressed: onTap,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
