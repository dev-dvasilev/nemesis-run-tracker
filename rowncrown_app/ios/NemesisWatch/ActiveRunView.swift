import SwiftUI

struct ActiveRunView: View {
    @EnvironmentObject var connectivity: ConnectivityManager

    private var formattedTime: String {
        let h = connectivity.elapsedSeconds / 3600
        let m = (connectivity.elapsedSeconds % 3600) / 60
        let s = connectivity.elapsedSeconds % 60
        return h > 0
            ? String(format: "%d:%02d:%02d", h, m, s)
            : String(format: "%02d:%02d", m, s)
    }

    var body: some View {
        VStack(spacing: 4) {

            // ── Elapsed time ──────────────────────────────────────────────────
            Text(formattedTime)
                .font(.title2)
                .fontWeight(.bold)
                .monospacedDigit()
                .foregroundColor(.white)

            // ── Distance ──────────────────────────────────────────────────────
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(String(format: "%.2f", connectivity.distanceKm))
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(.red)
                Text("km")
                    .font(.caption2)
                    .foregroundColor(.gray)
            }

            // ── Pace ──────────────────────────────────────────────────────────
            Text(connectivity.pace + " /km")
                .font(.caption2)
                .foregroundColor(.gray)

            Spacer(minLength: 6)

            // ── Controls ──────────────────────────────────────────────────────
            HStack(spacing: 10) {
                Button {
                    connectivity.sendAction("pauseRun")
                } label: {
                    Image(systemName: "pause.fill")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .tint(.orange)

                Button {
                    connectivity.sendAction("stopRun")
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.caption)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
            }
        }
        .padding()
    }
}
