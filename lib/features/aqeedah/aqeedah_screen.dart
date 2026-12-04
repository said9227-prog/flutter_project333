import 'package:material_ui/material_ui.dart';

import '../islamic_knowledge/knowledge_screens.dart';

/// Aqeedah: pillars of Islam and Iman, tawheed, names of Allah.
class AqeedahScreen extends StatelessWidget {
  const AqeedahScreen({super.key});

  @override
  Widget build(BuildContext context) => const KnowledgeScreen(
    section: 'aqeedah',
    titleAr: 'العقيدة',
    titleEn: 'Aqeedah',
    icon: Icons.lightbulb_outline,
  );
}
