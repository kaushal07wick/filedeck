import Foundation
import UniformTypeIdentifiers

extension URL {
    var title: String { lastPathComponent.isEmpty ? path : lastPathComponent }
    var shortPath: String { (path as NSString).abbreviatingWithTildeInPath }
    var isFolder: Bool {
        guard let info = try? resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]) else { return false }
        return info.isDirectory == true && info.isPackage != true
    }

    func child(named name: String) throws -> URL {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              name != ".", name != "..", !name.contains("/"), !name.contains("\0") else {
            throw FileProblem("Enter a single file name without slashes.")
        }
        return appendingPathComponent(name, isDirectory: false)
    }
}

struct FileProblem: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

func byteText(_ count: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: count, countStyle: .file)
}

struct Entry: Identifiable, Hashable {
    static let keys: Set<URLResourceKey> = [
        .isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .isPackageKey,
        .fileSizeKey, .contentModificationDateKey, .addedToDirectoryDateKey, .creationDateKey
    ]
    let id: URL
    let folder: Bool
    let regular: Bool
    let bytes: Int64
    let modified: Date
    let added: Date
    var excerpt: String?
    var name: String { id.title }

    init(_ url: URL) {
        let info = try? url.resourceValues(forKeys: Self.keys)
        id = url
        folder = info?.isDirectory == true && info?.isPackage != true
        regular = info?.isRegularFile == true && info?.isSymbolicLink != true
        bytes = Int64(info?.fileSize ?? 0)
        modified = info?.contentModificationDate ?? .distantPast
        added = info?.addedToDirectoryDate ?? info?.creationDate ?? modified
    }

    var kind: String {
        if folder { return "Folders" }
        let ext = id.pathExtension.lowercased()
        switch ext {
        case "dmg", "pkg", "mpkg": return "Installers"
        case "app": return "Applications"
        case "pdf": return "PDFs"
        case "zip", "rar", "gz", "tar", "bz2", "xz", "7z": return "Archives"
        case "part", "crdownload", "download", "partial", "opdownload", "tmp": return "In progress"
        default: break
        }
        guard let type = UTType(filenameExtension: ext) else { return "Other" }
        if type.conforms(to: .image) {
            return name.lowercased().hasPrefix("screenshot") ? "Screenshots" : "Images"
        }
        if type.conforms(to: .movie) { return "Videos" }
        if type.conforms(to: .audio) { return "Audio" }
        if type.conforms(to: .sourceCode) { return "Code" }
        if type.conforms(to: .text) || type.conforms(to: .spreadsheet) || type.conforms(to: .presentation)
            || ["pages", "doc", "docx", "xlsx", "pptx", "numbers", "key"].contains(ext) { return "Documents" }
        return "Other"
    }
}

enum Ordering: String, CaseIterable, Codable {
    case name = "Name", size = "Size", date = "Modified", kind = "Kind"

    func ordered(_ items: [Entry], reversed: Bool) -> [Entry] {
        items.sorted { left, right in
            if left.folder != right.folder { return left.folder }
            let (a, b) = reversed ? (right, left) : (left, right)
            switch self {
            case .size where a.bytes != b.bytes: return a.bytes > b.bytes
            case .date where a.modified != b.modified: return a.modified > b.modified
            case .kind where a.kind != b.kind: return a.kind < b.kind
            default: return a.name.localizedStandardCompare(b.name) == .orderedAscending
            }
        }
    }
}

enum SearchArea: String, CaseIterable {
    case here = "This folder", deep = "Include subfolders", contents = "File contents", mac = "This Mac"
}

struct Listing {
    var items: [Entry] = []
    var notice: String?

    static func read(_ directory: URL, hidden: Bool, query: String = "", area: SearchArea = .here) throws -> Listing {
        let options: FileManager.DirectoryEnumerationOptions = hidden ? [] : [.skipsHiddenFiles]
        let fm = FileManager.default
        if query.isEmpty || area == .here {
            let urls = try fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(Entry.keys), options: options)
            return Listing(items: urls.filter { query.isEmpty || $0.title.localizedStandardContains(query) }.map(Entry.init))
        }
        if area == .mac {
            let result = try command("/usr/bin/mdfind", ["-0", "-name", query])
            let urls = result.split(separator: "\0").lazy.map { URL(fileURLWithPath: String($0)) }
                .filter { hidden || !$0.pathComponents.contains(where: { $0.hasPrefix(".") }) }
            return Listing(items: urls.prefix(2000).map(Entry.init), notice: "Spotlight · up to 2,000 matches")
        }
        var results = Listing()
        if area == .contents { results.notice = "Local UTF-8 text · up to 2 MB per file" }
        guard let walker = fm.enumerator(at: directory, includingPropertiesForKeys: Array(Entry.keys),
                                         options: options.union(.skipsPackageDescendants), errorHandler: { _, _ in
            results.notice = "Some folders could not be read."
            return true
        }) else { throw FileProblem("Couldn’t read \(directory.shortPath).") }
        for case let url as URL in walker {
            try Task.checkCancellation()
            if area == .contents {
                var item = Entry(url)
                guard item.regular, item.bytes <= 2_000_000,
                      let type = UTType(filenameExtension: url.pathExtension),
                      type.conforms(to: .text) || type.conforms(to: .json) || type.conforms(to: .xml),
                      let info = try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]),
                      info.ubiquitousItemDownloadingStatus != .notDownloaded,
                      let text = try? String(contentsOf: url, encoding: .utf8),
                      let match = text.localizedStandardRange(of: query) else { continue }
                let start = text.index(match.lowerBound, offsetBy: -45, limitedBy: text.startIndex) ?? text.startIndex
                item.excerpt = String(text[start...].prefix(155)).replacingOccurrences(of: "\n", with: " ")
                results.items.append(item)
            } else if url.title.localizedStandardContains(query) { results.items.append(Entry(url)) }
            if results.items.count == 2000 {
                results.notice = "First 2,000 matches · refine your search."
                break
            }
        }
        return results
    }
}

func command(_ path: String, _ arguments: [String]) throws -> String {
    let process = Process(), output = Pipe()
    process.executableURL = URL(fileURLWithPath: path)
    process.arguments = arguments
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    try process.run()
    let bytes = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { throw FileProblem("\(process.executableURL!.title) couldn’t finish.") }
    return String(decoding: bytes, as: UTF8.self)
}
