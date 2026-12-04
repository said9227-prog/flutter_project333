/// Reciters available from EveryAyah (https://everyayah.com), which provides
/// one MP3 per ayah. Per-ayah files are what makes verse-synchronised playback
/// exact without inventing timestamps. Folder names were verified to resolve
/// when this file was written; audio rights belong to the reciters/publishers
/// (EveryAyah offers them for listening and non-commercial use).
class Reciter {
  const Reciter(this.id, this.nameAr, this.nameEn, this.folders);

  final String id;
  final String nameAr;
  final String nameEn;

  /// bitrate (kbps) -> EveryAyah folder name.
  final Map<int, String> folders;

  List<int> get qualities => (folders.keys.toList()..sort());

  /// Folder for the preferred bitrate, falling back to the closest available.
  String folderFor(int kbps) {
    if (folders.containsKey(kbps)) return folders[kbps]!;
    final q = qualities;
    final lower = q.where((e) => e <= kbps).toList();
    return folders[lower.isNotEmpty ? lower.last : q.first]!;
  }

  int effectiveQuality(int kbps) {
    final q = qualities;
    if (q.contains(kbps)) return kbps;
    final lower = q.where((e) => e <= kbps).toList();
    return lower.isNotEmpty ? lower.last : q.first;
  }
}

class Reciters {
  Reciters._();

  static const List<Reciter> all = [
    Reciter('alafasy', 'مشاري العفاسي', 'Mishary Alafasy', {
      64: 'Alafasy_64kbps',
      128: 'Alafasy_128kbps',
    }),
    Reciter('basit', 'عبد الباسط عبد الصمد (مرتل)', 'Abdul Basit (Murattal)', {
      64: 'Abdul_Basit_Murattal_64kbps',
      192: 'Abdul_Basit_Murattal_192kbps',
    }),
    Reciter('husary', 'محمود خليل الحصري', 'Mahmoud Khalil Al-Husary', {
      64: 'Husary_64kbps',
      128: 'Husary_128kbps',
    }),
    Reciter(
      'minshawy',
      'محمد صديق المنشاوي (مرتل)',
      'Mohamed Siddiq Al-Minshawi',
      {128: 'Minshawy_Murattal_128kbps'},
    ),
    Reciter('sudais', 'عبد الرحمن السديس', 'Abdurrahman As-Sudais', {
      64: 'Abdurrahmaan_As-Sudais_64kbps',
      192: 'Abdurrahmaan_As-Sudais_192kbps',
    }),
    Reciter('maher', 'ماهر المعيقلي', 'Maher Al-Muaiqly', {
      64: 'Maher_AlMuaiqly_64kbps',
      128: 'MaherAlMuaiqly128kbps',
    }),
    Reciter('shuraym', 'سعود الشريم', 'Saud Ash-Shuraim', {
      64: 'Saood_ash-Shuraym_64kbps',
      128: 'Saood_ash-Shuraym_128kbps',
    }),
    Reciter('shatri', 'أبو بكر الشاطري', 'Abu Bakr Ash-Shatri', {
      64: 'Abu_Bakr_Ash-Shaatree_64kbps',
      128: 'Abu_Bakr_Ash-Shaatree_128kbps',
    }),
    Reciter('hudhaify', 'علي الحذيفي', 'Ali Al-Hudhaify', {
      64: 'Hudhaify_64kbps',
      128: 'Hudhaify_128kbps',
    }),
    Reciter('ghamadi', 'سعد الغامدي', 'Saad Al-Ghamdi', {40: 'Ghamadi_40kbps'}),
    Reciter('ajamy', 'أحمد العجمي', 'Ahmad Al-Ajamy', {
      128: 'Ahmed_ibn_Ali_al-Ajamy_128kbps_ketaballah.net',
    }),
  ];

  static Reciter byId(String? id) =>
      all.firstWhere((r) => r.id == id, orElse: () => all.first);
}
