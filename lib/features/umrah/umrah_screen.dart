import 'package:material_ui/material_ui.dart';

import '../hajj/hajj_screen.dart';

/// Step-by-step Umrah guide (shares the ritual guide widget with Hajj).
class UmrahScreen extends StatelessWidget {
  const UmrahScreen({super.key});

  @override
  Widget build(BuildContext context) => const RitualGuide(kind: 'umrah');
}
