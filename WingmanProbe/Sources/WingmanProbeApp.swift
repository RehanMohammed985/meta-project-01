import MWDATCore
import SwiftUI

@main
struct WingmanProbeApp: App {
    @StateObject private var log = ProbeLog()
    @State private var remoteTap: RemoteTapProbe?

    init() {
        do {
            try Wearables.configure()
        } catch {
            print("SDK: configure failed \(error)")
        }
    }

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
