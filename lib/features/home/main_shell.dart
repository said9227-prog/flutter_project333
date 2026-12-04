import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_features.dart';
import '../../app/app_localization.dart';
import '../../app/app_router.dart';
import '../../core/utilities/formatters.dart';
import '../../core/widgets/ui.dart';
import '../quran/presentation/quran_home_screen.dart';
import '../quran_audio/mini_player.dart';
import '../radio_recordings/recording_controller.dart';
import '../radio_recordings/stream_recorder.dart';
import 'home_screen.dart';

/// Five-section bottom navigation: Home, Quran, Worship, Discover, More.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final rec = context.watch<RecordingController>();
    final pages = <Widget>[
      const HomeScreen(),
      const QuranHomeScreen(),
      const FeatureHub(
        group: FeatureGroup.worship,
        titleAr: 'العبادات',
        titleEn: 'Worship',
        onOpenAll: null,
      ),
      const FeatureHub(
        group: FeatureGroup.discover,
        titleAr: 'اكتشف',
        titleEn: 'Discover',
        onOpenAll: null,
      ),
      const FeatureHub(
        group: FeatureGroup.more,
        titleAr: 'المزيد',
        titleEn: 'More',
        onOpenAll: null,
      ),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (rec.recorder.isRecording)
            Material(
              color: context.cs.errorContainer,
              child: ListTile(
                dense: true,
                leading: const Icon(
                  Icons.fiber_manual_record,
                  color: Colors.red,
                ),
                title: Text(
                  '${context.tr('يجري التسجيل', 'Recording')}: ${rec.recorder.stationName}',
                ),
                subtitle: Text(
                  '${formatDuration(rec.recorder.elapsed)} · ${formatBytes(rec.recorder.bytes)}${rec.recorder.state == RecorderState.paused ? ' · ${context.tr('متوقف مؤقتاً', 'paused')}' : ''}',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.stop),
                  onPressed: rec.stopAndSave,
                ),
                onTap: () => Navigator.pushNamed(context, Routes.recordings),
              ),
            ),
          const MiniPlayer(),
          NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.home_outlined),
                selectedIcon: const Icon(Icons.home),
                label: context.tr('الرئيسية', 'Home'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.menu_book_outlined),
                selectedIcon: const Icon(Icons.menu_book),
                label: context.tr('القرآن', 'Quran'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.mosque_outlined),
                selectedIcon: const Icon(Icons.mosque),
                label: context.tr('العبادات', 'Worship'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.explore_outlined),
                selectedIcon: const Icon(Icons.explore),
                label: context.tr('اكتشف', 'Discover'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.more_horiz),
                selectedIcon: const Icon(Icons.more_horiz),
                label: context.tr('المزيد', 'More'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A grid of the features that belong to one navigation section.
class FeatureHub extends StatelessWidget {
  const FeatureHub({
    super.key,
    required this.group,
    required this.titleAr,
    required this.titleEn,
    this.onOpenAll,
  });

  final FeatureGroup group;
  final String titleAr;
  final String titleEn;
  final VoidCallback? onOpenAll;

  @override
  Widget build(BuildContext context) {
    final items = appFeatures.where((f) => f.group == group).toList();
    return Scaffold(
      appBar: AppBar(title: Text(context.tr(titleAr, titleEn))),
      body: GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 180,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.15,
        ),
        itemCount: items.length,
        itemBuilder: (context, i) => FeatureTile(feature: items[i]),
      ),
    );
  }
}

class FeatureTile extends StatelessWidget {
  const FeatureTile({super.key, required this.feature});
  final AppFeature feature;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => Navigator.pushNamed(context, feature.route),
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: context.cs.primaryContainer,
            child: Icon(feature.icon, color: context.cs.primary),
          ),
          const SizedBox(height: 10),
          Text(
            context.tr(feature.ar, feature.en),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelLarge,
          ),
        ],
      ),
    );
  }
}
