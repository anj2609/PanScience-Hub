import Flutter
import UIKit
import WebKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SessionPersistence") {
      SessionPersistence.register(messenger: registrar.messenger())
    }
  }
}

/// Keeps users signed in to the web apps across app restarts.
///
/// Sites often issue login cookies without an expiry ("session cookies"),
/// which WebKit throws away when the process ends. We re-save those cookies
/// for our own domains with a long expiry. A real logout still works: the
/// site's logout response deletes or overwrites the cookie.
enum SessionPersistence {
  private static let domainSuffix = "panscience.ai"
  private static let lifetime: TimeInterval = 60 * 60 * 24 * 365

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "panscience_hub/session", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "persist":
        persist { result(nil) }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  static func persist(completion: @escaping () -> Void) {
    let store = WKWebsiteDataStore.default().httpCookieStore
    store.getAllCookies { cookies in
      let sessionCookies = cookies.filter {
        $0.isSessionOnly && $0.domain.trimmingCharacters(in: ["."]).hasSuffix(domainSuffix)
      }
      guard !sessionCookies.isEmpty else { return completion() }
      let group = DispatchGroup()
      for cookie in sessionCookies {
        var props = cookie.properties ?? [:]
        props[.expires] = Date().addingTimeInterval(lifetime)
        props.removeValue(forKey: .discard)
        guard let persistent = HTTPCookie(properties: props) else { continue }
        group.enter()
        store.setCookie(persistent) { group.leave() }
      }
      group.notify(queue: .main, execute: completion)
    }
  }
}
