import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/app_localization.dart';
import '../../quran_audio/quran_audio_controller.dart';
import '../../quran_tafsir/ayah_details_sheet.dart';
import '../data/quran_repository.dart';
import 'quran_controller.dart';
import 'mushaf_page_store.dart';

/// Authentic scanned-page reader. Quran text is used only for navigation;
/// the printed page itself is displayed as its original image.
class MushafPageScreen extends StatefulWidget {
  const MushafPageScreen({super.key, this.initialPage = 1});
  final int initialPage;

  @override
  State<MushafPageScreen> createState() => _MushafPageScreenState();
}

class _MushafPageScreenState extends State<MushafPageScreen> {
  late final PageController _controller =
      PageController(initialPage: widget.initialPage.clamp(1, 604) - 1);
  final _store = MushafPageStore();
  final Map<int, Future<File>> _files = {};
  late int _page = widget.initialPage.clamp(1, 604);
  bool _allBusy = false;
  QuranAudioController? _boundAudio;
  int? _lastFollowedPage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final audio = context.read<QuranAudioController>();
    if (!identical(_boundAudio, audio)) {
      _boundAudio?.removeListener(_followAudio);
      _boundAudio = audio;
      audio.addListener(_followAudio);
      _followAudio();
    }
  }

  /// Keep the authentic 604-page image reader aligned with the currently
  /// recited ayah. Page numbers come from the bundled Uthmani Quran metadata.
  void _followAudio() {
    final audio = _boundAudio;
    if (!mounted || audio == null || !audio.isActive ||
        audio.surah < 1 || audio.ayah < 1) return;
    final repo = context.read<QuranRepository>();
    final targetPage = repo.ayah(audio.surah, audio.ayah).page;
    if (targetPage == _lastFollowedPage && targetPage == _page) return;
    _lastFollowedPage = targetPage;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _boundAudio != audio || !audio.isActive) return;
      if (targetPage != _page) {
        _controller.animateToPage(
          targetPage - 1,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeInOut,
        );
      }
    });
  }
  int _progress = 0;
  String? _error;

  Future<File> _load(int page) =>
      _files.putIfAbsent(page, () => _store.ensurePage(page));

  Future<void> _saveCurrent() async {
    try {
      await _load(_page);
      if (mounted) context.toast(context.tr('تم حفظ الصفحة دون إنترنت', 'Page saved for offline reading'));
    } catch (e) {
      if (mounted) context.toast(e.toString());
    }
  }

  Future<void> _saveAll() async {
    if (_allBusy) return;
    setState(() { _allBusy = true; _error = null; });
    try {
      _progress = await _store.downloadedCount();
      await _store.downloadAll(onProgress: (done, total) {
        if (mounted) setState(() => _progress = done);
      });
      if (mounted) context.toast(context.tr('اكتمل تنزيل صفحات المصحف الـ604', 'All 604 Mushaf pages downloaded'));
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _allBusy = false);
    }
  }

  Future<void> _goToPage() async {
    final input = TextEditingController(text: '$_page');
    final selected = await showDialog<int>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(context.tr('انتقال إلى صفحة', 'Go to page')),
        content: TextField(controller: input, autofocus: true, keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: '1–604')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text(context.tr('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () {
            final n = int.tryParse(input.text);
            if (n != null && n >= 1 && n <= 604) Navigator.pop(d, n);
          }, child: Text(context.tr('انتقال', 'Go'))),
        ],
      ),
    );
    input.dispose();
    if (selected != null && mounted) _controller.jumpToPage(selected - 1);
  }

  Future<void> _selectAyah() async {
    final repo = context.read<QuranRepository>();
    final list = repo.pageAyahs(_page);
    final chosen = await showModalBottomSheet<dynamic>(
      context: context,
      isScrollControlled: true,
      builder: (d) => SafeArea(
        child: SizedBox(height: MediaQuery.sizeOf(d).height * .72,
          child: ListView(children: [
            ListTile(title: Text(context.tr('آيات الصفحة — اختر آية للتلاوة', 'Verses on this page — choose one to play'))),
            for (final a in list)
              ListTile(
                title: Text('${repo.surah(a.surah).nameAr} • ${a.number}', textDirection: TextDirection.rtl),
                subtitle: Text(repo.displayText(a), maxLines: 2, overflow: TextOverflow.ellipsis, textDirection: TextDirection.rtl),
                onTap: () => Navigator.pop(d, a),
                onLongPress: () => showAyahDetails(context, a.surah, a.number),
              ),
          ]),
        ),
      ),
    );
    if (chosen != null && mounted) {
      await context.read<QuranAudioController>().playAyah(chosen.surah, chosen.number);
      showAyahDetails(context, chosen.surah, chosen.number);
    }
  }

  @override
  void dispose() {
    _boundAudio?.removeListener(_followAudio);
    final first = context.read<QuranRepository>().pageAyahs(_page).firstOrNull;
    if (first != null) context.read<QuranController>().markRead(first.surah, first.number);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<QuranRepository>();
    final audio = context.watch<QuranAudioController>();
    final verses = repo.pageAyahs(_page);
    final first = verses.isEmpty ? null : verses.first;
    final last = verses.isEmpty ? null : verses.last;
    return Scaffold(
      appBar: AppBar(
        title: Text('${context.tr('مصحف المدينة', 'Madinah Mushaf')} • $_page / 604'),
        actions: [
          IconButton(tooltip: context.tr('حفظ الصفحة', 'Save page offline'),
            onPressed: _saveCurrent, icon: const Icon(Icons.download_for_offline_outlined)),
          IconButton(tooltip: context.tr('انتقال إلى صفحة', 'Go to page'),
            onPressed: _goToPage, icon: const Icon(Icons.find_in_page_outlined)),
          PopupMenuButton<String>(
            tooltip: context.tr('تنزيل المصحف كاملاً', 'Download full Mushaf'),
            onSelected: (v) { if (v == 'all') _saveAll(); },
            itemBuilder: (_) => [PopupMenuItem(value: 'all',
              child: Text(context.tr('تنزيل جميع الصفحات (604)', 'Download all 604 pages')))],
          ),
        ],
      ),
      body: Column(children: [
        if (_allBusy) LinearProgressIndicator(value: _progress / 604),
        if (_allBusy) Padding(padding: const EdgeInsets.all(6),
          child: Text('${context.tr('الصفحات المحفوظة', 'Pages downloaded')}: $_progress / 604')),
        if (_error != null) MaterialBanner(content: Text(_error!),
          actions: [TextButton(onPressed: () => setState(() => _error = null), child: const Text('OK'))]),
        Expanded(child: PageView.builder(
          controller: _controller,
          itemCount: 604,
          onPageChanged: (i) => setState(() => _page = i + 1),
          itemBuilder: (context, index) {
            final p = index + 1;
            return FutureBuilder<File>(
              future: _load(p),
              builder: (context, snapshot) {
                if (snapshot.hasError) return Center(child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.cloud_off, size: 42),
                    Text(context.tr('لم تُحمّل صورة الصفحة. اتصل بالإنترنت ثم أعد المحاولة.', 'Page image not available. Connect and retry.')),
                    FilledButton.icon(onPressed: () => setState(() => _files.remove(p)),
                      icon: const Icon(Icons.refresh), label: Text(context.tr('إعادة المحاولة', 'Retry'))),
                  ]),
                ));
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                return ColoredBox(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF17231D)
                      : const Color(0xFFF8F3E6),
                  child: InteractiveViewer(
                    minScale: 1,
                    maxScale: 4,
                    child: Center(
                      child: Image.file(
                        snapshot.data!,
                        fit: BoxFit.contain,
                        width: double.infinity,
                        height: double.infinity,
                        cacheWidth: 1000,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (context, error, stack) {
                          return Center(
                            child: Text(context.tr(
                              'الصورة تالفة؛ أعد تنزيل الصفحة.',
                              'Image corrupt; download page again.',
                            )),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            );
          },
        )),
        Container(width: double.infinity, padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
          color: context.cs.surfaceContainer,
          child: Column(children: [
            Text(first == null ? '' : '${repo.surah(first.surah).nameAr} • ${context.tr('الجزء', 'Juz')} ${first.juz}',
              style: context.text.labelMedium),
            if (audio.isActive && audio.surah > 0 && audio.ayah > 0)
              Material(
                color: context.cs.primaryContainer,
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.graphic_eq, size: 18, color: context.cs.onPrimaryContainer),
                      const SizedBox(width: 7),
                      Text(
                        '${context.tr('يتلو الآن', 'Now reciting')}: ${repo.surah(audio.surah).nameAr} • ${audio.ayah}',
                        style: TextStyle(color: context.cs.onPrimaryContainer, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              IconButton(onPressed: _page > 1 ? () => _controller.previousPage(duration: const Duration(milliseconds: 220), curve: Curves.easeOut) : null,
                icon: const Icon(Icons.chevron_left)),
              Text(first == null ? '$_page' : '${first.surah}:${first.number} — ${last!.surah}:${last.number}'),
              IconButton(onPressed: _page < 604 ? () => _controller.nextPage(duration: const Duration(milliseconds: 220), curve: Curves.easeOut) : null,
                icon: const Icon(Icons.chevron_right)),
              IconButton(tooltip: context.tr('اختيار آية', 'Select ayah'), onPressed: _selectAyah,
                icon: const Icon(Icons.format_list_numbered)),
            ]),
          ]),
        ),
      ]),
    );
  }
}
