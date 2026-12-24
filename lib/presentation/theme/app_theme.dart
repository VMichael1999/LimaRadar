import 'package:flutter/material.dart';

/// Colores de marca, iguales en modo claro y oscuro. Son los de
/// los marcadores: rojo carmesí, celeste, esmeralda y ámbar.
///
/// El rojo es la acción principal y el de la vuelta; el celeste marca solo
/// la ida (lado A), igual que su paradero y su flecha `AB`. Lo que cambia con
/// el modo (texto, fondos, bordes) está en [AppPalette]: `context.palette`.
abstract final class AppColors {
  /// Acción principal (rojo marca `#E11D48`). El texto sobre ella va en
  /// blanco (contraste 4,7:1).
  static const accent = Color(0xFFE11D48);

  /// Punto de la ubicación del usuario.
  static const user = Color(0xFF2563EB);

  /// Lado A = ida (celeste), lado B = vuelta (rojo). La polilínea va del color de su paradero.
  static const sideA = Color(0xFF0EA5E9);
  static const sideB = accent;

  /// Esmeralda de la baliza de salida.
  static const live = Color(0xFF10B981);

  /// Estrellas y acentos.
  static const amber = Color(0xFFFBBF24);

  static Color side(String? side) => side == 'B' ? sideB : sideA;
}

/// Colores que cambian entre el modo claro (porcelana y pizarra) y el
/// oscuro (pizarra profunda). Se leen con `context.palette`, así cada
/// pantalla se redibuja sola al cambiar de modo.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.inverse,
    required this.accentText,
    required this.accentInk,
    required this.accentSoft,
    required this.accentOnGlass,
    required this.surface,
    required this.surface2,
    required this.background,
    required this.divider,
    required this.outline,
    required this.selectedCard,
    required this.sideASoft,
    required this.sideAText,
    required this.warningSoft,
    required this.warningText,
    required this.skeletonBase,
    required this.skeletonShine,
    required this.shadow,
  });

  /// Texto principal, secundario y terciario.
  final Color ink;
  final Color ink2;
  final Color ink3;

  /// Relleno de los botones y globos «negros» (texto blanco encima).
  final Color inverse;

  /// Rojo para texto sobre fondos de la app (rubí en claro, rosa en oscuro).
  final Color accentText;

  /// Rojo vivo para cifras, íconos y enlaces sobre las superficies: el rojo
  /// de marca en claro; en oscuro un rosa, porque el carmesí sobre pizarra
  /// queda en 3,6:1 y el rosa en 6,2:1.
  final Color accentInk;

  /// Fondo rojo suave (chips, íconos, opción elegida).
  final Color accentSoft;

  /// Pestaña activa de la barra de cristal de iOS.
  final Color accentOnGlass;

  /// Tarjetas y hojas; [surface2] para rellenos; [background] detrás.
  final Color surface;
  final Color surface2;
  final Color background;
  final Color divider;

  /// Borde de botones con contorno y asa de las hojas.
  final Color outline;

  /// Fondo de la tarjeta elegida en «Formas de llegar».
  final Color selectedCard;

  final Color sideASoft;

  /// Celeste de la ida para texto (el celeste de marca no se lee sobre
  /// blanco).
  final Color sideAText;

  final Color warningSoft;
  final Color warningText;
  final Color skeletonBase;
  final Color skeletonShine;

  /// Sombra de las hojas.
  final Color shadow;

  /// Vuelta (lado B): el mismo rojo suave y rojo de texto de la marca.
  Color get sideBSoft => accentSoft;
  Color get sideBText => accentText;

  Color sideSoft(String? side) => side == 'B' ? sideBSoft : sideASoft;
  Color sideText(String? side) => side == 'B' ? sideBText : sideAText;

  static const light = AppPalette(
    ink: Color(0xFF0F172A),
    ink2: Color(0xFF334155),
    ink3: Color(0xFF556274),
    inverse: Color(0xFF0F172A),
    accentText: Color(0xFF9F1239),
    accentInk: Color(0xFFE11D48),
    accentSoft: Color(0xFFFCE7EE),
    accentOnGlass: Color(0xFFBE123C),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF4EFF1),
    background: Color(0xFFF8F5F6),
    divider: Color(0xFFEADFE4),
    outline: Color(0xFFDDD0D6),
    selectedCard: Color(0xFFFFFBFB),
    sideASoft: Color(0xFFE0F2FE),
    sideAText: Color(0xFF0369A1),
    warningSoft: Color(0xFFFEF3E2),
    warningText: Color(0xFF7A3E06),
    skeletonBase: Color(0xFFEDE6E9),
    skeletonShine: Color(0xFFF8F4F6),
    shadow: Color(0x2E0F172A),
  );

  /// Pizarra profunda, del mismo tono que el mapa oscuro.
  static const dark = AppPalette(
    ink: Color(0xFFF1F5F9),
    ink2: Color(0xFFCBD5E1),
    ink3: Color(0xFF94A3B8),
    inverse: Color(0xFF273248),
    accentText: Color(0xFFFB7185),
    accentInk: Color(0xFFFB7185),
    accentSoft: Color(0xFF3B1726),
    accentOnGlass: Color(0xFFFB7185),
    surface: Color(0xFF161E2E),
    surface2: Color(0xFF212B3D),
    background: Color(0xFF0D1320),
    divider: Color(0xFF2A3447),
    outline: Color(0xFF3A465C),
    selectedCard: Color(0xFF1D1A2A),
    sideASoft: Color(0xFF0C2D42),
    sideAText: Color(0xFF7DD3FC),
    warningSoft: Color(0xFF3A2A0E),
    warningText: Color(0xFFFCD34D),
    skeletonBase: Color(0xFF212B3D),
    skeletonShine: Color(0xFF2C374C),
    shadow: Color(0x66000000),
  );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      ink: l(ink, other.ink),
      ink2: l(ink2, other.ink2),
      ink3: l(ink3, other.ink3),
      inverse: l(inverse, other.inverse),
      accentText: l(accentText, other.accentText),
      accentInk: l(accentInk, other.accentInk),
      accentSoft: l(accentSoft, other.accentSoft),
      accentOnGlass: l(accentOnGlass, other.accentOnGlass),
      surface: l(surface, other.surface),
      surface2: l(surface2, other.surface2),
      background: l(background, other.background),
      divider: l(divider, other.divider),
      outline: l(outline, other.outline),
      selectedCard: l(selectedCard, other.selectedCard),
      sideASoft: l(sideASoft, other.sideASoft),
      sideAText: l(sideAText, other.sideAText),
      warningSoft: l(warningSoft, other.warningSoft),
      warningText: l(warningText, other.warningText),
      skeletonBase: l(skeletonBase, other.skeletonBase),
      skeletonShine: l(skeletonShine, other.skeletonShine),
      shadow: l(shadow, other.shadow),
    );
  }
}

extension AppPaletteContext on BuildContext {
  /// Paleta del modo actual. Sin el tema de la app (algunos tests), la clara.
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;

  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

ThemeData buildAppTheme([Brightness brightness = Brightness.light]) {
  final dark = brightness == Brightness.dark;
  final p = dark ? AppPalette.dark : AppPalette.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.accent,
    brightness: brightness,
    primary: dark ? AppColors.accent : p.ink,
    onPrimary: Colors.white,
    secondary: AppColors.accent,
    onSecondary: Colors.white,
    surface: p.surface,
    onSurface: p.ink,
    onSurfaceVariant: p.ink3,
    outline: p.outline,
    outlineVariant: p.divider,
  );
  // Esquinas suaves, no de píldora.
  const stadium = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(12)),
  );
  final typography = dark
      ? Typography.whiteMountainView
      : Typography.blackMountainView;
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    extensions: [p],
    scaffoldBackgroundColor: p.background,
    canvasColor: p.surface,
    dividerColor: p.divider,
    textTheme: typography.apply(bodyColor: p.ink, displayColor: p.ink),
    iconTheme: IconThemeData(color: p.ink),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.accent,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 52),
        shape: stadium,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.ink,
        minimumSize: const Size(64, 48),
        shape: stadium,
        side: BorderSide(color: p.outline, width: 1.5),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
  );
}
