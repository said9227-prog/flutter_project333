import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/app_localization.dart';
import '../../quran_audio/quran_audio_controller.dart';
import '../data/quran_repository.dart';
import 'quran_controller.dart';
import 'mushaf_vector_store.dart';

/// Native Flutter page reader inspired by Taratil's printed-Mushaf experience.
class MushafPageScreen extends StatefulWidget {
  const MushafPageScreen({super.key, this.initialPage = 1});
  final int initialPage;

  @override
  State<MushafPageScreen> createState() => _MushafPageScreenState();
}

class _MushafPageScreenState extends State<MushafPageScreen> {
  late final PageController _pageController;
  late final QuranRepository _repository;
  late final QuranController _quran;
  late final QuranAudioController _audio;
  final MushafVectorStore _store = MushafVectorStore();

  late int _page;
  int? _selectedSurah;
  int? _selectedAyah;
  int _downloadedPages = 0;
  int _downloadProgress = 0;
  bool _downloading = false;
  bool _downloadedCountLoading = true;

  @override
  void initState() {
    super.initState();
    _page = widget.initialPage.clamp(1, QuranRepository.pageCount).toInt();
    _pageController = PageController(initialPage: _page - 1);
    _repository = context.read<QuranRepository>();
    _quran = context.read<QuranController>();
    _audio = context.read<QuranAudioController>();
    _audio.addListener(_followAudio);
    _refreshDownloadedCount();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final first = _repository.firstAyahOfPage(_page);
      unawaited(_quran.markRead(first.surah, first.number));
    });
  }

  Future<void> _refreshDownloadedCount() async {
    try {
      final count = await _store.downloadedCount();
      if (!mounted) return;
      setState(() {
        _downloadedPages = count;
        _downloadedCountLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _downloadedCountLoading = false);
    }
  }

  void _followAudio() {
    if (!mounted || !_audio.isActive || _audio.surah < 1 || _audio.ayah < 1) return;
    final targetPage = _repository.ayah(_audio.surah, _audio.ayah).page;
    final changed = targetPage != _page ||
        _selectedSurah != _audio.surah ||
        _selectedAyah != _audio.ayah;
    if (!changed) return;
    _selectedSurah = _audio.surah;
    _selectedAyah = _audio.ayah;
    if (targetPage != _page) {
      _page = targetPage;
      if (_pageController.hasClients) {
        _pageController.animateToPage(
          targetPage - 1,
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeInOut,
        );
      }
    }
    setState(() {});
  }

  Future<void> _onPageChanged(int index) async {
    final page = index + 1;
    setState(() {
      _page = page;
      _selectedSurah = null;
      _selectedAyah = null;
    });
    final first = _repository.firstAyahOfPage(page);
    await _quran.markRead(first.surah, first.number);
  }

  Future<void> _playAyah(int surah, int ayah) async {
    setState(() {
      _selectedSurah = surah;
      _selectedAyah = ayah;
    });
    await _quran.markRead(surah, ayah);
    if (!mounted) return;
    await _audio.playSurah(surah, startAyah: ayah);
  }

  Future<void> _toggleAudio() async {
    final samePage = _audio.isActive &&
        _audio.surah > 0 &&
        _audio.ayah > 0 &&
        _repository.ayah(_audio.surah, _audio.ayah).page == _page;
    if (samePage) {
      _audio.toggle();
      return;
    }
    final first = _repository.firstAyahOfPage(_page);
    await _playAyah(first.surah, first.number);
  }

  Future<void> _openPagePicker() async {
    final controller = TextEditingController(text: '$_page');
    final selected = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('الانتقال إلى صفحة', 'Go to page')),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: InputDecoration(
            hintText: '1–604',
            labelText: context.tr('رقم الصفحة', 'Page number'),
          ),
          onSubmitted: (_) {
            final value = int.tryParse(controller.text.trim());
            if (value != null && value >= 1 && value <= 604) {
              Navigator.pop(dialogContext, value);
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(context.tr('إلغاء', 'Cancel')),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value != null && value >= 1 && value <= 604) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: Text(context.tr('انتقال', 'Go')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (selected != null && mounted && _pageController.hasClients) {
      _pageController.animateToPage(
        selected - 1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _confirmDownloadAll() async {
    if (_downloading) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('تحميل المصحف كاملاً', 'Download full Mushaf')),
        content: Text(context.tr(
          'سيتم تنزيل صفحات المصحف الـ604 وملفات تحديد الآيات إلى ذاكرة التطبيق لاستخدامها دون إنترنت. يفضّل الاتصال بشبكة Wi‑Fi وتوفير مساحة تخزين كافية.',
          'This downloads all 604 Mushaf pages and ayah hit maps into app storage for offline reading. Wi‑Fi and sufficient free storage are recommended.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.tr('لاحقاً', 'Later')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(context.tr('بدء التحميل', 'Start download')),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;

    setState(() {
      _downloading = true;
      _downloadProgress = 0;
    });
    try {
      await _store.downloadAll(
        onProgress: (completed, total) {
          if (mounted) setState(() => _downloadProgress = completed);
        },
      );
      if (!mounted) return;
      setState(() {
        _downloadedPages = MushafVectorStore.pageCount;
        _downloading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr(
          'اكتمل تحميل المصحف ويمكن قراءته دون إنترنت.',
          'The Mushaf is downloaded and available offline.',
        ))),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _downloading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error')),
      );
    }
  }

  @override
  void dispose() {
    _audio.removeListener(_followAudio);
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<QuranAudioController>();
    final firstAyah = _repository.firstAyahOfPage(_page);
    final surah = _repository.surah(firstAyah.surah);
    final isCurrentPagePlaying = audio.isActive &&
        audio.surah > 0 &&
        audio.ayah > 0 &&
        _repository.ayah(audio.surah, audio.ayah).page == _page;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('مصحف المدينة', 'Madinah Mushaf')),
            Text(
              '${surah.nameAr} · ${context.tr('صفحة', 'Page')} $_page / 604',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: context.tr('الانتقال إلى صفحة', 'Go to page'),
            onPressed: _openPagePicker,
            icon: const Icon(Icons.find_in_page_outlined),
          ),
          IconButton(
            tooltip: context.tr('تحميل المصحف كاملاً', 'Download full Mushaf'),
            onPressed: _downloading ? null : _confirmDownloadAll,
            icon: const Icon(Icons.download_for_offline_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_downloading)
            LinearProgressIndicator(
              value: _downloadProgress / MushafVectorStore.pageCount,
            )
          else if (!_downloadedCountLoading)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 5, 16, 0),
              child: Row(
                children: [
                  Icon(Icons.offline_pin_outlined,
                      size: 15, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 6),
                  Text(
                    context.tr(
                      'متاح دون اتصال: $_downloadedPages / 604 صفحة',
                      'Offline pages: $_downloadedPages / 604',
                    ),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ),
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: MushafVectorStore.pageCount,
              onPageChanged: _onPageChanged,
              itemBuilder: (context, index) => MushafPageSurface(
                key: ValueKey<int>(index + 1),
                page: index + 1,
                store: _store,
                selectedSurah: _selectedSurah,
                selectedAyah: _selectedAyah,
                onAyahTap: _playAyah,
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainer,
                border: Border(
                  top: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: context.tr('الصفحة السابقة', 'Previous page'),
                    onPressed: _page > 1
                        ? () => _pageController.previousPage(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOut,
                            )
                        : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${context.tr('الجزء', 'Juz')} ${firstAyah.juz} · ${context.tr('صفحة', 'Page')} $_page',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        Slider(
                          min: 1,
                          max: 604,
                          divisions: 603,
                          value: _page.toDouble(),
                          onChanged: (value) => _pageController.jumpToPage(
                            value.round() - 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: audio.isPlaying && isCurrentPagePlaying
                        ? context.tr('إيقاف مؤقت', 'Pause')
                        : context.tr('تشغيل من الصفحة', 'Play from page'),
                    onPressed: _toggleAudio,
                    icon: Icon(
                      audio.isPlaying && isCurrentPagePlaying
                          ? Icons.pause_circle_filled
                          : Icons.play_circle_fill,
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('الصفحة التالية', 'Next page'),
                    onPressed: _page < 604
                        ? () => _pageController.nextPage(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOut,
                            )
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
          ),
          if (_downloading)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text(
                '${context.tr('تم تنزيل', 'Downloaded')} $_downloadProgress / 604',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
        ],
      ),
    );
  }
}

class MushafPageSurface extends StatefulWidget {
  const MushafPageSurface({
    super.key,
    required this.page,
    required this.store,
    required this.onAyahTap,
    this.selectedSurah,
    this.selectedAyah,
  });
  final int page;
  final MushafVectorStore store;
  final int? selectedSurah;
  final int? selectedAyah;
  final Future<void> Function(int surah, int ayah) onAyahTap;

  @override
  State<MushafPageSurface> createState() => _MushafPageSurfaceState();
}

class _MushafPageSurfaceState extends State<MushafPageSurface> {
  late Future<MushafPageBundle> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.store.loadPage(widget.page);
  }

  @override
  void didUpdateWidget(covariant MushafPageSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page || oldWidget.store != widget.store) {
      _future = widget.store.loadPage(widget.page);
    }
  }

  void _handleTap(MushafPageBundle bundle, Size size, Offset position) {
    for (final region in bundle.regions.reversed) {
      if (region.toPath(bundle.viewBox, size).contains(position)) {
        unawaited(widget.onAyahTap(region.surah, region.ayah));
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MushafPageBundle>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 38),
                  const SizedBox(height: 12),
                  Text(
                    context.tr(
                      'تعذر تحميل صفحة المصحف. تحقق من اتصال الإنترنت ثم أعد المحاولة.',
                      'Could not load this Mushaf page. Check your connection and retry.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => setState(
                      () => _future = widget.store.loadPage(widget.page),
                    ),
                    icon: const Icon(Icons.refresh),
                    label: Text(context.tr('إعادة المحاولة', 'Retry')),
                  ),
                ],
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final bundle = snapshot.data!;
        return LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = math.max(100.0, constraints.maxWidth - 20);
            final maxHeight = math.max(100.0, constraints.maxHeight - 20);
            final width = math.min(
              maxWidth,
              maxHeight * bundle.viewBox.width / bundle.viewBox.height,
            );
            final height = width * bundle.viewBox.height / bundle.viewBox.width;
            final size = Size(width, height);

            return Center(
              child: SizedBox.fromSize(
                size: size,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFDF6),
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        SvgPicture.file(
                          bundle.svgFile,
                          fit: BoxFit.fill,
                          placeholderBuilder: (_) => const Center(
                            child: CircularProgressIndicator(),
                          ),
                        ),
                        CustomPaint(
                          painter: _AyahHighlightPainter(
                            bundle: bundle,
                            selectedSurah: widget.selectedSurah,
                            selectedAyah: widget.selectedAyah,
                          ),
                        ),
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapUp: (details) => _handleTap(
                              bundle, size, details.localPosition,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _AyahHighlightPainter extends CustomPainter {
  const _AyahHighlightPainter({
    required this.bundle,
    required this.selectedSurah,
    required this.selectedAyah,
  });
  final MushafPageBundle bundle;
  final int? selectedSurah;
  final int? selectedAyah;

  @override
  void paint(Canvas canvas, Size size) {
    if (selectedSurah == null || selectedAyah == null) return;
    final fill = Paint()
      ..color = const Color(0x5530A46C)
      ..style = PaintingStyle.fill;
    final border = Paint()
      ..color = const Color(0xCC18845A)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    for (final region in bundle.regions) {
      if (region.surah != selectedSurah || region.ayah != selectedAyah) continue;
      final path = region.toPath(bundle.viewBox, size);
      canvas.drawPath(path, fill);
      canvas.drawPath(path, border);
    }
  }

  @override
  bool shouldRepaint(covariant _AyahHighlightPainter oldDelegate) =>
      oldDelegate.bundle != bundle ||
      oldDelegate.selectedSurah != selectedSurah ||
      oldDelegate.selectedAyah != selectedAyah;
}
