import SwiftUI

struct ContentView: View {
    @ObservedObject var log: ProbeLog

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Wingman Probe").font(.title2.bold())
            AudioSection(log: log)
            // Sections are added here by later tasks.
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
