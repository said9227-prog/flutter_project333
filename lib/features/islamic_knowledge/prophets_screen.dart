import 'package:material_ui/material_ui.dart';

import 'knowledge_screens.dart';

/// Stories of the prophets, summarised from Quranic references.
class ProphetsScreen extends StatelessWidget {
  const ProphetsScreen({super.key});

  @override
  Widget build(BuildContext context) => const KnowledgeScreen(
    section: 'prophets',
    titleAr: 'قصص الأنبياء',
    titleEn: 'Stories of the prophets',
    icon: Icons.menu_book_outlined,
  );
}
