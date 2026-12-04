import 'package:flutter/widgets.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'app/app.dart';
import 'app/app_services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Background Quran/radio playback with lock-screen and Bluetooth controls.
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.alouni.islamic.audio',
      androidNotificationChannelName: 'ALOUNI audio playback',
      androidNotificationOngoing: true,
    );
  } catch (_) {
    // Audio background support is optional; the app remains fully usable.
  }
  final services = await AppServices.create();
  runApp(AlouniApp(services: services));
}
