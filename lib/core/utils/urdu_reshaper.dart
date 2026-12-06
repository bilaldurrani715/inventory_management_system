/// High-precision Arabic & Urdu cursive reshaper for PDF and canvas rendering.
///
/// Maps raw Unicode Arabic & Urdu characters to their connected Presentation Forms
/// (Unicode Presentation Forms-A and Forms-B) so that PDF rendering engines without
/// HarfBuzz/GSUB engines can display connected, cursive Nastaliq/Naskh Urdu text.
class UrduReshaper {
  UrduReshaper._();

  // Character types
  static const int _nonJoining = 0;
  static const int _rightJoining = 1; // Connects only to the right (previous char in RTL)
  static const int _dualJoining = 2; // Connects both left and right

  // [Isolated, Final, Initial, Medial]
  static final Map<int, List<int>> _charForms = {
    // Standard Arabic
    0x0622: [0xFE81, 0xFE82, 0xFE81, 0xFE82], // آ
    0x0623: [0xFE83, 0xFE84, 0xFE83, 0xFE84], // أ
    0x0624: [0xFE85, 0xFE86, 0xFE85, 0xFE86], // ؤ
    0x0625: [0xFE87, 0xFE88, 0xFE87, 0xFE88], // إ
    0x0626: [0xFE89, 0xFE8A, 0xFE8B, 0xFE8C], // ئ
    0x0627: [0xFE8D, 0xFE8E, 0xFE8D, 0xFE8E], // ا
    0x0628: [0xFE8F, 0xFE90, 0xFE91, 0xFE92], // ب
    0x0629: [0xFE93, 0xFE94, 0xFE93, 0xFE94], // ة
    0x062A: [0xFE95, 0xFE96, 0xFE97, 0xFE98], // ت
    0x062B: [0xFE99, 0xFE9A, 0xFE9B, 0xFE9C], // ث
    0x062C: [0xFE9D, 0xFE9E, 0xFE9F, 0xFEA0], // ج
    0x062D: [0xFEA1, 0xFEA2, 0xFEA3, 0xFEA4], // ح
    0x062E: [0xFEA5, 0xFEA6, 0xFEA7, 0xFEA8], // خ
    0x062F: [0xFEA9, 0xFEAA, 0xFEA9, 0xFEAA], // د
    0x0630: [0xFEAB, 0xFEAC, 0xFEAB, 0xFEAC], // ذ
    0x0631: [0xFEAD, 0xFEAE, 0xFEAD, 0xFEAE], // ر
    0x0632: [0xFEAF, 0xFEB0, 0xFEAF, 0xFEB0], // ز
    0x0633: [0xFEB1, 0xFEB2, 0xFEB3, 0xFEB4], // س
    0x0634: [0xFEB5, 0xFEB6, 0xFEB7, 0xFEB8], // ش
    0x0635: [0xFEB9, 0xFEBA, 0xFEBB, 0xFEBC], // ص
    0x0636: [0xFEBD, 0xFEBE, 0xFEBF, 0xFEC0], // ض
    0x0637: [0xFEC1, 0xFEC2, 0xFEC3, 0xFEC4], // ط
    0x0638: [0xFEC5, 0xFEC6, 0xFEC7, 0xFEC8], // ظ
    0x0639: [0xFEC9, 0xFECA, 0xFECB, 0xFECC], // ع
    0x063A: [0xFECD, 0xFECE, 0xFECF, 0xFED0], // غ
    0x0641: [0xFED1, 0xFED2, 0xFED3, 0xFED4], // ف
    0x0642: [0xFED5, 0xFED6, 0xFED7, 0xFED8], // ق
    0x0643: [0xFED9, 0xFEDA, 0xFEDB, 0xFEDC], // ك
    0x0644: [0xFEDD, 0xFEDE, 0xFEDF, 0xFEE0], // ل
    0x0645: [0xFEE1, 0xFEE2, 0xFEE3, 0xFEE4], // م
    0x0646: [0xFEE5, 0xFEE6, 0xFEE7, 0xFEE8], // ن
    0x0647: [0xFEE9, 0xFEEA, 0xFEEB, 0xFEEC], // ه
    0x0648: [0xFEED, 0xFEEE, 0xFEED, 0xFEEE], // و
    0x0649: [0xFEEF, 0xFEF0, 0xFEEF, 0xFEF0], // ى
    0x064A: [0xFEF1, 0xFEF2, 0xFEF3, 0xFEF4], // ي

    // Urdu Extended Additions
    0x067E: [0xFB56, 0xFB57, 0xFB58, 0xFB59], // پ
    0x0679: [0xFB66, 0xFB67, 0xFB68, 0xFB69], // ٹ
    0x0686: [0xFB7A, 0xFB7B, 0xFB7C, 0xFB7D], // چ
    0x0688: [0xFB88, 0xFB89, 0xFB88, 0xFB89], // ڈ
    0x0691: [0xFB8C, 0xFB8D, 0xFB8C, 0xFB8D], // ڑ
    0x0698: [0xFB8A, 0xFB8B, 0xFB8A, 0xFB8B], // ژ
    0x06A9: [0xFED9, 0xFEDA, 0xFEDB, 0xFEDC], // ک (Urdu Keheh)
    0x06AF: [0xFB92, 0xFB93, 0xFB94, 0xFB95], // گ (Gaf)
    0x06BA: [0xFB9E, 0xFB9F, 0xFB9E, 0xFB9F], // ں (Noon Ghunna)
    0x06BE: [0xFBAA, 0xFBAB, 0xFBAC, 0xFBAD], // ھ (Do Chashmi Heh)
    0x06C1: [0xFBA6, 0xFBA7, 0xFBA8, 0xFBA9], // ہ (Goal Heh)
    0x06C2: [0xFBA8, 0xFBA9, 0xFBA8, 0xFBA9], // ۂ (Goal Heh with Hamza)
    0x06CC: [0xFEF1, 0xFEF2, 0xFEF3, 0xFEF4], // ی (Urdu Choti Yeh)
    0x06D2: [0xFBAE, 0xFBAF, 0xFBAE, 0xFBAF], // ے (Badi Yeh)
    0x06D3: [0xFBB0, 0xFBB1, 0xFBB0, 0xFBB1], // ۓ (Badi Yeh with Hamza)
  };

  static final Set<int> _rightJoiners = {
    0x0622, 0x0623, 0x0624, 0x0625, 0x0627, // آ, أ, ؤ, إ, ا
    0x062F, 0x0630, 0x0631, 0x0632, // د, ذ, ر, ز
    0x0648, 0x0649, // و, ى
    0x0688, 0x0691, 0x0698, // ڈ, ڑ, ژ
    0x06D2, 0x06D3, // ے, ۓ
  };

  static bool _isArabicOrUrdu(int code) {
    return _charForms.containsKey(code);
  }

  static int _getJoiningType(int code) {
    if (!_charForms.containsKey(code)) return _nonJoining;
    if (_rightJoiners.contains(code)) return _rightJoining;
    return _dualJoining;
  }

  /// Reshapes Arabic/Urdu text by replacing base characters with their
  /// contextual presentation forms (isolated, initial, medial, or final).
  static String reshape(String text) {
    if (text.isEmpty) return text;

    final runes = text.runes.toList();
    final result = <int>[];

    for (int i = 0; i < runes.length; i++) {
      final current = runes[i];

      // Handle Lam-Alef ligatures (ل + ا/آ/أ/إ)
      if (current == 0x0644 && i + 1 < runes.length) {
        final next = runes[i + 1];
        int? ligatureIsolated;
        int? ligatureFinal;

        if (next == 0x0622) {
          ligatureIsolated = 0xFEF5;
          ligatureFinal = 0xFEF6;
        } else if (next == 0x0623) {
          ligatureIsolated = 0xFEF7;
          ligatureFinal = 0xFEF8;
        } else if (next == 0x0625) {
          ligatureIsolated = 0xFEF9;
          ligatureFinal = 0xFEFA;
        } else if (next == 0x0627) {
          ligatureIsolated = 0xFEFB;
          ligatureFinal = 0xFEFC;
        }

        if (ligatureIsolated != null && ligatureFinal != null) {
          // Check if connected from behind
          final prevConnects = i > 0 && _getJoiningType(runes[i - 1]) == _dualJoining;
          result.add(prevConnects ? ligatureFinal : ligatureIsolated);
          i++; // Skip the alef
          continue;
        }
      }

      if (!_isArabicOrUrdu(current)) {
        result.add(current);
        continue;
      }

      final forms = _charForms[current]!;
      final currentType = _getJoiningType(current);

      // Check left and right connectivity (logical string order: previous is right, next is left)
      final prevConnects = i > 0 && _getJoiningType(runes[i - 1]) == _dualJoining;
      final nextConnects = (i + 1 < runes.length) &&
          (_getJoiningType(runes[i + 1]) == _dualJoining || _getJoiningType(runes[i + 1]) == _rightJoining);

      if (currentType == _rightJoining) {
        // Can only be isolated or final
        result.add(prevConnects ? forms[1] : forms[0]);
      } else {
        // Dual joiner: isolated, final, initial, medial
        if (prevConnects && nextConnects) {
          result.add(forms[3]); // Medial
        } else if (prevConnects) {
          result.add(forms[1]); // Final
        } else if (nextConnects) {
          result.add(forms[2]); // Initial
        } else {
          result.add(forms[0]); // Isolated
        }
      }
    }

    return String.fromCharCodes(result);
  }

  /// Shapes and formats Urdu text for direct PDF widget rendering.
  /// If the PDF widget renders Left-To-Right (the default in `package:pdf`),
  /// this function shapes the letters and reverses character order within each
  /// Arabic word so it displays in authentic right-to-left Nastaliq reading order.
  static String formatForPdf(String text, {bool reverseForLtrCanvas = true}) {
    if (text.isEmpty) return text;
    final reshaped = reshape(text);
    if (!reverseForLtrCanvas) return reshaped;

    // In a Left-To-Right canvas, we reverse words of Arabic/Urdu script
    // while preserving English words, numbers, and symbols in their natural order.
    final buffer = StringBuffer();
    final words = text.split(' ');
    final reshapedWords = reshaped.split(' ');

    for (int i = 0; i < reshapedWords.length; i++) {
      final rw = reshapedWords[i];
      if (_containsArabic(rw)) {
        // Reverse characters of the reshaped Arabic word
        buffer.write(rw.runes.toList().reversed.map((c) => String.fromCharCode(c)).join());
      } else {
        buffer.write(rw);
      }
      if (i < reshapedWords.length - 1) buffer.write(' ');
    }

    return buffer.toString();
  }

  static bool _containsArabic(String s) {
    for (final rune in s.runes) {
      if ((rune >= 0x0600 && rune <= 0x06FF) ||
          (rune >= 0xFB50 && rune <= 0xFDFF) ||
          (rune >= 0xFE70 && rune <= 0xFEFF)) {
        return true;
      }
    }
    return false;
  }
}
