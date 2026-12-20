import SwiftUI

struct Sidebar: View {
    let deck: Deck
    @Environment(\.colorScheme) private var scheme
    private var ink: Color { scheme == .dark ? .white : .black }
    @State private var volumes: [URL] = []
    private let paths: [(String, String, String)] = [
        ("Home", "house", "~"), ("Desktop", "menubar.dock.rectangle", "~/Desktop"),
        ("Downloads", "arrow.down.circle", "~/Downloads"), ("Documents", "doc", "~/Documents"),
        ("Pictures", "photo", "~/Pictures"), ("Applications", "square.grid.2x2", "/Applications")
    ]

    private func location(_ url: URL, title: String? = nil, icon: String = "folder") -> some View {
        row(title ?? url.title, icon, deck.page == .files && deck.pane.directory.path == url.path) { deck.show(url) }
            .dropDestination(for: URL.self) { urls, _ in
                deck.transfer(urls, to: url, move: !NSEvent.modifierFlags.contains(.option))
                return true
            }
            .contextMenu {
                Button("Open in New Tab") { deck.openTab(at: url) }
                if deck.library.pinned.contains(url) {
                    Button("Unpin") { deck.library.pinned.removeAll { $0 == url } }
                }
            }
    }

    private func row(_ title: String, _ icon: String, _ active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: icon).font(.system(size: 15, weight: .regular))
                    .foregroundStyle(active || paths.contains(where: { $0.1 == icon }) ? Color.deck : ink.opacity(0.68))
                    .frame(width: 22)
                Text(title).font(.system(size: 13, weight: active ? .semibold : .regular)).foregroundStyle(ink.opacity(0.91)).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 9).frame(height: 33)
            .background(active ? ink.opacity(0.083) : .clear, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    private func group(_ value: CollectionGroup, icon: String) -> some View {
        row(value.name, icon, deck.page == .group(value.id)) { deck.page = .group(value.id) }
            .dropDestination(for: URL.self) { urls, _ in
                let files = urls.filter(\.isFileURL)
                deck.add(files, to: value.id)
                return !files.isEmpty
            }
    }

    private func refresh() {
        volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: nil, options: .skipHiddenVolumes)?
            .filter { $0.path == "/" || $0.path.hasPrefix("/Volumes/") } ?? []
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 32, height: 32)
                    Text("FileDeck").foregroundStyle(ink).font(.system(size: 17, weight: .semibold)).tracking(-0.45)
                }.padding(.horizontal, 6).padding(.top, 10)
                heading("Library")
                ForEach(paths, id: \.2) { title, symbol, path in
                    location(URL(fileURLWithPath: (path as NSString).expandingTildeInPath), title: title, icon: symbol)
                }
                group(deck.library.shelf, icon: "tray")
                row("Bookmarks", "bookmark", deck.page == .group(deck.library.links.id)) { deck.page = .group(deck.library.links.id) }
                if !deck.library.pinned.isEmpty {
                    heading("Pinned")
                    ForEach(deck.library.pinned, id: \.self) { location($0, icon: "pin") }
                }
                HStack {
                    heading("Workspaces")
                    Spacer()
                    if !deck.library.spaces.isEmpty {
                        Button("Add Workspace", systemImage: "plus") { deck.input = .space }
                            .labelStyle(.iconOnly).buttonStyle(.borderless).padding(.top, 13).padding(.trailing, 10)
                    }
                }
                if deck.library.spaces.isEmpty {
                    row("New Workspace…", "plus.circle", false) { deck.input = .space }
                }
                ForEach(deck.library.spaces) { space in
                    group(space, icon: "square.stack")
                        .contextMenu {
                            Button("Remove Workspace References") {
                                if deck.page == .group(space.id) { deck.page = .files }
                                deck.library.spaces.removeAll { $0.id == space.id }
                            }
                        }
                }
                if !deck.library.layouts.isEmpty {
                    heading("Saved Layouts")
                    ForEach(deck.library.layouts) { layout in
                        row(layout.name, layout.arrangement.symbol, false) { deck.openTab(layout) }
                            .contextMenu { Button("Remove Layout") { deck.library.layouts.removeAll { $0.id == layout.id } } }
                    }
                }
                heading("Tools")
                row("Storage", "externaldrive", deck.page == .storage) { deck.page = .storage }
                row("Developer", "chevron.left.forwardslash.chevron.right", deck.page == .tools) { deck.page = .tools }
                heading("Locations")
                ForEach(volumes, id: \.self) { url in
                    location(url, title: FileManager.default.displayName(atPath: url.path), icon: "externaldrive")
                }
                let cloud = URL.homeDirectory.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs")
                if cloud.isFolder { location(cloud, title: "iCloud Drive", icon: "icloud") }
            }.padding(.horizontal, 10).padding(.bottom)
        }
        .background(.regularMaterial)
        .onAppear { refresh() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didMountNotification)) { _ in refresh() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didUnmountNotification)) { _ in refresh() }
    }

    private func heading(_ title: String) -> some View {
        Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(ink.opacity(0.55))
            .padding(.leading, 10).padding(.top, 14).padding(.bottom, 4)
    }
}

struct Tabs: View {
    let deck: Deck
    var body: some View {
        HStack(spacing: 4) {
            ScrollViewReader { reader in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 2) {
                        ForEach(Array(deck.tabs.enumerated()), id: \.element.id) { index, tab in
                            let active = index == deck.tabIndex && deck.page == .files
                            HStack(spacing: 8) {
                                Button {
                                    deck.tabIndex = index
                                    deck.page = .files
                                } label: {
                                    HStack {
                                        if tab.pinned {
                                            Image(systemName: "pin.fill").foregroundStyle(.secondary)
                                        } else { GlassFolder(mark: .named(tab.active.directory.title), size: 19) }
                                        Text(tab.name).lineLimit(1).truncationMode(.middle)
                                    }.frame(minWidth: 85, maxWidth: 180, alignment: .leading).contentShape(Rectangle())
                                }
                                if !tab.pinned && deck.tabs.count > 1 {
                                    Button("Close Tab", systemImage: "xmark") { deck.closeTab(index) }
                                        .labelStyle(.iconOnly).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .padding(.horizontal, 12).frame(height: 30)
                            .background(active ? Color.primary.opacity(0.075) : .clear, in: Capsule())
                            .id(tab.id)
                            .contextMenu {
                                Button(tab.pinned ? "Unpin Tab" : "Pin Tab") { tab.pinned.toggle(); deck.save() }
                                Button("Name Tab…") { deck.tabIndex = index; deck.input = .renameTab }
                                Button("Duplicate Tab") { deck.openTab(tab.layout) }
                            }
                        }
                    }
                }.onChange(of: deck.tab.id) { _, id in reader.scrollTo(id) }
            }
            Button("New Tab", systemImage: "plus") { deck.openTab() }.labelStyle(.iconOnly).padding(.horizontal, 11)
        }.buttonStyle(.plain).font(.callout).padding(.horizontal, 10).padding(.vertical, 5)
    }
}

struct StatusBar: View {
    let deck: Deck
    var body: some View {
        HStack(spacing: 12) {
            if deck.busy {
                ProgressView(value: Double(deck.progress), total: Double(deck.total)).frame(width: 130)
                Text("Item \(deck.progress) of \(deck.total) · \(deck.jobs.count) queued")
                Button("Stop after item") { deck.current?.cancel() }
                if !deck.jobs.isEmpty { Button("Clear Queue") { deck.jobs.removeAll() } }
            } else if let message = deck.message {
                Text(message).lineLimit(1)
                Button("Dismiss", systemImage: "xmark") { deck.message = nil }.labelStyle(.iconOnly)
            } else if deck.page == .files {
                Text("\(deck.pane.listing.items.count) items")
                if !deck.pane.selection.isEmpty { Text("\(deck.pane.selection.count) selected") }
                if let notice = deck.pane.listing.notice { Text(notice).lineLimit(1) }
                if let branch = deck.pane.branch {
                    Label(branch, systemImage: "arrow.triangle.branch").foregroundStyle(Color.deck)
                }
            }
            Spacer()
            if !deck.history.isEmpty && !deck.busy {
                Button("Undo", systemImage: "arrow.uturn.backward") { deck.undo() }
            }
            if deck.page == .files && deck.tab.panes.count > 1 {
                Button("Copy to Next Pane") { deck.across(move: false) }.disabled(!deck.canEdit)
                Button("Move to Next Pane") { deck.across(move: true) }.disabled(!deck.canEdit)
            }
        }
        .font(.callout).monospacedDigit().foregroundStyle(.secondary).controlSize(.small)
        .padding(.horizontal, 18).frame(height: 31).background(.thinMaterial)
    }
}
