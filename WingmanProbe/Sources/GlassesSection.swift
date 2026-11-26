import SwiftUI

struct GlassesSection: View {
    @StateObject private var glasses: GlassesProbe

    init(log: ProbeLog) {
        _glasses = StateObject(wrappedValue: GlassesProbe(log: log))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Glasses: \(glasses.registration)").font(.subheadline)
            HStack {
                Button("Connect glasses") { glasses.connect() }
                Button("Start camera") { Task { await glasses.startCamera() } }
            }
            .buttonStyle(.bordered)
            if let frame = glasses.frame {
                Image(uiImage: frame).resizable().scaledToFit().frame(maxHeight: 160)
            }
        }
        .onOpenURL { url in glasses.handle(url: url) }
    }
}
