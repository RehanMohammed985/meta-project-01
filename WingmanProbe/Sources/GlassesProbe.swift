import MWDATCamera
import MWDATCore
import MWDATInputs
import UIKit

/// THROWAWAY spike code. Registers with the Meta AI app, shows one live
/// camera frame, and logs any input event the toolkit reports.
@MainActor
final class GlassesProbe: ObservableObject {
    @Published var registration = "unknown"
    @Published var frame: UIImage?

    private let log: ProbeLog
    private let wearables = Wearables.shared
    private var session: DeviceSession?
    private var camera: Camera?
    private var tokens: [Any] = []
    private var frameCount = 0

    init(log: ProbeLog) {
        self.log = log
        Task { [weak self] in
            for await state in Wearables.shared.registrationStateStream() {
                self?.registration = "\(state)"
                self?.log.add("SDK: registration=\(state)")
            }
        }
    }

    func connect() {
        Task {
            do {
                try await wearables.startRegistration()
            } catch {
                log.add("SDK: registration error \(error)")
            }
        }
    }

    func handle(url: URL) {
        Task {
            do {
                _ = try await Wearables.shared.handleUrl(url)
                log.add("SDK: handled callback URL")
            } catch {
                log.add("SDK: callback error \(error)")
            }
        }
    }

    func startCamera() async {
        do {
            if try await wearables.checkPermissionStatus(.camera) != .granted {
                guard try await wearables.requestPermission(.camera) == .granted else {
                    log.add("CAM: permission denied")
                    return
                }
            }
            let session = try wearables.createSession(
                deviceSelector: AutoDeviceSelector(wearables: wearables))
            try session.start()
            self.session = session
            log.add("CAM: session start requested, state=\(session.state)")
            guard await waitUntilStarted(session) else {
                log.add("CAM: session never reached started, state=\(session.state)")
                return
            }
            log.add("CAM: session started")

            let config = StreamConfiguration(
                videoCodec: VideoCodec.hvc1,
                resolution: StreamingResolution.low,
                frameRate: 24)
            guard let camera = try session.addCamera(config: config) else {
                log.add("CAM: addCamera returned nil")
                return
            }
            self.camera = camera
            tokens.append(camera.stream.videoFramePublisher.listen { [weak self] videoFrame in
                let image = videoFrame.makeUIImage()
                Task { @MainActor in
                    guard let self, let image else { return }
                    self.frame = image
                    self.frameCount += 1
                    if self.frameCount == 1 {
                        self.log.add("CAM: first frame \(Int(image.size.width))x\(Int(image.size.height))")
                    }
                }
            })
            camera.stream.start()
            log.add("CAM: stream start requested")

            guard let inputs = try session.addInputs(configuration: InputsConfiguration()) else {
                log.add("TAP(sdk): addInputs returned nil")
                return
            }
            Task { [weak self] in
                for await event in inputs.events {
                    self?.log.add("TAP(sdk): \(event)")
                }
                self?.log.add("TAP(sdk): event stream ended")
            }
            log.add("TAP(sdk): listening")
        } catch {
            log.add("CAM: error \(error)")
        }
    }

    /// addCamera/addInputs throw `sessionIdle` until the session is `.started`.
    /// Waits up to 20 s for that state, logging each transition.
    private func waitUntilStarted(_ session: DeviceSession) async -> Bool {
        if session.state == .started { return true }
        let stream = session.stateStream()
        let log = self.log
        return await withTaskGroup(of: Bool.self) { group in
            group.addTask {
                for await state in stream {
                    await log.add("CAM: session state=\(state)")
                    if state == .started { return true }
                    if state == .stopped { return false }
                }
                return false
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: 20_000_000_000)
                return false
            }
            let result = await group.next() ?? false
            group.cancelAll()
            return result
        }
    }
}
