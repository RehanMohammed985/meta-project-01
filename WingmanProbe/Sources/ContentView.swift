import SwiftUI

struct ContentView: View {
    @ObservedObject var log: ProbeLog
    /// nil when `Wearables.configure()` succeeded.
    let configureError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Wingman Probe").font(.title2.bold())
            AudioSection(log: log)
            if let configureError {
                Text("SDK: configure failed: \(configureError)").font(.subheadline)
            } else {
                GlassesSection(log: log)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(log.lines.enumerated()), id: \.offset) { index, line in
                            Text(line).font(.caption.monospaced()).id(index)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .onChange(of: log.lines.count) { _, count in
                    proxy.scrollTo(count - 1, anchor: .bottom)
                }
            }
        }
        .padding()
    }
}
