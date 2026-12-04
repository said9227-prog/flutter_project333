import 'package:material_ui/material_ui.dart';

import '../islamic_knowledge/knowledge_screens.dart';

/// Islamic history overview with approximate dates.
class IslamicHistoryScreen extends StatelessWidget {
  const IslamicHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) => const KnowledgeScreen(
    section: 'history',
    titleAr: 'التاريخ الإسلامي',
    titleEn: 'Islamic history',
    icon: Icons.history_edu,
  );
}
