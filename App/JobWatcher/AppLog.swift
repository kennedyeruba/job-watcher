import Foundation
import os

/// The app's own log. Debug builds also append to `.logs/app.log` in the repo, so the coding
/// agent can read what happened without the owner pasting it.
enum AppLog {
    private static let logger = Logger(subsystem: "com.kennedyeruba.jobwatcher", category: "app")

    #if DEBUG
    /// `<repo>/.logs/app.log`, found from this source file's location at build time.
    private static let fileURL: URL? = {
        let repo = URL(filePath: #filePath)
            .deletingLastPathComponent() // App/JobWatcher/
            .deletingLastPathComponent() // App/
            .deletingLastPathComponent() // repo
        let directory = repo.appending(path: ".logs")
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return directory.appending(path: "app.log")
        } catch {
            return nil
        }
    }()
    #endif

    static func info(_ message: String) {
        logger.info("\(message, privacy: .public)")
        append("INFO", message)
    }

    static func error(_ message: String) {
        logger.error("\(message, privacy: .public)")
        append("ERROR", message)
    }

    private static func append(_ level: String, _ message: String) {
        #if DEBUG
        guard let fileURL else { return }
        let line = Data("\(Date().ISO8601Format()) \(level) \(message)\n".utf8)
        if let handle = try? FileHandle(forWritingTo: fileURL) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: line)
        } else {
            try? line.write(to: fileURL)
        }
        #endif
    }
}
