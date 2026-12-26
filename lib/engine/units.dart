/// Unit conversion and locale-tolerant number parsing.
library;

class Units {
  static const double mmPerCm = 10;
  static const double mmPerM = 1000;
  static const double mmPerInch = 25.4;

  static double mmToM(double mm) => mm / mmPerM;
  static double mToMm(double m) => m * mmPerM;
  static double cmToMm(double cm) => cm * mmPerCm;
  static double mmToCm(double mm) => mm / mmPerCm;
  static double inchToMm(double inch) => inch * mmPerInch;
  static double mmToInch(double mm) => mm / mmPerInch;

  /// Area in m² of a rectangle given in mm.
  static double areaM2(double widthMm, double heightMm) => widthMm * heightMm / 1e6;

  /// Perimeter in metres of a rectangle given in mm.
  static double perimeterM(double widthMm, double heightMm) => 2 * (widthMm + heightMm) / 1000;

  /// Weight (kg) of a profile length in mm with a linear mass in kg/m.
  static double profileWeight(double lengthMm, double kgPerM) => lengthMm / 1000 * kgPerM;

  /// Parses numbers typed with either a comma or a dot as decimal separator
  /// and optional spaces as thousands separators ("1 200,5" → 1200.5).
  /// Returns null on invalid input.
  static double? parseNumber(String? input) {
    if (input == null) return null;
    var s = input.trim().replaceAll('\u00A0', '').replaceAll('\u202F', '').replaceAll(' ', '');
    if (s.isEmpty) return null;
    // Arabic-Indic digits → ASCII.
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    for (var i = 0; i < 10; i++) {
      s = s.replaceAll(arabic[i], '$i');
    }
    s = s.replaceAll('٫', '.');
    final hasComma = s.contains(',');
    final hasDot = s.contains('.');
    if (hasComma && hasDot) {
      // The last separator is the decimal one.
      if (s.lastIndexOf(',') > s.lastIndexOf('.')) {
        s = s.replaceAll('.', '').replaceAll(',', '.');
      } else {
        s = s.replaceAll(',', '');
      }
    } else if (hasComma) {
      s = s.replaceAll(',', '.');
    }
    if (!RegExp(r'^[-+]?(\d+\.?\d*|\.\d+)$').hasMatch(s)) return null;
    return double.tryParse(s);
  }

  /// Formats a length in mm: integers without decimals, otherwise 1 decimal.
  static String fmtMm(double v) {
    if ((v - v.roundToDouble()).abs() < 0.05) return v.round().toString();
    return v.toStringAsFixed(1);
  }
}
