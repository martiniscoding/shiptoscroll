import Foundation

/// Watches local git repos for pushes (CLAUDE.md section 4.1).
///
/// No GitHub login and no network. When git pushes, it appends a line to
/// `.git/logs/refs/remotes/<remote>/<branch>` containing the words
/// "update by push". We watch those files with a `DispatchSource` and count
/// new lines. That works for private repos, work repos and any host, and we
/// never read a byte of code.
///
/// The one limitation to document: only pushes made from this Mac count.
public final class PushWatcher {

    /// Called with the repo's folder name when a push lands.
    public var onPush: ((String) -> Void)?

    private struct Watch {
        let repo: URL
        var sources: [DispatchSource] = []
        /// Byte length of each reflog we have already accounted for, so a
        /// relaunch does not re-credit history (section 4.1: ignore entries
        /// that existed before we started watching).
        var sizes: [String: UInt64] = [:]
    }

    private var watches: [URL: Watch] = [:]
    private let queue = DispatchQueue(label: "com.shiptoscroll.push", qos: .utility)

    public init() {}

    // MARK: Finding repos

    /// Every git repo directly under a folder, plus the folder itself if it
    /// is one. Onboarding points this at `~/code` and pre-selects what it
    /// finds (CLAUDE.md section 5.1 step 3).
    public static func findRepos(under folder: URL, maxDepth: Int = 2) -> [URL] {
        var found: [URL] = []
        var frontier: [(URL, Int)] = [(folder, 0)]
        let fm = FileManager.default

        while let (dir, depth) = frontier.popLast() {
            if fm.fileExists(atPath: dir.appendingPathComponent(".git").path) {
                found.append(dir)
                continue  // do not descend into a repo looking for more
            }
            guard depth < maxDepth else { continue }
            let children = (try? fm.contentsOfDirectory(at: dir,
                                                        includingPropertiesForKeys: [.isDirectoryKey],
                                                        options: [.skipsHiddenFiles])) ?? []
            for child in children {
                let isDir = (try? child.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
                if isDir { frontier.append((child, depth + 1)) }
            }
        }
        return found.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    // MARK: Watching

    public func watch(repos: [URL]) {
        stop()
        for repo in repos { addWatch(repo) }
    }

    public func stop() {
        for (_, watch) in watches {
            for source in watch.sources { source.cancel() }
        }
        watches.removeAll()
    }

    private func addWatch(_ repo: URL) {
        let remotesDir = repo.appendingPathComponent(".git/logs/refs/remotes")
        var watch = Watch(repo: repo)

        // Record what is already there so old pushes never count.
        for log in Self.reflogs(in: remotesDir) {
            watch.sizes[log.path] = Self.size(of: log)
        }

        // Watch the directory itself: a push to a brand new branch creates a
        // file rather than appending to one, and only the directory sees that.
        if let source = makeSource(for: remotesDir, repo: repo) {
            watch.sources.append(source)
        }
        // And each existing reflog, for the ordinary append case.
        for log in Self.reflogs(in: remotesDir) {
            if let source = makeSource(for: log, repo: repo) {
                watch.sources.append(source)
            }
        }

        watches[repo] = watch
    }

    private func makeSource(for url: URL, repo: URL) -> DispatchSource? {
        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return nil }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .rename, .delete],
            queue: queue)

        source.setEventHandler { [weak self] in
            self?.rescan(repo)
        }
        source.setCancelHandler { close(fd) }
        source.resume()
        return source as? DispatchSource
    }

    /// Something changed under this repo's remotes folder. Work out whether
    /// any reflog grew, and if so how many pushes that was.
    private func rescan(_ repo: URL) {
        queue.async { [weak self] in
            guard let self, var watch = self.watches[repo] else { return }
            let remotesDir = repo.appendingPathComponent(".git/logs/refs/remotes")
            var pushes = 0

            for log in Self.reflogs(in: remotesDir) {
                let previous = watch.sizes[log.path]
                let now = Self.size(of: log)

                if let previous {
                    guard now > previous else {
                        // Rewritten or truncated: resync without crediting.
                        watch.sizes[log.path] = now
                        continue
                    }
                    pushes += Self.countPushes(in: log, after: previous)
                } else {
                    // A reflog we have not seen: a push to a new branch. Only
                    // the new lines count, which here is all of them.
                    pushes += Self.countPushes(in: log, after: 0)
                    // Start watching the new file too.
                    if let source = self.makeSource(for: log, repo: repo) {
                        watch.sources.append(source)
                    }
                }
                watch.sizes[log.path] = now
            }

            self.watches[repo] = watch
            guard pushes > 0 else { return }
            let name = repo.lastPathComponent
            DispatchQueue.main.async {
                for _ in 0..<pushes { self.onPush?(name) }
            }
        }
    }

    // MARK: Reading reflogs

    private static func reflogs(in dir: URL) -> [URL] {
        let fm = FileManager.default
        guard let walker = fm.enumerator(at: dir,
                                         includingPropertiesForKeys: nil,
                                         options: [.skipsHiddenFiles]) else { return [] }
        return walker.compactMap { $0 as? URL }.filter { url in
            var isDir: ObjCBool = false
            fm.fileExists(atPath: url.path, isDirectory: &isDir)
            return !isDir.boolValue
        }
    }

    private static func size(of url: URL) -> UInt64 {
        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        return (attrs?[.size] as? UInt64) ?? 0
    }

    /// Counts "update by push" lines written after a byte offset.
    ///
    /// Reads only the new tail, so a long-lived repo does not re-read its
    /// whole reflog on every push.
    static func countPushes(in url: URL, after offset: UInt64) -> Int {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return 0 }
        defer { try? handle.close() }
        do {
            try handle.seek(toOffset: offset)
            guard let data = try handle.readToEnd(),
                  let text = String(data: data, encoding: .utf8) else { return 0 }
            return text.split(separator: "\n").filter { line in
                // Pushes that moved nothing write "update by push" with the
                // same before and after hash; those are empty and must not
                // count (CLAUDE.md section 4.1).
                guard line.contains("update by push") else { return false }
                let fields = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
                guard fields.count >= 2 else { return false }
                return fields[0] != fields[1]
            }.count
        } catch {
            return 0
        }
    }
}
