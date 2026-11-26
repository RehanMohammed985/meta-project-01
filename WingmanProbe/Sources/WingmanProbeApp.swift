import SwiftUI

@main
struct WingmanProbeApp: App {
    @StateObject private var log = ProbeLog()

    var body: some Scene {
        WindowGroup {
            ContentView(log: log)
                .onAppear { log.add("APP: launched") }
        }
    }
}
