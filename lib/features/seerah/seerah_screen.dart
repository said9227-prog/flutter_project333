import 'package:material_ui/material_ui.dart';

import '../islamic_knowledge/knowledge_screens.dart';

/// Seerah of Prophet Muhammad (peace be upon him), companions and caliphs.
class SeerahScreen extends StatelessWidget {
  const SeerahScreen({super.key});

  @override
  Widget build(BuildContext context) => const KnowledgeScreen(
    section: 'seerah',
    titleAr: 'السيرة النبوية',
    titleEn: 'Seerah',
    icon: Icons.auto_stories,
  );
}
