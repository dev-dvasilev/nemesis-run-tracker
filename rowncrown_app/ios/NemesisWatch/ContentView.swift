import SwiftUI

struct ContentView: View {
    @EnvironmentObject var connectivity: ConnectivityManager

    var body: some View {
        Group {
            if connectivity.isRunning {
                ActiveRunView()
            } else {
                WorkoutView()
            }
        }
        .environmentObject(connectivity)
    }
}
