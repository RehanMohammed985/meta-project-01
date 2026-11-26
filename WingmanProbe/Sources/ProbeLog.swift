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
