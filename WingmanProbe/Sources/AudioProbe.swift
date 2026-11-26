import AVFoundation
import Speech

/// THROWAWAY spike code. Routes the glasses' mic in over Bluetooth,
/// transcribes on device, and can speak through the glasses.
@MainActor
final class AudioProbe: ObservableObject {
    @Published var transcript = ""
    @Published var inputName = "not started"

    private let log: ProbeLog
    private let engine = AVAudioEngine()
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let synthesizer = AVSpeechSynthesizer()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    init(log: ProbeLog) {
        self.log = log
    }

    func start() async {
        guard !engine.isRunning else { return }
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
            let overBluetooth = session.currentRoute.inputs.contains { $0.portType == .bluetoothHFP }
            inputName = session.currentRoute.inputs.first?.portName ?? "none"
            log.add("MIC: input=\(inputName) bluetooth=\(overBluetooth)")

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.requiresOnDeviceRecognition = true
            self.request = request

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                log.add("MIC: input format invalid (no audio route)")
                return
            }
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }
            engine.prepare()
            try engine.start()
            log.add("MIC: listening at \(Int(format.sampleRate)) Hz")

            task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                let text = result?.bestTranscription.formattedString
                let message = error?.localizedDescription
                Task { @MainActor in
                    if let text { self?.transcript = text }
                    if let message { self?.log.add("MIC: recognition ended: \(message)") }
                }
            }
        } catch {
            log.add("MIC: error \(error.localizedDescription)")
        }
    }

    func speak(_ text: String) {
        synthesizer.speak(AVSpeechUtterance(string: text))
        log.add("VOICE: spoke \"\(text)\"")
    }
}
