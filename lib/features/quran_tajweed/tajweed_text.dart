import 'package:material_ui/material_ui.dart';

/// One tajweed rule class as emitted by the Quran.com tajweed markup.
class TajweedRule {
  const TajweedRule(this.cls, this.ar, this.en, this.color);
  final String cls;
  final String ar;
  final String en;
  final Color color;
}

class TajweedRules {
  TajweedRules._();

  static const List<TajweedRule> all = [
    TajweedRule(
      'ham_wasl',
      'همزة الوصل',
      'Hamzat al-wasl (not pronounced when joined)',
      Color(0xFF8E8E8E),
    ),
    TajweedRule('slnt', 'حرف لا يُنطق', 'Silent letter', Color(0xFF8E8E8E)),
    TajweedRule(
      'laam_shamsiyah',
      'اللام الشمسية',
      'Solar lam (assimilated)',
      Color(0xFF8E8E8E),
    ),
    TajweedRule(
      'madda_normal',
      'مد طبيعي (حركتان)',
      'Natural madd (2 counts)',
      Color(0xFFE08A1E),
    ),
    TajweedRule(
      'madda_permissible',
      'مد جائز (2-4-6)',
      'Permissible madd (2, 4 or 6 counts)',
      Color(0xFFD97B2B),
    ),
    TajweedRule(
      'madda_obligatory',
      'مد واجب متصل (4-5)',
      'Obligatory connected madd (4-5 counts)',
      Color(0xFFC0392B),
    ),
    TajweedRule(
      'madda_necessary',
      'مد لازم (6 حركات)',
      'Necessary madd (6 counts)',
      Color(0xFFA32116),
    ),
    TajweedRule('qalqalah', 'قلقلة', 'Qalqalah (echo)', Color(0xFF2E86DE)),
    TajweedRule(
      'ikhfa_shafawi',
      'إخفاء شفوي',
      'Ikhfa shafawi (labial concealment)',
      Color(0xFFD35BA3),
    ),
    TajweedRule('ikhfa', 'إخفاء', 'Ikhfa (concealment)', Color(0xFFB54A8A)),
    TajweedRule(
      'idgham_shafawi',
      'إدغام شفوي',
      'Idgham shafawi (labial merging)',
      Color(0xFF27AE60),
    ),
    TajweedRule('iqlab', 'إقلاب', 'Iqlab (conversion)', Color(0xFF16A0A0)),
    TajweedRule(
      'idgham_ghunnah',
      'إدغام بغنة',
      'Idgham with ghunnah',
      Color(0xFF1E9E57),
    ),
    TajweedRule(
      'idgham_wo_ghunnah',
      'إدغام بلا غنة',
      'Idgham without ghunnah',
      Color(0xFF3FA66B),
    ),
    TajweedRule(
      'idgham_mutajanisayn',
      'إدغام متجانسين',
      'Idgham mutajanisayn',
      Color(0xFF4DB27A),
    ),
    TajweedRule(
      'idgham_mutaqaribayn',
      'إدغام متقاربين',
      'Idgham mutaqaribayn',
      Color(0xFF5CB885),
    ),
    TajweedRule(
      'ghunnah',
      'غنة (حركتان)',
      'Ghunnah (2 counts)',
      Color(0xFF17A05A),
    ),
  ];

  static TajweedRule? byClass(String cls) {
    for (final r in all) {
      if (r.cls == cls) return r;
    }
    return null;
  }
}

class TajweedSegment {
  const TajweedSegment(this.text, this.rule, {this.isEndMarker = false});
  final String text;
  final String? rule;
  final bool isEndMarker;
}

/// Parses `<tajweed class=x>...</tajweed>` and `<span class=end>N</span>`
/// markup (Quran.com API `text_uthmani_tajweed`). Letters are never changed;
/// the parser only splits the string into styled segments.
List<TajweedSegment> parseTajweedMarkup(String markup) {
  final out = <TajweedSegment>[];
  final tag = RegExp(
    r'<(tajweed|span)\s+class=([A-Za-z_]+)>(.*?)</\1>',
    dotAll: true,
  );
  var cursor = 0;
  for (final m in tag.allMatches(markup)) {
    if (m.start > cursor) {
      out.add(TajweedSegment(markup.substring(cursor, m.start), null));
    }
    final isEnd = m.group(1) == 'span' && m.group(2) == 'end';
    out.add(
      TajweedSegment(
        m.group(3)!,
        isEnd ? null : m.group(2),
        isEndMarker: isEnd,
      ),
    );
    cursor = m.end;
  }
  if (cursor < markup.length) {
    out.add(TajweedSegment(markup.substring(cursor), null));
  }
  return out;
}

class TajweedText extends StatelessWidget {
  const TajweedText({super.key, required this.markup, required this.fontSize});

  final String markup;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(
      fontFamily: 'AmiriQuran',
      fontSize: fontSize,
      height: 2.0,
    );
    return RichText(
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
      text: TextSpan(
        style: base.copyWith(color: Theme.of(context).colorScheme.onSurface),
        children: [
          for (final s in parseTajweedMarkup(markup))
            TextSpan(
              text: s.isEndMarker ? ' \uFD3F${s.text}\uFD3E ' : s.text,
              style: s.rule == null
                  ? null
                  : TextStyle(color: TajweedRules.byClass(s.rule!)?.color),
            ),
        ],
      ),
    );
  }
}
