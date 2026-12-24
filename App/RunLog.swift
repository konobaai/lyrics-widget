import ActivityKit
import Foundation
import UIKit

/// Records when each update was sent, to show whether iOS paused the app. Holds no song names.
struct RunLog {
    private(set) var updates = 0
    private(set) var longestPause: TimeInterval = 0

    private var lastTick = Date.now
    private let file: FileHandle?

    init(keepsAwake: Bool) {
        let name = "run-\(Int(Date.now.timeIntervalSince1970)).csv"
        let url = URL.documentsDirectory.appending(path: name)
        let frequent = ActivityAuthorizationInfo().frequentPushesEnabled
        let header = "# location=\(keepsAwake) frequentUpdates=\(frequent) ios=\(UIDevice.current.systemVersion)\n"
            + "time,app,unlocked,awake,pause,position\n"
        try? Data(header.utf8).write(to: url)
        file = try? FileHandle(forWritingTo: url)
        _ = try? file?.seekToEnd()
    }

    /// Call on every pass of the loop. Returns the time since the previous pass.
    mutating func tick() -> TimeInterval {
        let pause = Date.now.timeIntervalSince(lastTick)
        lastTick = .now
        longestPause = max(longestPause, pause)
        return pause
    }

    mutating func recordUpdate(pause: TimeInterval, position: TimeInterval, isAwake: Bool) {
        updates += 1
        let app = UIApplication.shared
        let state = app.applicationState == .background ? "background" : "foreground"
        let row = String(format: "%.1f,%@,%d,%d,%.2f,%.1f\n", Date.now.timeIntervalSince1970, state,
                         app.isProtectedDataAvailable ? 1 : 0, isAwake ? 1 : 0, pause, position)
        try? file?.write(contentsOf: Data(row.utf8))
    }
}
