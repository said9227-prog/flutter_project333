import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../features/home/main_shell.dart';
import '../features/settings/settings_controller.dart';
import 'app_localization.dart';
import 'app_router.dart';
import 'app_services.dart';
import 'app_theme.dart';

/// Root widget: theme, locale (RTL/LTR), text scaling, routing and lifecycle.
class AlouniApp extends StatefulWidget {
  const AlouniApp({super.key, required this.services, this.warmUp = true});

  final AppServices services;
  final bool warmUp;

  @override
  State<AlouniApp> createState() => _AlouniAppState();
}

class _AlouniAppState extends State<AlouniApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.warmUp) {
      widget.services.warmUp();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.warmUp) {
      final p = widget.services.prayer;
      p.refreshIfDayChanged();
      // Smart travel + re-plan alarms (covers time-zone/DST/permission changes).
      p.checkTravel().then((_) => p.reschedule());
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: widget.services.providers,
      child: Consumer<SettingsController>(
        builder: (context, settings, _) => MaterialApp(
          title: 'ALOUNI ISLAMIC',
          debugShowCheckedModeBanner: false,
          navigatorKey: AppRouter.navigatorKey,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: settings.themeMode,
          locale: settings.locale,
          supportedLocales: AppLocales.supported,
          localizationsDelegates: AppLocales.delegates,
          onGenerateRoute: AppRouter.generate,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(settings.textScale)),
            child: child!,
          ),
          home: const MainShell(),
        ),
      ),
    );
  }
}
