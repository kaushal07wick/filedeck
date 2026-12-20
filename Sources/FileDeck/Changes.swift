import Foundation
import Darwin

struct Stamp: Equatable {
    let device: dev_t
    let inode: ino_t
    let size: off_t
    let seconds: Int
    let nanos: Int
    let directory: Bool

    init?(_ url: URL) {
        var info = stat()
        guard lstat(url.path, &info) == 0 else { return nil }
        device = info.st_dev
        inode = info.st_ino
        size = info.st_size
        seconds = info.st_mtimespec.tv_sec
        nanos = info.st_mtimespec.tv_nsec
        directory = (info.st_mode & S_IFMT) == S_IFDIR
    }

    func sameObject(as other: Stamp?) -> Bool {
        device == other?.device && inode == other?.inode
    }
}

struct Change: Identifiable {
    enum Action: String {
        case copy = "Copy", move = "Move", trash = "Trash", create = "New File"
        case folder = "New Folder", tidy = "Organize", emptyFolder = "Remove Empty Folder"
    }

    let id = UUID()
    let action: Action
    let source: URL
    let target: URL?
    let stamp: Stamp?
    let parent: Stamp?
    let duplicate: Duplicate?

    init(_ action: Action, _ source: URL, to target: URL? = nil, duplicate: Duplicate? = nil) {
        self.duplicate = duplicate
        self.action = action
        self.source = source
        self.target = target
        stamp = Stamp(source)
        parent = Stamp((target ?? source).deletingLastPathComponent().resolvingSymlinksInPath())
    }

    var summary: String { target?.shortPath ?? source.shortPath }

    static func transfer(_ urls: [URL], into directory: URL, move: Bool) -> [Change] {
        var reserved = Set<String>()
        return urls.compactMap { url in
            let dest = directory.appendingPathComponent(url.title)
            if move && dest.standardizedFileURL.path == url.standardizedFileURL.path { return nil }
            return Change(move ? .move : .copy, url, to: available(dest, reserved: &reserved))
        }
    }

    static func available(_ url: URL, reserved: inout Set<String>) -> URL {
        var candidate = url, number = 2
        while Stamp(candidate) != nil || !reserved.insert(candidate.path.lowercased()).inserted {
            let suffix = url.pathExtension.isEmpty ? "" : "." + url.pathExtension
            let name = url.deletingPathExtension().title + " \(number)" + suffix
            candidate = url.deletingLastPathComponent().appendingPathComponent(name)
            number += 1
        }
        return candidate
    }

    static func organize(_ files: [Entry], now: Date = Date()) -> [Change] {
        var reserved = Set<String>()
        return files.compactMap { file in
            guard file.regular, !file.name.hasPrefix("."), file.kind != "In progress",
                  now.timeIntervalSince(max(file.added, file.modified)) > 120 else { return nil }
            let folder = file.id.deletingLastPathComponent().appendingPathComponent(file.kind, isDirectory: true)
            let target = available(folder.appendingPathComponent(file.name), reserved: &reserved)
            return Change(.tidy, file.id, to: target)
        }
    }

    static func rename(_ urls: [URL], find: String, replacement: String) throws -> [Change] {
        var destinations = Set<String>()
        return try urls.compactMap { url in
            let name = find.isEmpty ? replacement + url.title : url.title.replacingOccurrences(of: find, with: replacement)
            if name == url.title { return nil }
            let target = try url.deletingLastPathComponent().child(named: name)
            guard Stamp(target) == nil, destinations.insert(target.path.lowercased()).inserted else {
                throw FileProblem("“\(name)” is already in use.")
            }
            return Change(.move, url, to: target)
        }
    }

    private func move(to url: URL) throws {
        // RENAME_EXCL keeps a name collision from overwriting a file after review.
        guard renamex_np(source.path, url.path, UInt32(RENAME_EXCL)) == 0 else {
            let code = errno
            if code == EXDEV { throw FileProblem("To transfer between disks, copy first and verify the copy before moving the original to Trash.") }
            throw FileProblem(String(cString: strerror(code)))
        }
    }

    func apply(undo: inout [Change]) throws {
        let fm = FileManager.default
        let directory = (target ?? source).deletingLastPathComponent()
        if action != .tidy && action != .trash && action != .emptyFolder {
            guard parent?.sameObject(as: Stamp(directory.resolvingSymlinksInPath())) == true else {
                throw FileProblem("The destination folder changed or is unavailable.")
            }
        }
        if action == .folder || action == .create {
            if action == .folder {
                try fm.createDirectory(at: source, withIntermediateDirectories: false)
                undo.append(Change(.emptyFolder, source))
            } else {
                try Data().write(to: source, options: .withoutOverwriting)
                undo.append(Change(.trash, source))
            }
            return
        }

        let current = Stamp(source)
        guard let stamp, stamp == current || (action == .emptyFolder && stamp.sameObject(as: current)) else {
            throw FileProblem("This item has changed or disappeared. Refresh and try again.")
        }
        if action == .emptyFolder {
            guard rmdir(source.path) == 0 else { throw FileProblem("The folder is no longer empty or cannot be removed.") }
            return
        }
        if action == .trash {
            if let duplicate {
                guard duplicate.id == source, duplicate.copyStamp == current,
                      duplicate.keptStamp == Stamp(duplicate.keeper),
                      try Scan.digest(source) == Scan.digest(duplicate.keeper),
                      duplicate.copyStamp == Stamp(source), duplicate.keptStamp == Stamp(duplicate.keeper) else {
                    throw FileProblem("Duplicate or original changed. Run a fresh scan.")
                }
            }
            var trashed: NSURL?
            try fm.trashItem(at: source, resultingItemURL: &trashed)
            guard let trashed else { throw FileProblem("Moved to Trash. Use Finder to put this item back.") }
            undo.append(Change(.move, trashed as URL, to: source))
            return
        }

        guard let target, Stamp(target) == nil else { throw FileProblem("Destination already exists.") }
        if stamp.directory {
            let root = source.resolvingSymlinksInPath().path
            let dest = directory.resolvingSymlinksInPath().path
            guard dest != root, !dest.hasPrefix(root + "/") else {
                throw FileProblem("A folder cannot be placed inside itself.")
            }
        }
        if action == .tidy {
            let from = source.deletingLastPathComponent()
            guard directory.deletingLastPathComponent().standardizedFileURL.path == from.standardizedFileURL.path else {
                throw FileProblem("Invalid organization destination.")
            }
            if Stamp(directory) == nil {
                try Change(.folder, directory).apply(undo: &undo)
            }
            guard Stamp(directory)?.directory == true,
                  parent == nil || parent?.sameObject(as: Stamp(directory)) == true else {
                throw FileProblem("The category is a link, a file or a different folder.")
            }
        }
        if action == .copy {
            try fm.copyItem(at: source, to: target)
            undo.append(Change(.trash, target))
        } else {
            try move(to: target)
            undo.append(Change(.move, target, to: source))
        }
    }
}

struct BatchResult {
    var undo: [Change] = []
    var errors: [String] = []
    var completed = 0
    var pending: [Change] = []

    static func run(_ changes: [Change], progress: (Int) -> Void = { _ in }) -> BatchResult {
        var result = BatchResult()
        for (index, change) in changes.enumerated() {
            if Task.isCancelled {
                result.pending += changes[index...]
                break
            }
            progress(index)
            do {
                try change.apply(undo: &result.undo)
                result.completed += 1
            } catch {
                result.pending.append(change)
                result.errors.append("\(change.source.title) — \(error.localizedDescription)")
            }
        }
        result.undo.reverse()
        return result
    }
}
