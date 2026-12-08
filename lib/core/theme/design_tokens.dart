import 'package:material_ui/material_ui.dart';

/// Curated M3-friendly seed palette for per-note theming.
/// Each color is chosen to produce pleasant tonal palettes via ColorScheme.fromSeed.
class NookColors {
  NookColors._();

  static const violet = Color(0xFF6750A4);
  static const teal = Color(0xFF006A6A);
  static const coral = Color(0xFFBF4A3F);
  static const sage = Color(0xFF5A6340);
  static const amber = Color(0xFF7D5700);
  static const rose = Color(0xFF984061);
  static const sky = Color(0xFF0061A4);
  static const slate = Color(0xFF4A5568);
  static const indigo = Color(0xFF4355B9);
  static const mint = Color(0xFF006D3B);
  static const peach = Color(0xFF9C4400);
  static const lavender = Color(0xFF7B4F9A);

  /// All curated seeds for the color picker.
  static const List<Color> seeds = [
    violet,
    teal,
    coral,
    sage,
    amber,
    rose,
    sky,
    slate,
    indigo,
    mint,
    peach,
    lavender,
  ];

  /// Human-readable names for each seed.
  static const List<String> seedNames = [
    'Violet',
    'Teal',
    'Coral',
    'Sage',
    'Amber',
    'Rose',
    'Sky',
    'Slate',
    'Indigo',
    'Mint',
    'Peach',
    'Lavender',
  ];

  /// Mihon-inspired theme personas / flavor subtitles for each seed.
  static const List<String> seedDescriptions = [
    'Iris Dream',
    'Mihon Classic',
    'Strawberry Milk',
    'Tea Garden',
    'Autumn Amber',
    'Sakura Blossom',
    'Nordic Frost',
    'Monochrome',
    'Midnight Dusk',
    'Green Apple',
    'Tidal Peach',
    'Lilac Mist',
  ];

  /// Default seed when no preference is set.
  static const defaultSeed = violet;

  /// Safely parses a hex color string (e.g. `#6750A4`, `6750A4`, `FF6750A4`)
  /// into a [Color]. Returns [fallback] when [hex] is null, empty, or not
  /// valid hex — callers must never crash on a malformed stored seed.
  static Color parseHex(String? hex, {Color fallback = defaultSeed}) {
    if (hex == null) return fallback;
    var value = hex.replaceFirst('#', '').trim();
    if (value.length == 6) {
      value = 'FF$value';
    }
    if (value.length != 8) return fallback;
    final parsed = int.tryParse(value, radix: 16);
    if (parsed == null) return fallback;
    return Color(parsed);
  }

  /// Per-note-type pastel accent tokens for quick-capture chips, widget
  /// badges, and type pickers (light / dark).
  static Color typePastel(String type, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return switch (type) {
      'checklist' => isDark ? const Color(0xFF1F423B) : const Color(0xFFD6F5EC),
      'doodle' => isDark ? const Color(0xFF3E2B4B) : const Color(0xFFF0E1FF),
      'voice' => isDark ? const Color(0xFF472C2B) : const Color(0xFFFFE2DF),
      'reminder' => isDark ? const Color(0xFF46391D) : const Color(0xFFFFF0C9),
      _ => isDark ? const Color(0xFF23374B) : const Color(0xFFDCEEFF),
    };
  }
}

/// Palette of the Android home-screen widget.
///
/// The values mirror `android/app/src/main/res/values/colors.xml` and
/// `values-night/colors.xml` so the Flutter preview of the widget and the
/// real RemoteViews stay visually identical.
class NookWidgetColors {
  NookWidgetColors._();

  static Color surfaceStart(Brightness brightness) =>
      brightness == Brightness.dark
          ? const Color(0xF21A1A20)
          : const Color(0xFAFFFFFF);

  static Color surfaceEnd(Brightness brightness) =>
      brightness == Brightness.dark
          ? const Color(0xF21E1B26)
          : const Color(0xF0F4FBFF);

  static Color outline(Brightness brightness) => brightness == Brightness.dark
      ? const Color(0x26CAC4D0)
      : const Color(0x141B1B1F);

  static Color actionBackground(Brightness brightness) =>
      brightness == Brightness.dark
          ? const Color(0x24CFBCFF)
          : const Color(0x146750A4);

  static Color actionStroke(Brightness brightness) =>
      brightness == Brightness.dark
          ? const Color(0x33CFBCFF)
          : const Color(0x1F6750A4);

  static Color onSurface(Brightness brightness) => brightness == Brightness.dark
      ? const Color(0xFFE6E1E5)
      : const Color(0xFF1C1B1F);

  static Color onSurfaceVariant(Brightness brightness) =>
      brightness == Brightness.dark
          ? const Color(0xFFCAC4D0)
          : const Color(0xFF49454F);

  static Color accent(Brightness brightness) => brightness == Brightness.dark
      ? const Color(0xFFCFBCFF)
      : const Color(0xFF6750A4);

  static Color divider(Brightness brightness) => brightness == Brightness.dark
      ? const Color(0x33CAC4D0)
      : const Color(0x1F49454F);

  static Color chipBackground(Brightness brightness) =>
      brightness == Brightness.dark
          ? const Color(0x26CFBCFF)
          : const Color(0x146750A4);

  /// Tint of the capture button / header badge for a capture type.
  static Color typeTint(String type, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return switch (type) {
      'checklist' => isDark ? const Color(0xFF7BD8A6) : const Color(0xFF0B6B3A),
      'doodle' => isDark ? const Color(0xFFD2B4E8) : const Color(0xFF7B4F9A),
      'voice' => isDark ? const Color(0xFFF2B8D0) : const Color(0xFF984061),
      'reminder' => isDark ? const Color(0xFF9CCAFF) : const Color(0xFF0061A4),
      'text' => isDark ? const Color(0xFFF2C14E) : const Color(0xFF7D5700),
      _ => accent(brightness),
    };
  }
}
