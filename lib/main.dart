import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'presentation/theme/app_theme.dart';
import 'presentation/theme/theme_mode_controller.dart';
import 'presentation/views/home/home_shell.dart';
import 'presentation/widgets/app_splash.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Vertical y horizontal. En horizontal la navegación pasa a un riel
  // lateral y la hoja «Formas de llegar» a un panel izquierdo, para que los
  // controles del mapa no se pisen (ver HomeShell y MapView).
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  runApp(const ProviderScope(child: LimaRadarApp()));
}

class LimaRadarApp extends ConsumerWidget {
  const LimaRadarApp({super.key, this.showSplash = true});

  final bool showSplash;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'LimaRadar',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      // Íconos de la barra de estado claros sobre el modo oscuro.
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: context.isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: child ?? const SizedBox(),
      ),
      // Textos del sistema en español: TalkBack/VoiceOver leen «pestaña 1 de
      // 2» y no «Tab 1 of 2».
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // La barra nativa de iOS 26 es una vista de UIKit: el observador la
      // oculta bajo hojas, diálogos y páginas que se abren encima.
      navigatorObservers: [CNTabBarRouteObserver()],
      home: AppSplashGate(enabled: showSplash, child: const HomeShell()),
    );
  }
}
