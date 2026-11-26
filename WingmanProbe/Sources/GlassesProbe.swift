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
    private var isStarting = false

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
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }
        guard session == nil else {
            log.add("CAM: already started")
            return
        }
        let session: DeviceSession
        do {
            if try await wearables.checkPermissionStatus(.camera) != .granted {
                guard try await wearables.requestPermission(.camera) == .granted else {
                    log.add("CAM: permission denied")
                    return
                }
            }
            session = try wearables.createSession(
                deviceSelector: AutoDeviceSelector(wearables: wearables))
            self.session = session
            let log = self.log
            // Subscribe before starting so no error is missed.
            tokens.append(session.errorPublisher.listen { error in
                Task { @MainActor in log.add("CAM: session error=\(error)") }
            })
            try session.start()
            log.add("CAM: session start requested, state=\(session.state)")
        } catch {
            log.add("CAM: error \(error)")
            resetSession()
            return
        }
        guard await waitUntilStarted(session) else {
            log.add("CAM: session never reached started, state=\(session.state)")
            resetSession()
            return
        }
        log.add("CAM: session started")

        do {
            try setUpCamera(session)
        } catch {
            log.add("CAM: error \(error)")
        }
        do {
            try setUpInputs(session)
        } catch {
            log.add("SDKIN: error \(error)")
        }
    }

    /// Lets "Start camera" be retried after a failed session start.
    private func resetSession() {
        session?.stop()
        session = nil
        camera = nil
        tokens.removeAll()
        log.add("CAM: session reset, you can retry")
    }

    private func setUpCamera(_ session: DeviceSession) throws {
        let config = StreamConfiguration(
            videoCodec: VideoCodec.hvc1,
            resolution: StreamingResolution.low,
            frameRate: 24)
        guard let camera = try session.addCamera(config: config) else {
            log.add("CAM: addCamera returned nil")
            return
        }
        self.camera = camera
        let log = self.log
        // Subscribe to everything before starting the stream.
        tokens.append(camera.stream.statePublisher.listen { state in
            Task { @MainActor in log.add("CAM: stream state=\(state)") }
        })
        tokens.append(camera.stream.errorPublisher.listen { error in
            Task { @MainActor in log.add("CAM: stream error=\(error)") }
        })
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
    }

    private func setUpInputs(_ session: DeviceSession) throws {
        guard let inputs = try session.addInputs(configuration: InputsConfiguration()) else {
            log.add("SDKIN: addInputs returned nil")
            return
        }
        let log = self.log
        tokens.append(inputs.statePublisher.listen { state in
            Task { @MainActor in log.add("SDKIN: state=\(state)") }
        })
        tokens.append(inputs.errorPublisher.listen { error in
            Task { @MainActor in log.add("SDKIN: error=\(error)") }
        })
        log.add("SDKIN: state=\(inputs.state)")
        Task { [weak self] in
            for await event in inputs.events {
                self?.log.add("TAP(sdk): \(event)")
            }
            self?.log.add("SDKIN: event stream ended")
        }
        log.add("SDKIN: listening")
    }

    /// addCamera/addInputs throw `sessionIdle` until the session is `.started`.
    /// Polls `session.state` (so a transition can never be missed between a
    /// check and a subscription) for up to 20 s, logging each change.
    private func waitUntilStarted(_ session: DeviceSession) async -> Bool {
        var last: DeviceSessionState?
        for _ in 0..<100 {
            let state = session.state
            if state != last {
                log.add("CAM: session state=\(state)")
                last = state
            }
            if state == .started { return true }
            if state == .stopped { return false }
            try? await Task.sleep(nanoseconds: 200_000_000)
        }
        return session.state == .started
    }
}
