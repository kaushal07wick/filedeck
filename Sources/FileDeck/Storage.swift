import SwiftUI
import CryptoKit

struct Duplicate: Identifiable {
    let id: URL
    let keeper: URL
    let copyStamp: Stamp
    let keptStamp: Stamp
}

struct Scan {
    var bytes: Int64 = 0
    var count = 0
    var skipped = 0
    var largest: [Entry] = []
    var duplicates: [Duplicate] = []
    var kinds: [String: Int64] = [:]

    static func digest(_ url: URL) throws -> Data {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        var hash = SHA256()
        while let data = try file.read(upToCount: 1 << 20), !data.isEmpty {
            try Task.checkCancellation()
            hash.update(data: data)
        }
        return Data(hash.finalize())
    }

    static func inspect(_ folder: URL) throws -> Scan {
        var scan = Scan()
        var sizes: [Int64: [Entry]] = [:]
        var identities = Set<String>()
        let keys = Entry.keys.union([.isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey])
        guard let walker = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: Array(keys),
                                                         options: [.skipsPackageDescendants, .skipsHiddenFiles],
                                                         errorHandler: { _, _ in scan.skipped += 1; return true })
        else { throw FileProblem("Couldn’t scan \(folder.shortPath).") }
        for case let url as URL in walker {
            try Task.checkCancellation()
            let item = Entry(url)
            guard item.regular, item.kind != "In progress", let stamp = Stamp(url) else { continue }
            let info = try? url.resourceValues(forKeys: keys)
            if info?.ubiquitousItemDownloadingStatus == .notDownloaded { scan.skipped += 1; continue }
            if !identities.insert("\(stamp.device):\(stamp.inode)").inserted { continue }
            scan.bytes += item.bytes
            scan.count += 1
            scan.kinds[item.kind, default: 0] += item.bytes
            if item.bytes > 0 { sizes[item.bytes, default: []].append(item) }
        }
        for size in sizes.keys.sorted(by: >) {
            let files = sizes[size]!.sorted { $0.id.path < $1.id.path }
            scan.largest.append(contentsOf: files.prefix(20 - scan.largest.count))
            guard files.count > 1 else { continue }
            var originals: [Data: (URL, Stamp)] = [:]
            for item in files {
                try Task.checkCancellation()
                guard let stamp = Stamp(item.id), let hash = try? digest(item.id), stamp == Stamp(item.id) else {
                    scan.skipped += 1
                    continue
                }
                if let (url, keptStamp) = originals[hash] {
                    scan.duplicates.append(Duplicate(id: item.id, keeper: url, copyStamp: stamp, keptStamp: keptStamp))
                } else { originals[hash] = (item.id, stamp) }
            }
        }
        try Task.checkCancellation()
        return scan
    }
}

struct StorageView: View {
    let deck: Deck
    @State private var scan: Scan?
    @State private var directory: URL?
    @State private var worker: Task<Scan, Error>?
    @State private var chosen = Set<URL>()
    @State private var failure: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Storage").font(.title.bold())
                    Text((directory ?? deck.pane.directory).shortPath).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                if let worker {
                    ProgressView().controlSize(.small)
                    Button("Stop") { worker.cancel() }
                } else {
                    Button("Choose Folder…") {
                        let panel = NSOpenPanel()
                        panel.canChooseDirectories = true
                        panel.canChooseFiles = false
                        panel.begin { if $0 == .OK, let url = panel.url { start(url) } }
                    }
                    Button("Scan Folder") { start(directory ?? deck.pane.directory) }.buttonStyle(.borderedProminent)
                }
            }
            Text("Scans visible local files and compares matching sizes by content. Hidden items and package contents are excluded.")
                .foregroundStyle(.secondary)
            if let failure { Text(failure).foregroundStyle(.red) }
            if let scan {
                HStack(spacing: 20) {
                    Text("\(byteText(scan.bytes)) · \(scan.count) files · \(scan.skipped) skipped").monospacedDigit()
                    Spacer()
                    Button("Review \(chosen.count) Copies…") {
                        let changes = scan.duplicates.filter { chosen.contains($0.id) }.map { Change(.trash, $0.id, duplicate: $0) }
                        deck.stage(changes, "Trash Duplicate Copies")
                    }.disabled(chosen.isEmpty)
                }
                List {
                    Section("By kind") {
                        ForEach(scan.kinds.keys.sorted(), id: \.self) { kind in
                            LabeledContent(kind, value: byteText(scan.kinds[kind] ?? 0))
                        }
                    }
                    Section("Duplicates · \(scan.duplicates.count) extra copies") {
                        ForEach(scan.duplicates) { item in
                            HStack {
                                Toggle(isOn: Binding(get: { chosen.contains(item.id) }, set: { on in
                                    if on { chosen.insert(item.id) } else { chosen.remove(item.id) }
                                })) {
                                    VStack(alignment: .leading) {
                                        Text(item.id.shortPath)
                                        Text("Keep  \(item.keeper.shortPath)").font(.callout).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Button("Preview") { deck.peek = item.id }
                            }
                        }
                    }
                    Section("Largest files") {
                        ForEach(scan.largest) { entry in
                            HStack {
                                Button(entry.id.shortPath) { deck.peek = entry.id }.buttonStyle(.plain)
                                Spacer()
                                Text(byteText(entry.bytes)).foregroundStyle(.secondary)
                                Button("Reveal") { NSWorkspace.shared.activateFileViewerSelecting([entry.id]) }
                            }
                        }
                    }
                }
            } else {
                Spacer()
            }
        }.padding(22).onDisappear { worker?.cancel() }
    }

    private func start(_ url: URL) {
        directory = url
        failure = nil
        chosen = []
        scan = nil
        let task = Task.detached(priority: .utility) { try Scan.inspect(url) }
        worker = task
        Task {
            defer { worker = nil }
            do { scan = try await task.value }
            catch is CancellationError { return }
            catch { failure = error.localizedDescription }
        }
    }
}
