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
