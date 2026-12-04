import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;

/// Arabic (RTL) and English (LTR) support.
///
/// UI strings are written next to their usage as Arabic/English pairs through
/// [AppContextX.tr]; material/cupertino widgets use Flutter's own localisation
/// delegates so text direction, date pickers and tooltips follow the locale.
class AppLocales {
  AppLocales._();

  static const List<Locale> supported = [Locale('ar'), Locale('en')];

  static const List<LocalizationsDelegate<dynamic>> delegates = [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];

  /// Resolves a stored preference ('ar', 'en' or 'system').
  static Locale resolve(String code, Locale? device) {
    if (code == 'ar' || code == 'en') return Locale(code);
    return device?.languageCode == 'en'
        ? const Locale('en')
        : const Locale('ar');
  }
}

extension AppContextX on BuildContext {
  bool get isAr => Localizations.localeOf(this).languageCode == 'ar';

  /// Picks the Arabic or English variant of a UI string.
  String tr(String ar, String en) => isAr ? ar : en;

  ThemeData get theme => Theme.of(this);
  ColorScheme get cs => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;

  void toast(String message) {
    ScaffoldMessenger.of(this)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
