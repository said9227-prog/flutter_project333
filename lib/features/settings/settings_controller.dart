import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/storage/prefs_store.dart';

/// User-facing preferences (theme, language, text size, privacy switches).
/// Changes are persisted immediately and notify listeners.
class SettingsController extends ChangeNotifier {
  SettingsController(this._prefs) {
    _themeMode = switch (_prefs.getString(PrefKeys.themeMode)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    _localeCode = _prefs.getString(PrefKeys.locale) ?? 'system';
    _textScale = _prefs.getDouble(PrefKeys.textScale, defaultValue: 1.0);
    _quranFontSize = _prefs.getDouble(PrefKeys.quranFontSize, defaultValue: 28);
    _showTranslation = _prefs.getBool(
      PrefKeys.showTranslation,
      defaultValue: true,
    );
    _tafsirEdition = _prefs.getString(PrefKeys.tafsirEdition) ?? 'muyassar';
    _allowOnlinePrayer = _prefs.getBool(
      PrefKeys.allowOnlinePrayer,
      defaultValue: true,
    );
    _allowOnlineContent = _prefs.getBool(
      PrefKeys.allowOnlineContent,
      defaultValue: true,
    );
    _smartTravel = _prefs.getBool(PrefKeys.smartTravel, defaultValue: false);
    _adhanFileInstalled = _prefs.getBool(PrefKeys.adhanFileInstalled);
    _use24h = _prefs.getBool('use_24h', defaultValue: true);
  }

  final PrefsStore _prefs;

  late ThemeMode _themeMode;
  late String _localeCode;
  late double _textScale;
  late double _quranFontSize;
  late bool _showTranslation;
  late String _tafsirEdition;
  late bool _allowOnlinePrayer;
  late bool _allowOnlineContent;
  late bool _smartTravel;
  late bool _adhanFileInstalled;
  late bool _use24h;

  ThemeMode get themeMode => _themeMode;
  String get localeCode => _localeCode;
  double get textScale => _textScale;
  double get quranFontSize => _quranFontSize;
  bool get showTranslation => _showTranslation;
  String get tafsirEdition => _tafsirEdition;
  bool get allowOnlinePrayer => _allowOnlinePrayer;
  bool get allowOnlineContent => _allowOnlineContent;
  bool get smartTravel => _smartTravel;
  bool get adhanFileInstalled => _adhanFileInstalled;
  bool get use24h => _use24h;

  Locale get locale => switch (_localeCode) {
    'ar' => const Locale('ar'),
    'en' => const Locale('en'),
    _ =>
      WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'en'
          ? const Locale('en')
          : const Locale('ar'),
  };

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    _prefs.setString(PrefKeys.themeMode, mode.name);
    notifyListeners();
  }

  void setLocaleCode(String code) {
    _localeCode = code;
    _prefs.setString(PrefKeys.locale, code);
    notifyListeners();
  }

  void setTextScale(double v) {
    _textScale = v.clamp(0.8, 1.6);
    _prefs.setDouble(PrefKeys.textScale, _textScale);
    notifyListeners();
  }

  void setQuranFontSize(double v) {
    _quranFontSize = v.clamp(20, 48);
    _prefs.setDouble(PrefKeys.quranFontSize, _quranFontSize);
    notifyListeners();
  }

  void setShowTranslation(bool v) {
    _showTranslation = v;
    _prefs.setBool(PrefKeys.showTranslation, v);
    notifyListeners();
  }

  void setTafsirEdition(String v) {
    _tafsirEdition = v;
    _prefs.setString(PrefKeys.tafsirEdition, v);
    notifyListeners();
  }

  void setAllowOnlinePrayer(bool v) {
    _allowOnlinePrayer = v;
    _prefs.setBool(PrefKeys.allowOnlinePrayer, v);
    notifyListeners();
  }

  void setAllowOnlineContent(bool v) {
    _allowOnlineContent = v;
    _prefs.setBool(PrefKeys.allowOnlineContent, v);
    notifyListeners();
  }

  void setSmartTravel(bool v) {
    _smartTravel = v;
    _prefs.setBool(PrefKeys.smartTravel, v);
    notifyListeners();
  }

  void setAdhanFileInstalled(bool v) {
    _adhanFileInstalled = v;
    _prefs.setBool(PrefKeys.adhanFileInstalled, v);
    notifyListeners();
  }

  void setUse24h(bool v) {
    _use24h = v;
    _prefs.setBool('use_24h', v);
    notifyListeners();
  }
}
