import 'package:alouni_islamic/app/app.dart';
import 'package:alouni_islamic/app/app_services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

Future<AppServices> _services(
  WidgetTester tester,
  Map<String, Object> prefs,
) async {
  final services = (await tester.runAsync(() => makeServices(prefs)))!;
  addTearDown(() async => services.disposeForTest());
  return services;
}

/// Lets real async work (SQLite) finish, then advances animations.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await tester.pump(const Duration(milliseconds: 800));
}

void main() {
  testWidgets('app starts in English (LTR) with five navigation sections', (
    tester,
  ) async {
    final services = await _services(tester, {'locale': 'en'});
    await tester.pumpWidget(AlouniApp(services: services, warmUp: false));
    await _settle(tester);

    expect(find.text('ALOUNI'), findsWidgets);
    for (final label in ['Home', 'Quran', 'Worship', 'Discover', 'More']) {
      expect(find.text(label), findsWidgets, reason: 'missing tab $label');
    }
    final dir = Directionality.of(tester.element(find.byType(NavigationBar)));
    expect(dir, TextDirection.ltr);
  });

  testWidgets('Arabic locale renders right-to-left with Arabic labels', (
    tester,
  ) async {
    final services = await _services(tester, {'locale': 'ar'});
    await tester.pumpWidget(AlouniApp(services: services, warmUp: false));
    await _settle(tester);

    expect(find.text('الرئيسية'), findsWidgets);
    expect(find.text('العبادات'), findsWidgets);
    expect(find.text('اكتشف'), findsWidgets);
    final dir = Directionality.of(tester.element(find.byType(NavigationBar)));
    expect(dir, TextDirection.rtl);
  });

  testWidgets('bottom navigation switches sections and opens a feature', (
    tester,
  ) async {
    final services = await _services(tester, {'locale': 'en'});
    await tester.pumpWidget(AlouniApp(services: services, warmUp: false));
    await _settle(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Worship'),
      ),
    );
    await _settle(tester);
    expect(find.text('Prayer times'), findsWidgets);

    await tester.tap(find.text('Prayer times').first);
    await _settle(tester);
    // No location yet: the screen must ask for one instead of inventing times.
    expect(find.text('Set location'), findsOneWidget);
  });

  testWidgets('theme switching updates the Material theme and is persisted', (
    tester,
  ) async {
    final services = await _services(tester, {'locale': 'en'});
    await tester.pumpWidget(AlouniApp(services: services, warmUp: false));
    await _settle(tester);

    services.settings.setThemeMode(ThemeMode.dark);
    await _settle(tester);
    expect(
      Theme.of(tester.element(find.byType(NavigationBar))).brightness,
      Brightness.dark,
    );

    services.settings.setThemeMode(ThemeMode.light);
    await _settle(tester);
    expect(
      Theme.of(tester.element(find.byType(NavigationBar))).brightness,
      Brightness.light,
    );
    expect(services.prefs.getString('theme_mode'), 'light');
  });

  testWidgets('language switch flips direction at runtime', (tester) async {
    final services = await _services(tester, {'locale': 'en'});
    await tester.pumpWidget(AlouniApp(services: services, warmUp: false));
    await _settle(tester);
    services.settings.setLocaleCode('ar');
    await _settle(tester);
    expect(
      Directionality.of(tester.element(find.byType(NavigationBar))),
      TextDirection.rtl,
    );
    expect(services.prefs.getString('locale'), 'ar');
  });
}
