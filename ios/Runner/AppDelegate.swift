import Flutter
import GoogleMaps
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // La clave llega de .env → xcconfig → Info.plist (GMSApiKey); nunca se
    // escribe en el código.
    let apiKey = Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String ?? ""
    if apiKey.isEmpty || apiKey.hasPrefix("$(") {
      NSLog("[LimaRadar] Falta GOOGLE_MAPS_API_KEY en .env: el mapa saldrá en blanco.")
    }
    GMSServices.provideAPIKey(apiKey)
    // Los plugins se registran en SceneDelegate, cuando ya existe la ventana.
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}

/// iOS 27 cierra las apps compiladas con su SDK que no usan UIScene. La
/// escena carga el mismo `Main.storyboard` (FlutterViewController) y registra
/// los plugins en su motor.
class SceneDelegate: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?

  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    guard let controller = window?.rootViewController as? FlutterViewController else {
      return
    }
    // Algunos plugins buscan la ventana en el delegado de la app.
    (UIApplication.shared.delegate as? FlutterAppDelegate)?.window = window
    GeneratedPluginRegistrant.register(with: controller.engine)
  }
}
