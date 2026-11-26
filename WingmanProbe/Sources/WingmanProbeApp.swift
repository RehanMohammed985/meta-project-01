import SwiftUI

@main
struct WingmanProbeApp: App {
    @StateObject private var log = ProbeLog()
    @State private var remoteTap: RemoteTapProbe?

    var body: some Scene {
        WindowGroup {
            ContentView(log: log)
                .onAppear {
                    log.add("APP: launched")
                    if remoteTap == nil { remoteTap = RemoteTapProbe(log: log) }
                }
        }
    }
}
