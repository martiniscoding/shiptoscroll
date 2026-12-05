import XCTest
@testable import ShipToScrollKit

/// Push detection (CLAUDE.md section 4.1), against real git repos made in a
/// temp folder: a bare "remote" and a clone that pushes to it.
final class PushWatcherTests: XCTestCase {

    private var root: URL!

    override func setUpWithError() throws {
        try XCTSkipIf(!Self.hasGit, "git is not available")
        root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("sts-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let root { try? FileManager.default.removeItem(at: root) }
    }

    // MARK: Reflog parsing

    func testCountsRealPushesInARealReflog() throws {
        let repo = try makeRepoWithRemote()

        // Nothing pushed yet, so there is no remotes reflog at all.
        XCTAssertEqual(pushCount(in: repo, after: 0), 0)

        try commit(in: repo, file: "a.txt", text: "one")
        try git(["push", "-u", "origin", "main"], in: repo)
        XCTAssertEqual(pushCount(in: repo, after: 0), 1, "one push should be seen")

        let afterFirst = reflogSize(in: repo)
        try commit(in: repo, file: "b.txt", text: "two")
        try git(["push"], in: repo)
        XCTAssertEqual(pushCount(in: repo, after: afterFirst), 1,
                       "only the new line counts, not the history")
        XCTAssertEqual(pushCount(in: repo, after: 0), 2)
    }

    func testPushThatMovesNothingDoesNotCount() throws {
        let repo = try makeRepoWithRemote()
        try commit(in: repo, file: "a.txt", text: "one")
        try git(["push", "-u", "origin", "main"], in: repo)

        let afterFirst = reflogSize(in: repo)
        // Pushing again with no new commits writes nothing, or writes a line
        // whose before and after hashes match. Either way: no credit.
        try? git(["push"], in: repo)
        XCTAssertEqual(pushCount(in: repo, after: afterFirst), 0,
                       "an empty push must not fill the vault")
    }

    func testIgnoresHistoryFromBeforeWeStartedWatching() throws {
        let repo = try makeRepoWithRemote()
        for i in 0..<3 {
            try commit(in: repo, file: "f\(i).txt", text: "x")
            try git(i == 0 ? ["push", "-u", "origin", "main"] : ["push"], in: repo)
        }
        // A watcher starting now records the current size and credits nothing.
        let now = reflogSize(in: repo)
        XCTAssertEqual(pushCount(in: repo, after: now), 0)
    }

    // MARK: Finding repos

    func testFindsReposUnderAFolder() throws {
        let a = root.appendingPathComponent("code/project-a")
        let b = root.appendingPathComponent("code/project-b")
        for url in [a, b] {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try git(["init", "-q"], in: url)
        }
        // A plain folder with no .git must not be listed.
        try FileManager.default.createDirectory(
            at: root.appendingPathComponent("code/notes"), withIntermediateDirectories: true)

        let found = PushWatcher.findRepos(under: root.appendingPathComponent("code"))
        XCTAssertEqual(found.map(\.lastPathComponent), ["project-a", "project-b"])
    }

    func testAFolderThatIsItselfARepoIsFound() throws {
        let repo = root.appendingPathComponent("solo")
        try FileManager.default.createDirectory(at: repo, withIntermediateDirectories: true)
        try git(["init", "-q"], in: repo)
        XCTAssertEqual(PushWatcher.findRepos(under: repo).map(\.lastPathComponent), ["solo"])
    }

    // MARK: Helpers

    private static var hasGit: Bool {
        FileManager.default.isExecutableFile(atPath: "/usr/bin/git")
    }

    /// A working repo whose origin is a bare repo next door, so `git push`
    /// writes a real reflog without touching the network.
    private func makeRepoWithRemote() throws -> URL {
        let remote = root.appendingPathComponent("remote.git")
        let repo = root.appendingPathComponent("work")
        try FileManager.default.createDirectory(at: remote, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: repo, withIntermediateDirectories: true)

        try git(["init", "--bare", "-q", "-b", "main"], in: remote)
        try git(["init", "-q", "-b", "main"], in: repo)
        try git(["config", "user.email", "test@example.com"], in: repo)
        try git(["config", "user.name", "Test"], in: repo)
        try git(["remote", "add", "origin", remote.path], in: repo)
        return repo
    }

    private func commit(in repo: URL, file: String, text: String) throws {
        try text.write(to: repo.appendingPathComponent(file), atomically: true, encoding: .utf8)
        try git(["add", "."], in: repo)
        try git(["commit", "-q", "-m", "add \(file)"], in: repo)
    }

    private var remotesDir: String { ".git/logs/refs/remotes" }

    private func reflogs(in repo: URL) -> [URL] {
        let dir = repo.appendingPathComponent(remotesDir)
        guard let walker = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: nil)
        else { return [] }
        return walker.compactMap { $0 as? URL }.filter { url in
            var isDir: ObjCBool = false
            FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
            return !isDir.boolValue
        }
    }

    private func reflogSize(in repo: URL) -> UInt64 {
        reflogs(in: repo).reduce(0) { total, url in
            let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
            return total + ((attrs?[.size] as? UInt64) ?? 0)
        }
    }

    private func pushCount(in repo: URL, after offset: UInt64) -> Int {
        reflogs(in: repo).reduce(0) { $0 + PushWatcher.countPushes(in: $1, after: offset) }
    }

    @discardableResult
    private func git(_ args: [String], in dir: URL) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = args
        process.currentDirectoryURL = dir
        // Keep the developer's own git config out of the test.
        process.environment = ["GIT_CONFIG_GLOBAL": "/dev/null",
                               "GIT_CONFIG_SYSTEM": "/dev/null",
                               "HOME": dir.path,
                               "PATH": "/usr/bin:/bin"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        process.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let output = String(data: data, encoding: .utf8) ?? ""
        if process.terminationStatus != 0 {
            throw NSError(domain: "git", code: Int(process.terminationStatus),
                          userInfo: [NSLocalizedDescriptionKey: "git \(args.joined(separator: " ")): \(output)"])
        }
        return output
    }
}
