import AppKit
import Observation

enum Display: String, Codable, CaseIterable {
    case icons = "Icons", material = "Material Texture", list = "List", columns = "Columns"
    var symbol: String {
        switch self {
        case .material: "rectangle.grid.2x2"
        case .list: "list.bullet"
        case .icons: "square.grid.2x2"
        case .columns: "rectangle.split.3x1"
        }
    }
}
enum Arrangement: String, Codable, CaseIterable {
    case one = "Single", two = "Side by side", stacked = "Stacked", three = "Three columns", four = "Four panes"
    var count: Int {
        switch self { case .one: 1; case .two, .stacked: 2; case .three: 3; case .four: 4 }
    }
    var symbol: String {
        switch self {
        case .one: "rectangle"
        case .two: "rectangle.split.2x1"
        case .stacked: "rectangle.split.1x2"
        case .three: "rectangle.split.3x1"
        case .four: "square.grid.2x2"
        }
    }
}

struct Layout: Codable, Identifiable {
    var id = UUID()
    var name: String
    var arrangement: Arrangement
    var folders: [URL]
    var pinned = false
    var label = ""
}

struct CollectionGroup: Codable, Identifiable {
    var id = UUID()
    var name: String
    var items: [URL] = []

    mutating func add(_ urls: [URL]) {
        for url in urls where !items.contains(url) { items.append(url) }
    }
}

struct Library: Codable {
    var pinned: [URL] = []
    var layouts: [Layout] = []
    var spaces: [CollectionGroup] = []
    var shelf = CollectionGroup(name: "Shelf")
    var links = CollectionGroup(name: "Bookmarks")
    var notes: [String: String] = [:]
    var session: [Layout] = []
    var active = 0
    var hidden = false
    var preview = true
    var display = Display.icons
    var ordering = Ordering.name
    var reversed = false

    mutating func relocate(_ old: URL, to new: URL) {
        func updated(_ url: URL) -> URL {
            guard url.isFileURL else { return url }
            if url.path == old.path { return new }
            if url.path.hasPrefix(old.path + "/") {
                return new.appendingPathComponent(String(url.path.dropFirst(old.path.count + 1)))
            }
            return url
        }
        pinned = pinned.map(updated)
        shelf.items = shelf.items.map(updated)
        for i in spaces.indices { spaces[i].items = spaces[i].items.map(updated) }
        for i in layouts.indices { layouts[i].folders = layouts[i].folders.map(updated) }
        for key in Array(notes.keys) where key == old.path || key.hasPrefix(old.path + "/") {
            notes[updated(URL(fileURLWithPath: key)).path] = notes.removeValue(forKey: key)
        }
    }
}

@MainActor @Observable final class Pane: Identifiable {
    let id = UUID()
    var directory: URL
    var backStack: [URL] = []
    var forwardStack: [URL] = []
    var selection = Set<URL>()
    var listing = Listing()
    var query = ""
    var area = SearchArea.here
    var revision = 0
    var loading = false
    var problem: String?
    var branch: String?
    var selected: [URL] { listing.items.map(\.id).filter(selection.contains) }

    init(_ url: URL) { directory = url }

    func go(_ url: URL, direction: Int = 0) {
        if direction >= 0 { backStack.append(directory) }
        if direction == 0 { forwardStack.removeAll() }
        if direction < 0 { forwardStack.append(directory) }
        directory = url.standardizedFileURL
        selection.removeAll()
        listing = Listing()
        problem = nil
        query = ""
        area = .here
        revision += 1
    }

    func back() { if let url = backStack.popLast() { go(url, direction: -1) } }
    func forward() { if let url = forwardStack.popLast() { go(url, direction: 1) } }

    struct Request: Equatable {
        let directory: URL
        let query: String
        let area: SearchArea
        let revision: Int
        let hidden: Bool
        let ordering: Ordering
        let reversed: Bool
    }

    func request(_ library: Library) -> Request {
        Request(directory: directory, query: query, area: area, revision: revision, hidden: library.hidden,
                ordering: library.ordering, reversed: library.reversed)
    }

    func load(_ request: Request) async {
        loading = true
        if !request.query.isEmpty {
            do { try await Task.sleep(for: .milliseconds(175)) } catch { return }
        }
        let task = Task.detached(priority: .userInitiated) {
            var result = try Listing.read(request.directory, hidden: request.hidden, query: request.query, area: request.area)
            result.items = request.ordering.ordered(result.items, reversed: request.reversed)
            return (result, Self.head(at: request.directory))
        }
        do {
            let (value, head) = try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
            guard !Task.isCancelled else { return }
            listing = value
            branch = head
            selection.formIntersection(value.items.map(\.id))
            problem = nil
        } catch {
            guard !Task.isCancelled else { return }
            listing = Listing()
            selection.removeAll()
            problem = error.localizedDescription
        }
        loading = false
    }

    nonisolated static func head(at folder: URL) -> String? {
        var current = folder
        while current.path != "/" {
            let file = current.appendingPathComponent(".git/HEAD")
            if let stamp = Stamp(file), stamp.size < 1024,
               let head = try? String(contentsOf: file, encoding: .utf8) {
                return head.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "ref: refs/heads/", with: "")
            }
            let next = current.deletingLastPathComponent()
            if next == current { break }
            current = next
        }
        return nil
    }

    func watch() async {
        let path = directory.path
        let descriptor = await Task.detached { Darwin.open(path, O_EVTONLY) }.value
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: [.write, .delete, .rename], queue: .main)
        source.setEventHandler { [weak self] in self?.revision += 1 }
        source.setCancelHandler { close(descriptor) }
        source.resume()
        defer { source.cancel() }
        while !Task.isCancelled { try? await Task.sleep(for: .seconds(3600)) }
    }
}

@MainActor @Observable final class BrowserTab: Identifiable {
    let id = UUID()
    var panes: [Pane]
    var index = 0
    var arrangement: Arrangement
    var pinned: Bool
    var label: String
    var active: Pane { panes[index] }
    var name: String { label.isEmpty ? active.directory.title : label }
    var layout: Layout { Layout(name: name, arrangement: arrangement, folders: panes.map(\.directory), pinned: pinned, label: label) }

    init(_ layout: Layout) {
        arrangement = layout.arrangement
        panes = layout.folders.map(Pane.init)
        pinned = layout.pinned
        label = layout.label
        arrange(layout.arrangement)
    }

    func arrange(_ new: Arrangement) {
        let url = panes.first?.directory ?? .homeDirectory
        if new == .one && !panes.isEmpty { panes = [active] }
        index = min(index, new.count - 1)
        while panes.count < new.count { panes.append(Pane(url)) }
        panes = Array(panes.prefix(new.count))
        arrangement = new
    }
}
