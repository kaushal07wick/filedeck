import SwiftUI
import Quartz

struct FileArea: View {
    let deck: Deck
    var tab: BrowserTab { deck.tab }

    @ViewBuilder func pane(_ i: Int) -> some View {
        if tab.panes.indices.contains(i) {
            let value = tab.panes[i]
            FilePane(deck: deck, pane: value, index: i)
                .frame(minWidth: 180, minHeight: 150)
                .id(value.id)
        }
    }

    var body: some View {
        switch tab.arrangement {
        case .one:
            HSplitView {
                pane(0)
                if deck.library.preview { Inspector(pane: deck.pane, deck: deck).frame(minWidth: 205, idealWidth: 252, maxWidth: 298) }
            }
        case .two: HSplitView { pane(0); pane(1) }
        case .three: HSplitView { pane(0); pane(1); pane(2) }
        case .stacked: VSplitView { pane(0); pane(1) }
        case .four:
            VSplitView {
                HSplitView { pane(0); pane(1) }
                HSplitView { pane(2); pane(3) }
            }
        }
    }
}

struct FilePane: View {
    let deck: Deck
    @Bindable var pane: Pane
    let index: Int
    @FocusState private var searching: Bool
    @FocusState private var browsing: Bool
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @State private var isTarget = false
    private var active: Bool { deck.tab.index == index }
    private var items: [Entry] { pane.listing.items }
    private var columns: Bool { deck.library.display == .columns }

    private func activate() {
        if deck.tab.panes.indices.contains(index), deck.tab.panes[index] === pane { deck.tab.index = index }
    }

    var body: some View {
        let request = pane.request(deck.library)
        VStack(spacing: 0) {
            controls
            if deck.library.display == .list { columnHeadings }
            if let error = pane.problem {
                ContentUnavailableView("Can’t open folder", systemImage: "folder.badge.questionmark", description: Text(error))
            } else {
                contents
                    .overlay {
                        if items.isEmpty && !pane.loading {
                            ContentUnavailableView(pane.query.isEmpty ? "Empty folder" : "No results",
                                                   systemImage: pane.query.isEmpty ? "folder" : "magnifyingglass")
                                .allowsHitTesting(false)
                        }
                    }
                    .focused($browsing)
                    .onKeyPress(.space) {
                        guard let item = pane.selected.first else { return .ignored }
                        deck.peek = item
                        return .handled
                    }
                    .onKeyPress(.return) {
                        guard !pane.selection.isEmpty else { return .ignored }
                        activate()
                        deck.input = .rename
                        return .handled
                    }
            }
        }
        .background(Color.canvas)
        .overlay { if isTarget { RoundedRectangle(cornerRadius: 6).stroke(Color.deck, lineWidth: 2).allowsHitTesting(false) } }
        .dropDestination(for: URL.self) { urls, _ in
            activate()
            deck.transfer(urls, to: pane.directory, move: !NSEvent.modifierFlags.contains(.option))
            return true
        } isTargeted: { isTarget = $0 }
        .simultaneousGesture(TapGesture().onEnded { activate() })
        .onChange(of: searching) { _, focused in if focused { activate() } }
        .onChange(of: browsing) { _, focused in if focused { activate() } }
        .onChange(of: deck.searchFocus) { _, _ in if active { searching = true } }
        .task(id: request) { await pane.load(request) }
        .task(id: pane.directory) { await pane.watch() }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    pathMenu.frame(minWidth: 170)
                    Spacer(minLength: 0)
                    search.frame(minWidth: 186, idealWidth: 240, maxWidth: 280)
                    folderMenu
                }
                VStack(spacing: 8) {
                    HStack { pathMenu; Spacer(minLength: 0); folderMenu }
                    search
                }
            }
            if let note = deck.library.notes[pane.directory.path] {
                Button { activate(); deck.input = .note } label: {
                    Label(note, systemImage: "note.text").foregroundStyle(.secondary).lineLimit(1)
                }.buttonStyle(.plain)
            }
        }
        .padding(.horizontal, deck.tab.panes.count > 1 ? 11 : 19).padding(.vertical, 14)
        .background(active && deck.tab.panes.count > 1 ? Color.deck.opacity(0.07) : Color.clear)
    }

    private var pathMenu: some View {
        Menu {
            ForEach(ancestors, id: \.self) { url in
                Button(url.shortPath) { activate(); pane.go(url) }
            }
            Divider()
            Button("Go to Folder…") { activate(); deck.input = .path }
            Button("Copy Path") { copyPath(pane.directory) }
            Button("Open in Terminal") { terminal(pane.directory) }
            Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([pane.directory]) }
        } label: {
            HStack(spacing: 8) {
                Text(pane.directory.title).font(.system(size: 17, weight: .semibold)).tracking(-0.3)
                    .lineLimit(1).truncationMode(.middle)
                Image(systemName: "chevron.down").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
        }.menuStyle(.borderlessButton).menuIndicator(.hidden).tint(.primary).frame(height: 30).help(pane.directory.path)
    }

    private var search: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search", text: $pane.query).textFieldStyle(.plain).focused($searching)
                .onExitCommand { pane.query = ""; searching = false }
            if pane.loading {
                ProgressView().controlSize(.mini)
            } else if !pane.query.isEmpty {
                Button("Clear", systemImage: "xmark.circle.fill") { pane.query = "" }
                    .buttonStyle(.plain).labelStyle(.iconOnly)
            }
            Menu {
                Picker("Search in", selection: $pane.area) {
                    ForEach(SearchArea.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
            } label: {
                Image(systemName: pane.area == .here ? "chevron.down" : "line.3.horizontal.decrease.circle.fill")
                    .font(.callout.weight(.medium)).foregroundStyle(pane.area == .here ? Color.secondary : Color.deck)
            }
            .fixedSize().menuStyle(.borderlessButton).menuIndicator(.hidden)
            .help("Search in " + pane.area.rawValue).accessibilityLabel("Search in " + pane.area.rawValue)
        }
        .padding(.horizontal, 12).frame(height: 32)
        .searchSurface(opaque: opaque)
        .overlay { if searching { Capsule().strokeBorder(Color.deck.opacity(0.55), lineWidth: 1.5) } }
    }

    private var folderMenu: some View {
        Menu("Folder Actions", systemImage: "ellipsis.circle") {
            Button("Open in New Tab") { deck.openTab(at: pane.directory) }
            Button(deck.tab.pinned ? "Unpin Tab" : "Pin Tab") { deck.tab.pinned.toggle(); deck.save() }
            Button("Name Tab…") { deck.input = .renameTab }
            Divider()
            Button("Go to Folder…") { activate(); deck.input = .path }
            Button("New Folder…") { activate(); deck.input = .folder }
            Button("New File…") { activate(); deck.input = .file }
            Button("Paste Here…") { activate(); deck.paste() }
            Button("Folder Note…") { activate(); deck.input = .note }
            Button("Pin Folder") { if !deck.library.pinned.contains(pane.directory) { deck.library.pinned.append(pane.directory) } }
            Divider()
            Button("Organize by Kind…") { organize() }.disabled(!pane.query.isEmpty || pane.loading)
            Button("Refresh") { pane.revision += 1 }
        }.menuIndicator(.hidden).menuStyle(.borderlessButton).labelStyle(.iconOnly).fixedSize()
            .font(.system(size: 16)).tint(.secondary)
    }

    private var columnHeadings: some View {
        HStack(spacing: 9) {
            sortLabel(.name)
            Spacer()
            if deck.tab.panes.count == 1 { sortLabel(.date) }
            sortLabel(.size).frame(width: 78, alignment: .trailing)
        }
        .padding(.horizontal, 20).padding(.bottom, 8)
        .font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
        .overlay(alignment: .bottom) { Divider().opacity(0.5) }
    }

    private func sortLabel(_ order: Ordering) -> some View {
        Button {
            if deck.library.ordering == order { deck.library.reversed.toggle() }
            else { deck.library.ordering = order; deck.library.reversed = false }
        } label: {
            HStack(spacing: 4) {
                Text(order.rawValue)
                if order == deck.library.ordering {
                    let ascending = (order == .name) != deck.library.reversed
                    Image(systemName: ascending ? "chevron.up" : "chevron.down").font(.system(size: 8, weight: .bold))
                }
            }
        }.buttonStyle(.plain)
    }

    private var ancestors: [URL] {
        var list = [pane.directory]
        while let last = list.last, last.path != "/", last.deletingLastPathComponent() != last {
            list.append(last.deletingLastPathComponent())
        }
        return list
    }

    private func organize() {
        activate()
        deck.stage(Change.organize(items), "Organize by Kind")
    }

    @ViewBuilder private var contents: some View {
        switch deck.library.display {
        case .list: rows
        case .icons, .material:
            let material = deck.library.display == .material
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: material ? 150 : 106), spacing: 6)], spacing: 14) {
                    ForEach(items) { item in
                        Group {
                            if material && item.folder {
                                TextureFolder(title: item.name, caption: "Folder", files: [], entry: item)
                            } else {
                                VStack(spacing: 6) {
                                    FileGlyph(url: item.id, folder: item.folder, size: material ? 96 : 72)
                                    Text(item.name).font(.system(size: 12, weight: .medium))
                                        .lineLimit(2).truncationMode(.middle).multilineTextAlignment(.center)
                                        .frame(height: 33, alignment: .top)
                                }
                            }
                        }
                        .help(item.name)
                        .accessibilityLabel(item.name)
                        .accessibilityAction { activate(); deck.show(item.id, in: pane) }
                        .frame(maxWidth: .infinity).padding(8)
                        .background(pane.selection.contains(item.id) ? Color.deck.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 15))
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { activate(); deck.show(item.id, in: pane) }
                        .onTapGesture {
                            activate()
                            browsing = true
                            if NSEvent.modifierFlags.contains(.command) { pane.selection.formSymmetricDifference([item.id]) }
                            else { pane.selection = [item.id] }
                        }
                        .contextMenu { actions(pane.selection.contains(item.id) ? pane.selection : [item.id]) }
                        .draggable(item.id)
                        .dropDestination(for: URL.self) { urls, _ in drop(urls, on: item) }
                    }
                }.padding(.horizontal, 12).padding(.vertical, 8)
            }
            .focusable()
            .focusEffectDisabled()
        case .columns:
            HSplitView {
                if deck.tab.panes.count == 1 {
                    FolderColumn(directory: pane.directory.deletingLastPathComponent(), selected: pane.directory, hidden: deck.library.hidden) {
                        deck.show($0, in: pane)
                    }.frame(minWidth: 100, idealWidth: 145, maxWidth: 240)
                }
                rows
                if let url = pane.selection.first, url.isFolder {
                    FolderColumn(directory: url, selected: nil, hidden: deck.library.hidden) { deck.show($0, in: pane) }
                        .frame(minWidth: 105, idealWidth: 165, maxWidth: 280)
                }
            }
        }
    }

    private var rows: some View {
        List(items, selection: $pane.selection) { item in
            HStack(spacing: 9) {
                FileGlyph(url: item.id, folder: item.folder, size: columns ? 23 : 29)
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.name).lineLimit(1).truncationMode(.middle)
                    if let excerpt = item.excerpt {
                        Text(excerpt).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                    }
                    if !pane.query.isEmpty && pane.area != .here {
                        Text(item.id.deletingLastPathComponent().shortPath).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                Spacer(minLength: 3)
                if deck.tab.panes.count == 1 && !columns {
                    Text(item.modified, format: .dateTime.month().day().year()).font(.callout).foregroundStyle(.secondary)
                }
                if !columns {
                    Text(item.folder ? "—" : byteText(item.bytes)).font(.callout).monospacedDigit()
                        .foregroundStyle(.secondary).frame(width: 78, alignment: .trailing)
                }
            }
            .frame(minHeight: columns ? 28 : 35).contentShape(Rectangle())
            .listRowSeparator(.hidden)
            .tag(item.id)
            .draggable(item.id)
            .dropDestination(for: URL.self) { urls, _ in drop(urls, on: item) }
        }
        .listStyle(.inset).scrollContentBackground(.hidden)
        .contextMenu(forSelectionType: URL.self) { ids in actions(ids) } primaryAction: { urls in
            activate()
            if let url = urls.first { deck.show(url, in: pane) }
        }
    }

    private func drop(_ urls: [URL], on item: Entry) -> Bool {
        deck.transfer(urls, to: item.folder ? item.id : pane.directory, move: !NSEvent.modifierFlags.contains(.option))
        return true
    }

    private func terminal(_ url: URL) {
        NSWorkspace.shared.open([url], withApplicationAt: URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app"),
                                configuration: NSWorkspace.OpenConfiguration()) { _, error in
            if let error { Task { @MainActor in deck.error = error.localizedDescription } }
        }
    }

    private func copyPath(_ url: URL) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.path, forType: .string)
    }

    @ViewBuilder private func actions(_ ids: Set<URL>) -> some View {
        if let url = ids.first {
            Button("Open") { activate(); deck.show(url, in: pane) }
            Button("Quick Look") { deck.peek = url }
            if url.isFolder {
                Button("Open in New Tab") { deck.openTab(at: url) }
                Button("Open in Terminal") { terminal(url) }
                Button("Pin Folder") { if !deck.library.pinned.contains(url) { deck.library.pinned.append(url) } }
            } else if ["md", "markdown"].contains(url.pathExtension.lowercased()) {
                Button("Edit Markdown…") { deck.textFile = url }
            }
            Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting(Array(ids)) }
            Divider()
            Button("Add to Shelf") { deck.add(Array(ids), to: deck.library.shelf.id) }
            if !deck.library.spaces.isEmpty {
                Menu("Add to Workspace") {
                    ForEach(deck.library.spaces) { group in Button(group.name) { deck.add(Array(ids), to: group.id) } }
                }
            }
            Divider()
            Button("Copy") { activate(); pane.selection = ids; deck.copy(cut: false) }
            Button("Cut") { activate(); pane.selection = ids; deck.copy(cut: true) }
            Button("Copy Path") { copyPath(url) }
            Button("Rename…") { activate(); pane.selection = ids; deck.input = .rename }
            Button("Duplicate…") { deck.transfer(Array(ids), to: pane.directory, move: false) }
            Button("Move to Trash…", role: .destructive) { deck.stage(ids.map { Change(.trash, $0) }, "Move to Trash") }
        } else {
            Button("New Folder…") { activate(); deck.input = .folder }
            Button("Paste Here…") { activate(); deck.paste() }
        }
    }
}

private struct FolderColumn: View {
    let directory: URL
    let selected: URL?
    let hidden: Bool
    let open: (URL) -> Void
    @State private var files: [Entry] = []
    @State private var failure: String?

    var body: some View {
        List(files) { file in
            Button { open(file.id) } label: {
                HStack(spacing: 7) {
                    FileGlyph(url: file.id, folder: file.folder, size: 23)
                    Text(file.name).lineLimit(1).truncationMode(.middle)
                        .foregroundStyle(selected?.path == file.id.path ? Color.deck : .primary)
                }
            }.buttonStyle(.plain)
        }.overlay { if let failure { Text(failure).font(.caption) } }
            .task(id: directory.path + String(hidden)) {
                do {
                    let result = try await Task.detached {
                        try Ordering.name.ordered(Listing.read(directory, hidden: hidden).items, reversed: false)
                    }.value
                    if !Task.isCancelled { files = result; failure = nil }
                } catch { if !Task.isCancelled { files = []; failure = error.localizedDescription } }
            }
    }
}
