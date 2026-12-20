import AppKit
import Observation

enum Input: String, Identifiable {
    case file = "New File", folder = "New Folder", rename = "Rename", renameTab = "Name Tab"
    case note = "Folder Note", layout = "Save Layout", space = "New Workspace", link = "Save Link", path = "Go to Folder"
    var id: String { rawValue }
}

struct Review: Identifiable {
    let id = UUID()
    let title: String
    let changes: [Change]
}

enum Page: Equatable {
    case files, group(UUID), storage, tools
}

@MainActor @Observable final class Deck {
    static let key = "FileDeck.Library.1"
    var library: Library {
        didSet {
            if let data = try? JSONEncoder().encode(library) { defaults.set(data, forKey: Self.key) }
        }
    }
    let defaults: UserDefaults
    var tabs: [BrowserTab]
    var tabIndex = 0
    var page = Page.files
    var tab: BrowserTab { tabs[tabIndex] }
    var pane: Pane { tab.active }
    var input: Input?
    var review: Review?
    var peek: URL?
    var textFile: URL?
    var error: String?
    var message: String?
    var progress = 0
    var total = 0
    var jobs: [[Change]] = []
    var current: Task<BatchResult, Never>?
    var history: [[Change]] = []
    var busy: Bool { current != nil }
    var searchFocus = 0
    var cutCount: Int?
    var canEdit: Bool { page == .files && !pane.selection.isEmpty }
    var selectedGroup: CollectionGroup? {
        guard case .group(let id) = page else { return nil }
        return ([library.shelf, library.links] + library.spaces).first { $0.id == id }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let data = defaults.data(forKey: Self.key)
        let saved = data.flatMap { try? JSONDecoder().decode(Library.self, from: $0) } ?? Library()
        library = saved
        tabs = (saved.session.isEmpty ? [Layout(name: "", arrangement: .one, folders: [.homeDirectory])] : saved.session).map(BrowserTab.init)
        tabIndex = min(max(saved.active, 0), tabs.count - 1)
    }

    func save() {
        var value = library
        value.session = tabs.map(\.layout)
        value.active = tabIndex
        library = value
    }

    func show(_ url: URL, in target: Pane? = nil) {
        if url.isFileURL && url.isFolder {
            browse(url, in: target)
        } else if !NSWorkspace.shared.open(url) { error = "Couldn’t open \(url.title)." }
    }

    func browse(_ folder: URL, in target: Pane? = nil) {
        page = .files
        (target ?? pane).go(folder)
        save()
    }

    func openTab(_ layout: Layout? = nil, at folder: URL? = nil) {
        let next = layout ?? Layout(name: "", arrangement: .one, folders: [folder ?? pane.directory])
        tabs.append(BrowserTab(next))
        tabIndex = tabs.count - 1
        page = .files
        save()
    }

    func closeTab(_ index: Int) {
        guard tabs.count > 1, !tabs[index].pinned else { return }
        if index < tabIndex || tabIndex == tabs.count - 1 { tabIndex -= 1 }
        tabs.remove(at: index)
        save()
    }

    func arrange(_ style: Arrangement) {
        page = .files
        tab.arrange(style)
        save()
    }

    func add(_ urls: [URL], to group: UUID) {
        if group == library.shelf.id { library.shelf.add(urls) }
        else if group == library.links.id { library.links.add(urls) }
        else if let i = library.spaces.firstIndex(where: { $0.id == group }) { library.spaces[i].add(urls) }
    }

    func remove(_ url: URL, from group: UUID) {
        if group == library.shelf.id { library.shelf.items.removeAll { $0 == url } }
        else if group == library.links.id { library.links.items.removeAll { $0 == url } }
        else if let i = library.spaces.firstIndex(where: { $0.id == group }) {
            library.spaces[i].items.removeAll { $0 == url }
        }
    }

    func choose(for group: UUID? = nil) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = group != nil
        panel.allowsMultipleSelection = group != nil
        panel.begin { response in
            guard response == .OK else { return }
            if let group { self.add(panel.urls, to: group) }
            else if let url = panel.url { self.show(url) }
        }
    }

    func submit(_ form: Input, text: String, find: String) throws {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty && form != .note && form != .renameTab && form != .rename {
            throw FileProblem("Enter a value first.")
        }
        switch form {
        case .file, .folder:
            let target = try pane.directory.child(named: name)
            enqueue([Change(form == .folder ? .folder : .create, target)])
        case .rename:
            let urls = pane.selected
            if urls.count == 1, let source = urls.first {
                let target = try source.deletingLastPathComponent().child(named: name)
                if source.path != target.path { enqueue([Change(.move, source, to: target)]) }
            } else {
                let changes = try Change.rename(urls, find: find, replacement: text)
                guard !changes.isEmpty else { throw FileProblem("No names would change.") }
                review = Review(title: "Rename Files", changes: changes)
            }
        case .layout:
            var layout = tab.layout
            layout.name = name
            library.layouts.append(layout)
        case .renameTab:
            tab.label = name
            save()
        case .space:
            let group = CollectionGroup(name: name)
            library.spaces.append(group)
            page = .group(group.id)
        case .note: library.notes[pane.directory.path] = name.isEmpty ? nil : text
        case .link:
            guard let url = URL(string: name), ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
                  let host = url.host, !host.isEmpty else { throw FileProblem("Enter an http or https link.") }
            add([url], to: selectedGroup?.id ?? library.links.id)
        case .path:
            let url = URL(fileURLWithPath: (name as NSString).expandingTildeInPath, relativeTo: pane.directory).standardizedFileURL
            guard url.isFolder else { throw FileProblem("Choose an accessible folder.") }
            show(url)
        }
    }

    func stage(_ changes: [Change], _ title: String) {
        guard !changes.isEmpty else { message = "No eligible items in this selection."; return }
        review = Review(title: title, changes: changes)
    }

    func transfer(_ urls: [URL], to folder: URL, move: Bool) {
        stage(Change.transfer(urls.filter(\.isFileURL), into: folder, move: move), move ? "Move Items" : "Copy Items")
    }

    func across(move: Bool) {
        let other = tab.panes[(tab.index + 1) % tab.panes.count]
        transfer(pane.selected, to: other.directory, move: move)
    }

    func copy(cut: Bool) {
        guard canEdit else { return }
        let board = NSPasteboard.general
        board.clearContents()
        board.writeObjects(pane.selected as [NSURL])
        cutCount = cut ? board.changeCount : nil
        message = "\(pane.selection.count) selected for \(cut ? "move" : "copy")"
    }

    func paste(move: Bool = false) {
        let board = NSPasteboard.general
        guard let urls = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
              !urls.isEmpty else { message = "Copy files first."; return }
        transfer(urls, to: pane.directory, move: move || cutCount == board.changeCount)
        cutCount = nil
    }

    func undo() {
        guard !busy, let last = history.popLast() else { return }
        enqueue(last, undoing: true)
    }

    func enqueue(_ changes: [Change], undoing: Bool = false) {
        guard !changes.isEmpty else { return }
        if busy {
            jobs.append(changes)
            return
        }
        total = changes.count
        progress = 0
        message = nil
        let task = Task.detached(priority: .userInitiated) {
            BatchResult.run(changes) { index in
                Task { @MainActor in self.progress = index + 1 }
            }
        }
        current = task
        Task {
            let result = await task.value
            if undoing {
                if !result.pending.isEmpty { history.append(result.pending) }
            } else if !result.undo.isEmpty {
                history.append(result.undo)
                if history.count > 50 { history.removeFirst() }
            }
            var updated = library
            for inverse in result.undo.reversed() where inverse.action == .move {
                if let before = inverse.target { updated.relocate(before, to: inverse.source) }
            }
            library = updated
            if !result.errors.isEmpty { error = result.errors.prefix(6).joined(separator: "\n") }
            message = "\(task.isCancelled ? "Stopped" : undoing ? "Undid" : "Completed") \(result.completed) of \(total)"
            current = nil
            for tab in tabs { for pane in tab.panes { pane.revision += 1 } }
            if !jobs.isEmpty { enqueue(jobs.removeFirst()) }
        }
    }
}
