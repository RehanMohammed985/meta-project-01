import MWDATCore
import SwiftUI

@main
struct WingmanProbeApp: App {
    @StateObject private var log = ProbeLog()
    @State private var remoteTap: RemoteTapProbe?

    /// nil when `Wearables.configure()` succeeded.
    private static let configureError: String? = {
        do {
            try Wearables.configure()
            return nil
        } catch {
            print("SDK: configure failed \(error)")
            return "\(error)"
        }
    }()

    init() {
        _ = Self.configureError
    }

    var body: some Scene {
        WindowGroup {
            ContentView(log: log, configureError: Self.configureError)
                .onAppear {
                    log.add("APP: launched")
                    if let error = Self.configureError {
                        log.add("SDK: configure failed \(error)")
                    } else {
                        log.add("SDK: configured")
                    }
                    if remoteTap == nil { remoteTap = RemoteTapProbe(log: log) }
                }
        }
    }
}
