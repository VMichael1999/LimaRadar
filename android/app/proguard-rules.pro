# Reglas R8/ProGuard para la capa Android (Java/Kotlin).
#
# IMPORTANTE: R8 solo ofusca y reduce el código Java/Kotlin. La lógica de la
# app es Dart y se compila a `libapp.so`; para ofuscar ESO se usa
# `flutter build --obfuscate --split-debug-info=...`.

# ── Flutter embedding ───────────────────────────────────────────────
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# ── Google Maps (google_maps_flutter) ───────────────────────────────
-keep class com.google.android.gms.maps.** { *; }
-keep interface com.google.android.gms.maps.** { *; }
-dontwarn com.google.android.gms.**

# ── device_info_plus / plugins que usan reflexión ───────────────────
-keep class androidx.lifecycle.** { *; }

# ── Mantener anotaciones y firmas genéricas útiles para plugins ──────
-keepattributes *Annotation*
-keepattributes Signature
-keepattributes InnerClasses
-keepattributes EnclosingMethod

# ── No romper por clases opcionales ausentes ────────────────────────
-dontwarn javax.annotation.**
-dontwarn org.conscrypt.**
# El motor de Flutter nombra Play Core (componentes diferidos), que la app
# no usa ni incluye; sin esto R8 aborta la release por clases ausentes.
-dontwarn com.google.android.play.core.**

# ── Quitar los logs de la app en release (menos pistas) ─────────────
-assumenosideeffects class android.util.Log {
    public static *** d(...);
    public static *** v(...);
    public static *** i(...);
}
