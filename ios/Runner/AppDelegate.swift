import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var pushChannel: FlutterMethodChannel?
  private var pendingChannel: String?
  override func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
  // UIScene 수명 주기에서는 엔진이 준비된 뒤에 플러그인과 채널을 등록한다.
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let application = UIApplication.shared
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "OchatPush") {
      pushChannel = FlutterMethodChannel(name: "ochat/push", binaryMessenger: registrar.messenger())
      pushChannel?.setMethodCallHandler { call, result in
        if call.method == "pending" { result(self.pendingChannel); self.pendingChannel = nil; return }
        guard call.method == "register" else { result(FlutterMethodNotImplemented); return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { allowed, error in
          DispatchQueue.main.async {
            if let error = error { result(FlutterError(code: "permission", message: error.localizedDescription, details: nil)); return }
            if allowed { application.registerForRemoteNotifications() }
            result(allowed)
          }
        }
      }
    }
  }
  override func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
    let token = deviceToken.map { String(format: "%02x", $0) }.joined()
    pushChannel?.invokeMethod("token", arguments: token)
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
  }
  override func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
    pushChannel?.invokeMethod("error", arguments: error.localizedDescription)
    super.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
  }
  override func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
    if #available(iOS 14.0, *) { completionHandler([.banner, .badge, .sound]) } else { completionHandler([.alert, .badge, .sound]) }
  }
  override func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
    pendingChannel = response.notification.request.content.userInfo["channelId"] as? String
    pushChannel?.invokeMethod("open", arguments: response.notification.request.content.userInfo)
    completionHandler()
  }
}
