import Flutter
import UIKit
import WatchConnectivity

@main
@objc class AppDelegate: FlutterAppDelegate, WCSessionDelegate {

    private var watchChannel: FlutterMethodChannel?

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        GeneratedPluginRegistrant.register(with: self)

        // ── Flutter ↔ Watch bridge ────────────────────────────────────────────
        let controller = window?.rootViewController as! FlutterViewController
        watchChannel = FlutterMethodChannel(
            name: "nemesis/watch",
            binaryMessenger: controller.binaryMessenger
        )

        watchChannel?.setMethodCallHandler { [weak self] call, result in
            guard let self = self else { return }
            switch call.method {

            case "isPaired":
                result(WCSession.default.isPaired)

            case "isReachable":
                result(WCSession.default.isReachable)

            case "sendWorkout":
                let context: [String: Any] = call.arguments != nil
                    ? ["workout": call.arguments as! [String: Any]]
                    : [:]
                try? WCSession.default.updateApplicationContext(context)
                result(nil)

            case "updateStats":
                if WCSession.default.isReachable,
                   let stats = call.arguments as? [String: Any] {
                    WCSession.default.sendMessage(stats, replyHandler: nil)
                }
                result(nil)

            default:
                result(FlutterMethodNotImplemented)
            }
        }

        // ── WatchConnectivity session ─────────────────────────────────────────
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }

        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    // MARK: - WCSessionDelegate

    func session(_ session: WCSession,
                 activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {}

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    /// Receive actions from the watch: startRun / pauseRun / stopRun
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        DispatchQueue.main.async {
            if let action = message["action"] as? String {
                self.watchChannel?.invokeMethod(action, arguments: message)
            }
        }
    }
}
