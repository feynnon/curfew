import Foundation

// Until 2026-12-29 the app was called curfew. This file, scripts/migrate.sh and `OLD_HOST` in
// extension/src/background.js are all that still know the old name; they can go together once no
// installation from before is left.

let oldFolderName = "curfew"

/// Where the data lies: the new folder, or the old one as long as only that one holds any. So the new command,
/// started before the migration, never sees an empty folder and falls back to the (perhaps looser) defaults.
public func dataFolder(home: URL, env: [String: String]) -> URL {
    if let d = env["MOMBAN_DIR"] ?? env["CURFEW_DIR"] { return URL(fileURLWithPath: d) } // the old variable still keeps tests away from the real data
    let support = home.appendingPathComponent("Library/Application Support")
    let new = support.appendingPathComponent("momban"), old = support.appendingPathComponent(oldFolderName)
    return !holdsData(new) && holdsData(old) ? old : new
}
func holdsData(_ dir: URL) -> Bool {
    ["config.json", "state.json", "browser.json", "events.ndjson"].contains { FileManager.default.fileExists(atPath: dir.appendingPathComponent($0).path) }
}

/// For `momban doctor`: an old lock next to the new one would lock the screen twice.
public func oldInstallation(home: URL) -> String? {
    let left = ["Library/LaunchAgents/org.curfew.agent.plist", "Applications/Curfew.app"].filter { FileManager.default.fileExists(atPath: home.appendingPathComponent($0).path) }
    return left.isEmpty ? nil : "Die alte Installation (curfew) ist noch da: \(left.map { "~/" + $0 }.joined(separator: ", ")). scripts/install.sh zieht sie um."
}
