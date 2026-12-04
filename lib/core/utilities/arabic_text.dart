/// Search helpers for Arabic text. These functions are used for *matching only*;
/// displayed Quran/Hadith text is never normalised or altered.
class ArabicText {
  ArabicText._();

  static final RegExp _diacritics = RegExp(
    '[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06DC\u06DF-\u06E8\u06EA-\u06ED\u0640]',
  );

  static String normalize(String input) {
    var s = input.replaceAll(_diacritics, '');
    s = s
        .replaceAll(RegExp('[\u0623\u0625\u0622\u0671]'), '\u0627')
        .replaceAll('\u0649', '\u064A')
        .replaceAll('\u0629', '\u0647')
        .replaceAll('\u0624', '\u0648')
        .replaceAll('\u0626', '\u064A');
    return s.toLowerCase().trim();
  }

  static bool containsArabic(String s) => RegExp('[\u0600-\u06FF]').hasMatch(s);

  /// Converts Western digits to Arabic-Indic digits.
  static String toArabicDigits(String s) {
    const western = '0123456789';
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    final b = StringBuffer();
    for (final ch in s.split('')) {
      final i = western.indexOf(ch);
      b.write(i >= 0 ? arabic[i] : ch);
    }
    return b.toString();
  }
}
