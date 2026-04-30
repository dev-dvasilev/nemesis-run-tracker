import WatchConnectivity
import SwiftUI

// MARK: - Data model

struct WatchWorkout {
    let type: String
    let distanceKm: Double
    let pace: String
    let description: String

    var typeLabel: String {
        switch type {
        case "EasyRun":   return "Easy Run"
        case "TempoRun":  return "Tempo Run"
        case "LongRun":   return "Long Run"
        case "Intervals": return "Intervals"
        case "StrideRun": return "Strides"
        case "Race":      return "RACE DAY"
        default:          return type
        }
    }

    var typeColor: Color {
        switch type {
        case "EasyRun":   return .green
        case "TempoRun":  return Color(red: 1.0, green: 0.6, blue: 0.0)
        case "LongRun":   return .blue
        case "Intervals": return .pink
        case "Race":      return .red
        default:          return .red
        }
    }
}

// MARK: - ConnectivityManager

class ConnectivityManager: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = ConnectivityManager()

    @Published var workout: WatchWorkout?
    @Published var isRunning: Bool  = false
    @Published var elapsedSeconds: Int    = 0
    @Published var distanceKm: Double     = 0.0
    @Published var pace: String           = "--:--"

    private override init() {
        super.init()
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    // MARK: WCSessionDelegate

    func session(_ session: WCSession,
                 activationDidCompleteWith state: WCSessionActivationState,
                 error: Error?) {}

    /// Receive today's workout from the iPhone app
    func session(_ session: WCSession,
                 didReceiveApplicationContext context: [String: Any]) {
        DispatchQueue.main.async {
            if let w = context["workout"] as? [String: Any] {
                self.workout = WatchWorkout(
                    type:        w["type"]        as? String ?? "",
                    distanceKm:  w["distanceKm"]  as? Double ?? 0,
                    pace:        w["pace"]        as? String ?? "",
                    description: w["description"] as? String ?? ""
                )
            } else {
                self.workout = nil
            }
        }
    }

    /// Receive live run stats from the iPhone app
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        DispatchQueue.main.async {
            if let elapsed  = message["elapsed"]   as? Int    { self.elapsedSeconds = elapsed }
            if let dist     = message["distance"]  as? Double { self.distanceKm     = dist    }
            if let p        = message["pace"]      as? String { self.pace           = p       }
            if let running  = message["isRunning"] as? Bool   { self.isRunning      = running }
        }
    }

    // MARK: - Send actions to iPhone

    func sendAction(_ action: String) {
        guard WCSession.default.isReachable else { return }
        WCSession.default.sendMessage(["action": action], replyHandler: nil)
    }
}
