import SwiftUI

struct WorkoutView: View {
    @EnvironmentObject var connectivity: ConnectivityManager

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {

                // ── Nemesis header ────────────────────────────────────────────
                HStack(spacing: 4) {
                    Image(systemName: "bolt.fill")
                        .foregroundColor(.red)
                        .font(.caption2)
                    Text("NEMESIS")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundColor(.red)
                }

                if let w = connectivity.workout {

                    // ── Workout type badge ────────────────────────────────────
                    Text(w.typeLabel.uppercased())
                        .font(.system(size: 10, weight: .semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(w.typeColor.opacity(0.25))
                        .foregroundColor(w.typeColor)
                        .clipShape(Capsule())

                    // ── Distance ──────────────────────────────────────────────
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(String(format: "%.1f", w.distanceKm))
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                        Text("km")
                            .font(.caption)
                            .foregroundColor(.gray)
                    }

                    // ── Pace ──────────────────────────────────────────────────
                    if !w.pace.isEmpty {
                        Text("@ \(w.pace)")
                            .font(.caption2)
                            .foregroundColor(.gray)
                    }

                    // ── Description ───────────────────────────────────────────
                    Text(w.description)
                        .font(.system(size: 9))
                        .foregroundColor(.gray.opacity(0.8))
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .padding(.horizontal, 4)

                    Spacer(minLength: 8)

                    // ── Start button ──────────────────────────────────────────
                    Button {
                        connectivity.sendAction("startRun")
                    } label: {
                        Label("Start Run", systemImage: "play.fill")
                            .font(.footnote)
                            .fontWeight(.semibold)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)

                } else {

                    // ── Rest / no plan ────────────────────────────────────────
                    Spacer(minLength: 16)
                    Image(systemName: "figure.run")
                        .font(.title2)
                        .foregroundColor(.gray)
                    Text("No workout today")
                        .font(.caption)
                        .foregroundColor(.gray)
                    Text("Open Nemesis on iPhone")
                        .font(.system(size: 9))
                        .foregroundColor(.gray.opacity(0.7))
                        .multilineTextAlignment(.center)
                    Spacer(minLength: 16)
                }
            }
            .padding()
        }
    }
}
