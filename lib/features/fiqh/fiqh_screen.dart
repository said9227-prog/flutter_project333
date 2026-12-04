import 'package:material_ui/material_ui.dart';

import '../islamic_knowledge/knowledge_screens.dart';

/// Fiqh topics with recognised scholarly differences.
class FiqhScreen extends StatelessWidget {
  const FiqhScreen({super.key});

  @override
  Widget build(BuildContext context) => const KnowledgeScreen(
    section: 'fiqh',
    titleAr: 'الفقه',
    titleEn: 'Fiqh',
    icon: Icons.balance,
  );
}
