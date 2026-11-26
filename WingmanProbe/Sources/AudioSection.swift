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
