# Wingman Probe (Plan 1 of 3) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a throwaway iPhone app that answers the five hardware questions the Wingman design rests on, using the loaned Ray-Ban Meta glasses.

**Architecture:** One SwiftUI screen with three independent probes (audio, tap, glasses SDK) that all write to a shared on-screen log. Tasks 1–3 use only Apple frameworks; Task 4 adds Meta's Wearables Device Access Toolkit. Nothing here is kept: the output is `docs/superpowers/probe-results.md`.

**Tech Stack:** Swift 5 language mode, SwiftUI, AVFoundation, Speech, MediaPlayer, XcodeGen 2.x, Xcode 27, Meta Wearables Device Access Toolkit 1.1.0 (`MWDATCore`, `MWDATCamera`, `MWDATInputs`).

**Spec:** `docs/superpowers/specs/2026-11-25-wingman-design.md`

## Why this is split

The spec's build order starts with a spike whose answers decide how the real
app is built (which trigger, whether live camera frames exist, whether a free
Apple ID is enough). So the spec becomes three plans:

1. **This plan:** the probe.
2. Tap-for-a-line, audio only. Written after the probe results are in.
3. People memory, face matching, recaps, forget.

## Global Constraints

- Total spend is zero dollars: free Apple ID signing only, no Apple Developer Program, no paid services. The probe makes no Claude API calls.
- Raw audio is never stored or uploaded.
- Photos and frames never leave the phone; the probe shows one frame on screen and saves nothing.
- The glasses' capture LED is never covered or suppressed.
- Minimum iOS for Meta's toolkit is 17.2; this project targets iOS 18.0.
- Meta toolkit version is pinned to exactly 1.1.0.
- This is a spike: no unit tests. Each task is verified by a clean build, and the hardware questions by the manual checklist in Task 5. Code is labeled throwaway.

## The five questions

| # | Question | Decides |
|---|---|---|
| Q1 | Does the glasses' mic transcribe another person at arm's length? | Whether the whole idea works |
| Q2 | Does a temple tap reach the app, by media commands or by the toolkit's input events? | Trigger design (fallback: spoken keyword) |
| Q3 | Does the toolkit deliver a camera frame from this pair? | Live face refresher (fallback: photo import) |
| Q4 | Do listening and tap detection keep working with the phone locked? | Pocket use |
| Q5 | Does all of it work signed with a free Apple ID? | The zero-dollar constraint |

Q5 matters because Meta's sample app uses two entitlements
(`com.apple.developer.networking.HotspotConfiguration` and
`com.apple.developer.networking.wifi-info`) that free Apple IDs are
generally not allowed to sign. The probe is built without them on purpose.

## File structure

```
WingmanProbe/
  project.yml                     XcodeGen project definition
  Sources/
    WingmanProbeApp.swift         App entry
    ProbeLog.swift                Shared timestamped log
    ContentView.swift             Screen: sections + log
    AudioProbe.swift              Q1, Q4: mic route, transcription, speak
    AudioSection.swift            UI for AudioProbe
    RemoteTapProbe.swift          Q2a: media remote commands
    GlassesProbe.swift            Q2b, Q3: registration, frame, input events
    GlassesSection.swift          UI for GlassesProbe
docs/superpowers/probe-results.md Answers to Q1–Q5
```

---

### Task 1: Project scaffold and log

**Files:**
- Create: `WingmanProbe/project.yml`
- Create: `WingmanProbe/Sources/ProbeLog.swift`
- Create: `WingmanProbe/Sources/ContentView.swift`
- Create: `WingmanProbe/Sources/WingmanProbeApp.swift`

**Interfaces:**
- Produces: `ProbeLog` (`@MainActor final class`, `ObservableObject`) with `func add(_ line: String)` and `@Published private(set) var lines: [String]`. `ContentView(log: ProbeLog)`.

- [ ] **Step 1: Initialise git**

```bash
git init && printf '*.xcodeproj\nDerivedData/\n.DS_Store\n' > .gitignore
```

- [ ] **Step 2: Write `WingmanProbe/project.yml`**

```yaml
name: WingmanProbe
options:
  deploymentTarget:
    iOS: "18.0"
targets:
  WingmanProbe:
    type: application
    platform: iOS
    sources: [Sources]
    info:
      path: Sources/Info.plist
      properties:
        CFBundleDisplayName: Wingman Probe
        UILaunchScreen: {}
        UIBackgroundModes: [audio, bluetooth-central, bluetooth-peripheral, processing]
        NSMicrophoneUsageDescription: Listens through your glasses' microphone to test transcription.
        NSSpeechRecognitionUsageDescription: Turns what the glasses hear into text on this phone.
        NSBluetoothAlwaysUsageDescription: Needed to connect to Meta AI Glasses
        NSBluetoothPeripheralUsageDescription: Needed to connect to Meta AI Glasses
        NSLocalNetworkUsageDescription: This lets your phone find and connect to your glasses over Wi-Fi.
        NSBonjourServices: [_bonjour._tcp]
        CFBundleURLTypes:
          - CFBundleTypeRole: Editor
            CFBundleURLName: com.wingman.probe
            CFBundleURLSchemes: [wingmanprobe]
        MWDAT:
          AppLinkURLScheme: wingmanprobe://
          MetaAppID: ""
          ClientToken: ""
          TeamID: $(DEVELOPMENT_TEAM)
          Analytics:
            OptOut: true
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.wingman.probe
        SWIFT_VERSION: "5.0"
        CODE_SIGN_STYLE: Automatic
        TARGETED_DEVICE_FAMILY: "1"
```

- [ ] **Step 3: Write `WingmanProbe/Sources/ProbeLog.swift`**

```swift
import Foundation

/// THROWAWAY spike code. Shared timestamped log shown on screen.
@MainActor
final class ProbeLog: ObservableObject {
    @Published private(set) var lines: [String] = []

    func add(_ line: String) {
        let time = Date().formatted(date: .omitted, time: .standard)
        lines.append("\(time)  \(line)")
        print(line)
    }
}
```

- [ ] **Step 4: Write `WingmanProbe/Sources/ContentView.swift`**

```swift
import SwiftUI

struct ContentView: View {
    @ObservedObject var log: ProbeLog

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Wingman Probe").font(.title2.bold())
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
```

- [ ] **Step 5: Write `WingmanProbe/Sources/WingmanProbeApp.swift`**

```swift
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
```

- [ ] **Step 6: Generate and build**

```bash
xcodegen generate --spec WingmanProbe/project.yml && xcodebuild -project WingmanProbe/WingmanProbe.xcodeproj -scheme WingmanProbe -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build | tail -3
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 7: Commit**

```bash
git add .gitignore WingmanProbe docs && git commit -m "chore: scaffold Wingman probe app"
```

---

### Task 2: Audio probe (Q1, Q4)

**Files:**
- Create: `WingmanProbe/Sources/AudioProbe.swift`
- Create: `WingmanProbe/Sources/AudioSection.swift`
- Modify: `WingmanProbe/Sources/ContentView.swift` (the "Sections are added here" comment)

**Interfaces:**
- Consumes: `ProbeLog.add(_:)`.
- Produces: `AudioProbe(log: ProbeLog)` with `func start() async`, `func speak(_ text: String)`, `@Published var transcript: String`, `@Published var inputName: String`. `AudioSection(log: ProbeLog)`.

The audio session is deliberately not `.mixWithOthers`: a mixable session
never becomes the "now playing" app, and Task 3 needs that to receive taps.

- [ ] **Step 1: Write `WingmanProbe/Sources/AudioProbe.swift`**

```swift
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
```

- [ ] **Step 2: Write `WingmanProbe/Sources/AudioSection.swift`**

```swift
import SwiftUI

struct AudioSection: View {
    @StateObject private var audio: AudioProbe

    init(log: ProbeLog) {
        _audio = StateObject(wrappedValue: AudioProbe(log: log))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Mic input: \(audio.inputName)").font(.subheadline)
            Text(audio.transcript.isEmpty ? "(nothing heard yet)" : audio.transcript)
                .frame(maxWidth: .infinity, minHeight: 60, alignment: .topLeading)
            HStack {
                Button("Start listening") { Task { await audio.start() } }
                Button("Speak test") { audio.speak("Wingman test. Can you hear this?") }
            }
            .buttonStyle(.bordered)
        }
    }
}
```

- [ ] **Step 3: Add the section to `ContentView.swift`**

Replace `// Sections are added here by later tasks.` with:

```swift
            AudioSection(log: log)
            // Sections are added here by later tasks.
```

- [ ] **Step 4: Regenerate and build**

```bash
xcodegen generate --spec WingmanProbe/project.yml && xcodebuild -project WingmanProbe/WingmanProbe.xcodeproj -scheme WingmanProbe -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build | tail -3
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 5: Commit**

```bash
git add WingmanProbe && git commit -m "feat: audio probe for glasses mic, transcription and voice"
```

---

### Task 3: Media-command tap probe (Q2a)

**Files:**
- Create: `WingmanProbe/Sources/RemoteTapProbe.swift`
- Modify: `WingmanProbe/Sources/WingmanProbeApp.swift`

**Interfaces:**
- Consumes: `ProbeLog.add(_:)`.
- Produces: `RemoteTapProbe(log: ProbeLog)`; holding an instance keeps the handlers registered.

- [ ] **Step 1: Write `WingmanProbe/Sources/RemoteTapProbe.swift`**

```swift
import MediaPlayer

/// THROWAWAY spike code. Logs any media remote command, which is how a
/// temple tap (documented by Meta as play/pause) would reach a normal app.
@MainActor
final class RemoteTapProbe {
    init(log: ProbeLog) {
        let center = MPRemoteCommandCenter.shared()
        let commands: [(String, MPRemoteCommand)] = [
            ("play", center.playCommand),
            ("pause", center.pauseCommand),
            ("togglePlayPause", center.togglePlayPauseCommand),
            ("nextTrack", center.nextTrackCommand),
            ("previousTrack", center.previousTrackCommand),
        ]
        for (name, command) in commands {
            command.isEnabled = true
            command.addTarget { _ in
                Task { @MainActor in log.add("TAP(media): \(name)") }
                return .success
            }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: "Wingman Probe",
            MPNowPlayingInfoPropertyPlaybackRate: 1.0,
        ]
        log.add("TAP(media): handlers registered")
    }
}
```

- [ ] **Step 2: Hold it in the app**

Replace the whole of `WingmanProbe/Sources/WingmanProbeApp.swift` with:

```swift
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
```

- [ ] **Step 3: Regenerate and build**

```bash
xcodegen generate --spec WingmanProbe/project.yml && xcodebuild -project WingmanProbe/WingmanProbe.xcodeproj -scheme WingmanProbe -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build | tail -3
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 4: Commit**

```bash
git add WingmanProbe && git commit -m "feat: media-command tap probe"
```

---

### Task 4: Glasses SDK probe (Q2b, Q3)

**Files:**
- Modify: `WingmanProbe/project.yml`
- Create: `WingmanProbe/Sources/GlassesProbe.swift`
- Create: `WingmanProbe/Sources/GlassesSection.swift`
- Modify: `WingmanProbe/Sources/ContentView.swift`
- Modify: `WingmanProbe/Sources/WingmanProbeApp.swift`

**Interfaces:**
- Consumes: `ProbeLog.add(_:)`.
- Produces: `GlassesProbe(log: ProbeLog)` with `func connect()`, `func startCamera() async`, `func handle(url: URL)`, `@Published var registration: String`, `@Published var frame: UIImage?`. `GlassesSection(log: ProbeLog)`.

**API sources.** Every Meta call below was taken from the 1.1.0 CameraAccess
sample or the 1.1 API reference, with two exceptions that could not be read
and may need a one-line fix at compile time:

- `InputsConfiguration()` — the reference names the type but its initializer
  was not visible. Check
  `https://wearables.developer.meta.com/docs/reference/ios_swift/dat/1.1/mwdatinputs_inputs`.
- The return type of `.listen { }` — the sample stores it in a token bag.
  Here it is kept alive in an `[Any]` array.

If `MWDATInputs` is not offered as a package product, delete the three
`MWDATInputs` lines (the dependency, the import, and the `addInputs` block),
record "Q2b: not available" and continue.

- [ ] **Step 1: Add the package to `project.yml`**

Add at the top level, after `options:`:

```yaml
packages:
  MWDAT:
    url: https://github.com/meta/meta-wearables-dat-ios
    exactVersion: 1.1.0
```

Add under `targets.WingmanProbe`, after `sources:`:

```yaml
    dependencies:
      - package: MWDAT
        product: MWDATCore
      - package: MWDAT
        product: MWDATCamera
      - package: MWDAT
        product: MWDATInputs
```

- [ ] **Step 2: Write `WingmanProbe/Sources/GlassesProbe.swift`**

```swift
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

            let inputs = try session.addInputs(configuration: InputsConfiguration())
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
}
```

- [ ] **Step 3: Write `WingmanProbe/Sources/GlassesSection.swift`**

```swift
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
```

- [ ] **Step 4: Add the section to `ContentView.swift`**

Replace `// Sections are added here by later tasks.` with:

```swift
            GlassesSection(log: log)
```

- [ ] **Step 5: Configure the SDK at launch**

In `WingmanProbe/Sources/WingmanProbeApp.swift`, add `import MWDATCore` under
`import SwiftUI`, and add this initializer inside `WingmanProbeApp`, above
`var body`:

```swift
    init() {
        do {
            try Wearables.configure()
        } catch {
            print("SDK: configure failed \(error)")
        }
    }
```

- [ ] **Step 6: Regenerate and build**

```bash
xcodegen generate --spec WingmanProbe/project.yml && xcodebuild -project WingmanProbe/WingmanProbe.xcodeproj -scheme WingmanProbe -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build | tail -20
```

Expected: `** BUILD SUCCEEDED **`. If it fails on `InputsConfiguration()` or
the `listen` token, apply the fixes described under "API sources" above.

- [ ] **Step 7: Commit**

```bash
git add WingmanProbe && git commit -m "feat: glasses SDK probe for camera frames and input events"
```

---

### Task 5: Run on the iPhone and record answers

This task needs the owner, the iPhone and the glasses. An agent prepares the
steps and writes the results file; the owner does the hands-on parts.

**Files:**
- Create: `docs/superpowers/probe-results.md`

- [ ] **Step 1: One-time phone setup (owner)**

1. Meta AI app → Settings → App Info → tap the version number five times → turn Developer Mode on.
2. iPhone → Settings → Privacy & Security → Developer Mode → on (restarts the phone).
3. Xcode → Settings → Accounts → add your Apple ID.

- [ ] **Step 2: Install (owner)**

```bash
open WingmanProbe/WingmanProbe.xcodeproj
```

In Xcode: select the WingmanProbe target → Signing & Capabilities → choose
your Personal Team → plug in the iPhone → Run. On first launch, trust the
developer under iPhone Settings → General → VPN & Device Management.

**Q5 checkpoint:** if signing fails, copy the exact error into the results file.

- [ ] **Step 3: Run the checklist (owner, wearing the glasses, with a friend)**

> Superseded: the app's log lines changed during review. Use
> `docs/superpowers/probe-checklist.md`, which matches the final build. The
> table below is the original and is kept only for history.

| Check | Do this | Pass means |
|---|---|---|
| Q1 | Tap "Start listening". Friend speaks two sentences from arm's length. | Log shows `bluetooth=true` and the transcript is mostly right |
| Voice | Tap "Speak test". | You hear it in the glasses, not the phone |
| Q2a | After "Speak test", tap the right temple once, then twice. | Log shows `TAP(media): ...` |
| Q3 | Tap "Connect glasses", approve in Meta AI, return, tap "Start camera". | Log shows `CAM: first frame` and the picture appears; the glasses' LED is on |
| Q2b | With the camera running, tap the temple and press the capture button. | Log shows `TAP(sdk): ...` |
| Q4 | Lock the phone. Friend speaks, you tap the temple. Wait 3 minutes, repeat. Unlock. | Transcript and tap lines continued while locked |

- [ ] **Step 4: Write `docs/superpowers/probe-results.md`**

For each of Q1–Q5 record: pass or fail, the relevant log lines copied
verbatim, and one sentence on what it means for Plan 2. Then state the
decisions:

- Trigger: media command, toolkit input event, or spoken keyword.
- Camera: live frames, or photo-import fallback.
- Signing: free Apple ID works, or what blocked it.

- [ ] **Step 5: Commit**

```bash
git add docs/superpowers/probe-results.md && git commit -m "docs: record Wingman probe results"
```
