import SwiftUI
import Quartz

struct CollectionView: View {
    let group: CollectionGroup
    let deck: Deck
    @State private var query = ""
    @State private var hovered = false
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text(group.name).font(.title.bold())
                    Text("\(group.items.count) saved references").foregroundStyle(.secondary)
                }
                Spacer()
                if group.id != deck.library.links.id {
                    Button("Add Files…") { deck.choose(for: group.id) }
                }
                if group.id != deck.library.shelf.id { Button("Add Link…") { deck.input = .link } }
            }.padding(21)
            TextField("Filter \(group.name)", text: $query).textFieldStyle(.roundedBorder).padding(.horizontal, 20)
            List(group.items.filter { query.isEmpty || $0.absoluteString.localizedStandardContains(query) }, id: \.self) { url in
                HStack(spacing: 13) {
                    Button {
                        deck.show(url)
                    } label: {
                        HStack(spacing: 13) {
                            if url.isFileURL {
                                FileGlyph(url: url, folder: url.isFolder, size: 38)
                            } else { Image(systemName: "link").foregroundStyle(Color.deck).font(.title2).frame(width: 34) }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(url.isFileURL ? url.title : url.host ?? url.absoluteString).font(.headline)
                                Text(url.isFileURL ? url.shortPath : url.absoluteString).foregroundStyle(.secondary)
                                    .lineLimit(1).truncationMode(.middle)
                            }
                            Spacer()
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).draggable(url)
                    if url.isFileURL {
                        Button("Preview", systemImage: "eye") { deck.peek = url }
                        Button("Reveal", systemImage: "magnifyingglass") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                    }
                    Button("Remove Reference", systemImage: "xmark") { deck.remove(url, from: group.id) }
                }.padding(.vertical, 6).buttonStyle(.borderless).labelStyle(.iconOnly)
            }
            .overlay {
                if group.items.isEmpty {
                    ContentUnavailableView("Nothing saved yet", systemImage: "square.stack.3d.up",
                        description: Text(group.id == deck.library.links.id ? "Add a web link." : "Drop files here. Originals stay in their folders."))
                        .allowsHitTesting(false)
                }
            }
        }
        .overlay { if hovered { Rectangle().stroke(Color.deck, lineWidth: 3).allowsHitTesting(false) } }
        .dropDestination(for: URL.self) { urls, _ in
            let accepted = urls.filter {
                ($0.isFileURL && group.id != deck.library.links.id) ||
                (["http", "https"].contains($0.scheme?.lowercased() ?? "") && group.id != deck.library.shelf.id)
            }
            deck.add(accepted, to: group.id)
            return !accepted.isEmpty
        } isTargeted: { hovered = $0 }
    }
}

struct ShelfMenu: View {
    let deck: Deck
    @Environment(\.openWindow) private var openWindow
    @State private var hovered = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("FileDeck Shelf", systemImage: "square.stack.3d.up.fill").font(.headline)
                Spacer()
                Button("Open FileDeck") {
                    deck.page = .group(deck.library.shelf.id)
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
            }
            Divider()
            if deck.library.shelf.items.isEmpty {
                Text("Drop files here, then drag them into another app.").foregroundStyle(.secondary).padding(.vertical, 14)
            } else {
                ScrollView {
                    ForEach(deck.library.shelf.items, id: \.self) { url in
                        HStack {
                            FileGlyph(url: url, folder: url.isFolder, size: 28)
                            Text(url.title).lineLimit(1)
                            Spacer()
                            Button("Remove", systemImage: "xmark") { deck.remove(url, from: deck.library.shelf.id) }
                                .labelStyle(.iconOnly).buttonStyle(.plain)
                        }.draggable(url).help(url.path)
                    }
                }.frame(maxHeight: 270)
            }
            Divider()
            Button("Quit FileDeck") { NSApp.terminate(nil) }.buttonStyle(.plain)
        }
        .frame(width: 300).padding()
        .background(hovered ? Color.deck.opacity(0.16) : .clear)
        .dropDestination(for: URL.self) { urls, _ in
            deck.add(urls.filter(\.isFileURL), to: deck.library.shelf.id)
            return true
        } isTargeted: { hovered = $0 }
    }
}

private struct Preview: NSViewRepresentable {
    let url: URL
    func makeNSView(context: Context) -> QLPreviewView {
        let view = QLPreviewView(frame: .zero, style: .normal)!
        view.autostarts = false
        return view
    }
    func updateNSView(_ view: QLPreviewView, context: Context) {
        if (view.previewItem as? NSURL) != (url as NSURL) { view.previewItem = url as NSURL }
    }
    static func dismantleNSView(_ view: QLPreviewView, coordinator: ()) { view.previewItem = nil }
}

struct Inspector: View {
    let pane: Pane
    let deck: Deck
    private var item: Entry? {
        guard pane.selection.count == 1, let url = pane.selection.first else { return nil }
        return pane.listing.items.first { $0.id == url }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let item {
                    if item.folder {
                        SelectedFolder(item: item, hidden: deck.library.hidden)
                            .id(item.id)
                    } else {
                        Preview(url: item.id).frame(height: 210).clipShape(RoundedRectangle(cornerRadius: 12))
                        Text(item.name).font(.headline).textSelection(.enabled)
                    }
                    Text(item.id.deletingLastPathComponent().shortPath).foregroundStyle(.secondary).textSelection(.enabled)
                    Divider()
                    LabeledContent("Kind", value: item.folder ? "Folder" : item.kind)
                    if !item.folder { LabeledContent("Size", value: byteText(item.bytes)) }
                    LabeledContent("Modified", value: item.modified.formatted(date: .abbreviated, time: .omitted))
                    Divider()
                    Button("Quick Look", systemImage: "eye") { deck.peek = item.id }
                    Button("Add to Shelf", systemImage: "tray.and.arrow.down") { deck.add([item.id], to: deck.library.shelf.id) }
                    if ["md", "markdown"].contains(item.id.pathExtension.lowercased()) {
                        Button("Edit Markdown…") { deck.textFile = item.id }
                    }
                } else {
                    overview
                }
            }
            .buttonStyle(.plain).padding(.horizontal, 20).padding(.bottom, 22)
            .padding(.top, item?.folder == false ? 18 : 0)
        }
        .background(Color.primary.opacity(0.025))
    }

    private var overview: some View {
        let files = pane.listing.items.filter { pane.selection.isEmpty || pane.selection.contains($0.id) }
        let groups = Dictionary(grouping: files, by: \.kind).sorted {
            $0.value.count == $1.value.count ? $0.key < $1.key : $0.value.count > $1.value.count
        }
        let caption = !pane.selection.isEmpty ? "Selected items" : pane.query.isEmpty ? "Folder overview" : "Search results"
        return VStack(alignment: .leading, spacing: 16) {
            TextureFolder(title: pane.directory.title, caption: caption, files: files)
                .padding(.bottom, 6)
            if !files.isEmpty {
                Text("Contents").font(.headline)
                ForEach(groups, id: \.key) { group in
                    Button { pane.selection = Set(group.value.map(\.id)) } label: {
                        HStack(spacing: 10) {
                            Text(group.key)
                            Spacer(minLength: 3)
                            GeometryReader { geo in
                                Capsule().fill(.primary.opacity(0.065))
                                    .overlay(alignment: .leading) {
                                        Capsule().fill(Color.deck.opacity(0.7))
                                            .frame(width: max(3, geo.size.width * CGFloat(group.value.count) / CGFloat(files.count)))
                                    }
                            }.frame(width: 44, height: 4)
                            Text("\(group.value.count)").monospacedDigit().foregroundStyle(.secondary).frame(minWidth: 20, alignment: .trailing)
                        }.contentShape(Rectangle())
                    }.help("Select " + group.key.lowercased())
                }
                Divider()
            }
            Button("Organize by Kind…", systemImage: "square.grid.2x2") {
                deck.stage(Change.organize(files), "Organize by Kind")
            }.disabled(!pane.query.isEmpty || pane.loading)
            Button("Folder Note…", systemImage: "note.text") { deck.input = .note }
        }
    }
}

private struct SelectedFolder: View {
    let item: Entry
    let hidden: Bool
    @State private var contents: [Entry]?
    @State private var problem: String?

    var body: some View {
        Group {
            if let contents {
                TextureFolder(title: item.name, caption: "Folder preview", files: contents)
            } else {
                VStack {
                    GlassFolder(mark: .named(item.name), size: 98)
                    Text(item.name).font(.headline)
                    if let problem { Text(problem).font(.callout).foregroundStyle(.secondary) }
                }.frame(maxWidth: .infinity)
            }
        }
        .task(id: hidden) {
            do {
                try await Task.sleep(for: .milliseconds(180))
                let url = item.id
                let result = try await Task.detached(priority: .utility) {
                    try Listing.read(url, hidden: hidden).items
                }.value
                if !Task.isCancelled { contents = result }
            } catch {
                if !Task.isCancelled { contents = nil; problem = error.localizedDescription }
            }
        }
    }
}
