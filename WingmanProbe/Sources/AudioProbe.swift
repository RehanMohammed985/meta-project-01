import AVFoundation
import Speech

/// Thread-safe holder so the audio-thread tap always feeds the current request.
private final class RequestBox: @unchecked Sendable {
    private let lock = NSLock()
    private var request: SFSpeechAudioBufferRecognitionRequest?

    func set(_ new: SFSpeechAudioBufferRecognitionRequest?) {
        lock.lock()
        request = new
        lock.unlock()
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        lock.lock()
        let current = request
        lock.unlock()
        current?.append(buffer)
    }
}

/// THROWAWAY spike code. Routes the glasses' mic in over Bluetooth,
/// transcribes on device, and can speak through the glasses. Also loops
/// silence so the app counts as "now playing" and can receive media taps.
@MainActor
final class AudioProbe: ObservableObject {
    @Published var transcript = ""
    @Published var inputName = "not started"

    private let log: ProbeLog
    private let engine = AVAudioEngine()
    private let silence = AVAudioPlayerNode()
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let synthesizer = AVSpeechSynthesizer()
    private let box = RequestBox()
    private var task: SFSpeechRecognitionTask?
    private var finishedText = ""
    private var currentText = ""
    private var isStarting = false
    private var generation = 0
    private var consecutiveFailures = 0

    init(log: ProbeLog) {
        self.log = log
        NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.log.add("MIC: engine configuration changed, running=\(self.engine.isRunning)")
            }
        }
    }

    func start() async {
        guard !engine.isRunning, !isStarting else { return }
        isStarting = true
        defer { isStarting = false }

        guard await AVAudioApplication.requestRecordPermission() else {
            log.add("MIC: microphone permission denied")
            return
        }
        let speechStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
        guard speechStatus == .authorized else {
            log.add("MIC: speech recognition permission denied")
            return
        }
        guard let recognizer, recognizer.supportsOnDeviceRecognition else {
            log.add("MIC: on-device recognition unavailable")
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.allowBluetoothHFP])
            try session.setActive(true)
            if let glasses = session.availableInputs?.first(where: { $0.portType == .bluetoothHFP }) {
                try session.setPreferredInput(glasses)
            }
            logRoute("at start")

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                log.add("MIC: input format invalid (no audio route)")
                return
            }
            let box = self.box
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                box.append(buffer)
            }

            if silence.engine == nil { engine.attach(silence) }
            let outputFormat = engine.mainMixerNode.outputFormat(forBus: 0)
            engine.connect(silence, to: engine.mainMixerNode, format: outputFormat)
            engine.prepare()
            try engine.start()
            log.add("MIC: listening at \(Int(format.sampleRate)) Hz")

            if let buffer = AVAudioPCMBuffer(
                pcmFormat: outputFormat,
                frameCapacity: AVAudioFrameCount(outputFormat.sampleRate)),
                let channels = buffer.floatChannelData {
                buffer.frameLength = buffer.frameCapacity
                for channel in 0..<Int(outputFormat.channelCount) {
                    memset(channels[channel], 0, Int(buffer.frameLength) * MemoryLayout<Float>.size)
                }
                silence.scheduleBuffer(buffer, at: nil, options: .loops, completionHandler: nil)
                silence.play()
                log.add("TAP(media): silent playback running")
            } else {
                log.add("TAP(media): could not start silent playback")
            }

            beginRecognition()
            Task {
                try? await Task.sleep(for: .seconds(2))
                logRoute("after 2s")
            }
        } catch {
            engine.inputNode.removeTap(onBus: 0)
            log.add("MIC: error \(error.localizedDescription)")
        }
    }

    func speak(_ text: String) {
        synthesizer.speak(AVSpeechUtterance(string: text))
        log.add("VOICE: spoke \"\(text)\"")
        logRoute("at speak")
    }

    private func beginRecognition() {
        guard engine.isRunning, let recognizer else { return }
        generation += 1
        let expected = generation
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = true
        box.set(request)
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let message = error?.localizedDescription
            Task { @MainActor in
                self?.handle(generation: expected, text: text, isFinal: isFinal, errorMessage: message)
            }
        }
    }

    private func handle(generation expected: Int, text: String?, isFinal: Bool, errorMessage: String?) {
        guard expected == generation else { return }
        if let text {
            if !text.isEmpty { consecutiveFailures = 0 }
            currentText = text
            transcript = finishedText + currentText
        }
        guard isFinal || errorMessage != nil else { return }

        // This recognition task is over: ignore anything else it sends.
        generation += 1
        box.set(nil)
        if !currentText.isEmpty { finishedText += currentText + " " }
        currentText = ""
        if let errorMessage {
            consecutiveFailures += 1
            // Quiet periods end tasks with an error; log only the first few in a row.
            if consecutiveFailures <= 3 { log.add("MIC: recognition ended: \(errorMessage)") }
        } else {
            consecutiveFailures = 0
        }
        // Never give up: back off from 0.5 s up to 5 s while errors repeat.
        let delay = min(0.5 * Double(max(consecutiveFailures, 1)), 5.0)
        Task {
            try? await Task.sleep(for: .seconds(delay))
            beginRecognition()
        }
    }

    private func logRoute(_ label: String) {
        let route = AVAudioSession.sharedInstance().currentRoute
        let inputs = route.inputs.map { "\($0.portName)[\($0.portType.rawValue)]" }.joined(separator: ",")
        let outputs = route.outputs.map { "\($0.portName)[\($0.portType.rawValue)]" }.joined(separator: ",")
        let overBluetooth = route.inputs.contains { $0.portType == .bluetoothHFP }
        inputName = route.inputs.first?.portName ?? "none"
        log.add("MIC: route \(label) in=\(inputs) out=\(outputs) bluetooth=\(overBluetooth)")
    }
}
