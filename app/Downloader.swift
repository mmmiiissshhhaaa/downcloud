import AVFoundation
import Foundation

struct Track: Identifiable, Codable, Equatable {
    var id: String { path }
    let path: String
    let meta: String

    var url: URL { URL(fileURLWithPath: path) }
    var title: String { url.deletingPathExtension().lastPathComponent }
}

/// Runs scdl.sh and publishes its progress to the panel.
@MainActor
final class Downloader: ObservableObject {
    enum Phase: Equatable {
        case idle
        case downloading(Double)
        case converting
        case done(Track)
        case failed(title: String, help: String)
    }

    @Published var phase: Phase = .idle
    @Published var link = ""
    @Published private(set) var recent: [Track] = []
    @Published var folder: URL {
        didSet { UserDefaults.standard.set(folder.path, forKey: "folder") }
    }

    private let script: URL
    private var process: Process?

    init(script: URL) {
        self.script = script
        let saved = UserDefaults.standard.string(forKey: "folder")
        folder = saved.map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
        if let data = UserDefaults.standard.data(forKey: "recent"),
           let tracks = try? JSONDecoder().decode([Track].self, from: data) {
            recent = tracks
        }
        forgetMissingFiles()
    }

    var isBusy: Bool {
        switch phase {
        case .downloading, .converting: return true
        default: return false
        }
    }

    func forgetMissingFiles() {
        recent.removeAll { !FileManager.default.fileExists(atPath: $0.path) }
    }

    func cancel() {
        process?.terminate()
    }

    func start() async {
        guard !isBusy else { return }
        let input = link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else {
            phase = .failed(title: "Paste a link first", help: "Copy a track link from SoundCloud.")
            return
        }
        phase = .downloading(0)

        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/bash")
        task.arguments = [script.path, input, folder.path]
        var env = ProcessInfo.processInfo.environment
        // Apps opened from Finder don't get Homebrew on their PATH.
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
        env["SCDL_PROGRESS"] = "1"
        env["PYTHONUTF8"] = "1"
        task.environment = env
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = pipe

        var log: [String] = []
        var file: String?
        do {
            try task.run()
            process = task
            for try await line in pipe.fileHandleForReading.bytes.lines {
                if line.hasPrefix("PROG ") {
                    let text = line.dropFirst(5).trimmingCharacters(in: CharacterSet(charactersIn: " %"))
                    if let value = Double(text) { advance(to: value / 100) }
                } else if line.hasPrefix("/"), line.hasSuffix(".mp3") {
                    file = line
                } else {
                    log.append(line)
                }
            }
            task.waitUntilExit()
        } catch {
            log.append("error: \(error.localizedDescription)")
        }
        process = nil

        if task.terminationReason == .uncaughtSignal {
            phase = .idle
        } else if let file, task.terminationStatus == 0 {
            let track = Track(path: file, meta: await describe(file))
            recent = Array(([track] + recent.filter { $0.path != file }).prefix(20))
            UserDefaults.standard.set(try? JSONEncoder().encode(recent), forKey: "recent")
            link = ""
            phase = .done(track)
        } else {
            phase = failure(from: log)
        }
    }

    private func advance(to value: Double) {
        // SoundCloud streams report estimated sizes, so the raw percentage can
        // jump backwards. Only ever move the bar forward.
        guard case .downloading(let current) = phase else { return }
        if value >= 1 {
            phase = .converting
        } else if value > current {
            phase = .downloading(value)
        }
    }

    private func describe(_ path: String) async -> String {
        var parts: [String] = []
        let asset = AVURLAsset(url: URL(fileURLWithPath: path))
        if let duration = try? await asset.load(.duration) {
            let seconds = Int(duration.seconds.rounded())
            parts.append(String(format: "%d:%02d", seconds / 60, seconds % 60))
        }
        if let size = try? FileManager.default.attributesOfItem(atPath: path)[.size] as? Int64 {
            parts.append(ByteCountFormatter.string(fromByteCount: size, countStyle: .file))
        }
        return parts.joined(separator: " · ")
    }

    private func failure(from log: [String]) -> Phase {
        let text = log.joined(separator: "\n")
        if text.contains("No suitable extractor") {
            return .failed(title: "That isn’t a single track",
                           help: "Playlists, albums and profiles aren’t supported. Open one track and copy its link.")
        }
        if text.contains("no SoundCloud link found") {
            return .failed(title: "That isn’t a SoundCloud link", help: "Copy a track link from SoundCloud.")
        }
        if text.contains("Requested format is not available") || text.contains("DRM") {
            return .failed(title: "This track can’t be downloaded",
                           help: "SoundCloud only offers a preview or a protected stream.")
        }
        let reason = log.last { $0.hasPrefix("ERROR:") } ?? log.last { $0.hasPrefix("error:") }
        return .failed(title: "Download failed", help: reason ?? "Check your connection and try again.")
    }
}
