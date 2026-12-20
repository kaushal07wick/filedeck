import SwiftUI
import QuickLook

@main
struct FileDeckApp: App {
    @State private var deck = Deck()

    var body: some Scene {
        Window("FileDeck", id: "main") {
            Browser(deck: deck)
        }
        .defaultSize(width: 1220, height: 790)
        .commands { FileCommands(deck: deck) }

        MenuBarExtra("FileDeck Shelf", systemImage: "square.stack.3d.up") {
            ShelfMenu(deck: deck)
        }
        .menuBarExtraStyle(.window)
    }
}

struct FileCommands: Commands {
    let deck: Deck

    private func edit(_ action: Selector, or fallback: () -> Void) {
        if let editor = NSApp.keyWindow?.firstResponder as? NSTextView {
            NSApp.sendAction(action, to: editor, from: nil)
        } else if deck.page == .files && NSApp.keyWindow?.sheetParent == nil {
            fallback()
        }
    }

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Tab") { deck.openTab() }.keyboardShortcut("t")
            Button("Close Tab") { deck.closeTab(deck.tabIndex) }
                .keyboardShortcut("w", modifiers: [.command, .shift])
                .disabled(deck.tabs.count < 2 || deck.tab.pinned)
            Button("Open Folder…") { deck.choose() }.keyboardShortcut("o")
            Button("Go to Folder…") { deck.input = .path }.keyboardShortcut("l")
            Divider()
            Button("New Folder…") { deck.page = .files; deck.input = .folder }.keyboardShortcut("n", modifiers: [.command, .shift])
            Button("New File…") { deck.page = .files; deck.input = .file }.keyboardShortcut("n")
            Button("New Workspace…") { deck.input = .space }.keyboardShortcut("n", modifiers: [.command, .option])
        }
        CommandGroup(replacing: .pasteboard) {
            Button("Cut") { edit(#selector(NSText.cut(_:))) { deck.copy(cut: true) } }.keyboardShortcut("x")
            Button("Copy") { edit(#selector(NSText.copy(_:))) { deck.copy(cut: false) } }.keyboardShortcut("c")
            Button("Paste") { edit(#selector(NSText.paste(_:))) { deck.paste() } }.keyboardShortcut("v")
            Button("Move Here") { deck.paste(move: true) }.keyboardShortcut("v", modifiers: [.command, .option]).disabled(deck.page != .files)
            Button("Select All") { edit(#selector(NSText.selectAll(_:))) {
                deck.pane.selection = Set(deck.pane.listing.items.map(\.id))
            }}.keyboardShortcut("a")
            Divider()
            Button("Rename…") { deck.input = .rename }.keyboardShortcut("r", modifiers: [.command, .shift]).disabled(!deck.canEdit)
            Button("Move to Trash…") {
                deck.stage(deck.pane.selected.map { Change(.trash, $0) }, "Move to Trash")
            }.keyboardShortcut(.delete).disabled(!deck.canEdit)
        }
        CommandGroup(replacing: .undoRedo) {
            Button("Undo") {
                if let editor = NSApp.keyWindow?.firstResponder as? NSTextView { editor.undoManager?.undo() }
                else if NSApp.keyWindow?.sheetParent == nil { deck.undo() }
            }.keyboardShortcut("z")
            Button("Redo Typing") {
                (NSApp.keyWindow?.firstResponder as? NSTextView)?.undoManager?.redo()
            }.keyboardShortcut("z", modifiers: [.command, .shift])
        }
        CommandGroup(after: .appSettings) {
            Button("Open Full Disk Access Settings…") {
                NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
            }
        }
        CommandMenu("Browse") {
            Button("Back") { deck.pane.back() }.keyboardShortcut("[")
            Button("Forward") { deck.pane.forward() }.keyboardShortcut("]")
            Button("Enclosing Folder") { deck.show(deck.pane.directory.deletingLastPathComponent()) }.keyboardShortcut(.upArrow)
            Button("Open Selection") { if let url = deck.pane.selected.first { deck.show(url) } }.keyboardShortcut(.downArrow)
            Button("Refresh") { deck.pane.revision += 1 }.keyboardShortcut("r")
            Button("Find") { deck.page = .files; deck.searchFocus += 1 }.keyboardShortcut("f")
            Button("Search This Mac") { deck.page = .files; deck.pane.area = .mac; deck.searchFocus += 1 }.keyboardShortcut("k")
            Divider()
            Button("Toggle Split") { deck.arrange(deck.tab.panes.count > 1 ? .one : .two) }.keyboardShortcut("d")
            Button("Copy to Next Pane…") { deck.across(move: false) }
                .keyboardShortcut(KeyEquivalent(Character(Unicode.Scalar(NSF5FunctionKey)!)), modifiers: [])
                .disabled(!deck.canEdit || deck.tab.panes.count == 1)
            Button("Move to Next Pane…") { deck.across(move: true) }
                .keyboardShortcut(KeyEquivalent(Character(Unicode.Scalar(NSF6FunctionKey)!)), modifiers: [])
                .disabled(!deck.canEdit || deck.tab.panes.count == 1)
            Button("Toggle Inspector") { deck.library.preview.toggle() }.keyboardShortcut("i", modifiers: [.command, .option])
            Button("Toggle Hidden Files") { deck.library.hidden.toggle() }.keyboardShortcut(".", modifiers: [.command, .shift])
        }
    }
}

struct Browser: View {
    @Bindable var deck: Deck
    @Environment(\.scenePhase) private var phase
    @State private var visibility: NavigationSplitViewVisibility = .all

    var title: String {
        switch deck.page {
        case .files: deck.pane.directory.title
        case .group: deck.selectedGroup?.name ?? "Library"
        case .storage: "Storage"
        case .tools: "Developer"
        }
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $visibility) {
            Sidebar(deck: deck).navigationSplitViewColumnWidth(min: 176, ideal: 209, max: 280)
        } detail: {
            VStack(spacing: 0) {
                if deck.tabs.count > 1 || deck.tab.pinned || !deck.tab.label.isEmpty || deck.page != .files {
                    Tabs(deck: deck)
                }
                switch deck.page {
                case .files: FileArea(deck: deck)
                case .group:
                    if let group = deck.selectedGroup { CollectionView(group: group, deck: deck) }
                case .storage: StorageView(deck: deck)
                case .tools: DeveloperView(deck: deck)
                }
                Divider()
                StatusBar(deck: deck)
            }
            .background(Color.canvas)
            .navigationTitle(title)
            .toolbar { BrowserTools(deck: deck) }
        }
        .frame(minWidth: 840, minHeight: 520)
        .tint(.deck)
        .quickLookPreview($deck.peek)
        .sheet(item: $deck.input) { InputView(form: $0, deck: deck) }
        .sheet(item: $deck.review) { ReviewView(review: $0, deck: deck) }
        .sheet(isPresented: Binding(get: { deck.textFile != nil }, set: { if !$0 { deck.textFile = nil } })) {
            if let url = deck.textFile { MarkdownView(url: url) }
        }
        .alert("FileDeck", isPresented: Binding(get: { deck.error != nil }, set: { if !$0 { deck.error = nil } })) {
            Button("OK") { deck.error = nil }
        } message: { Text(deck.error ?? "") }
        .onChange(of: phase) { _, phase in
            if phase != .active { deck.save() }
            else { for pane in deck.tab.panes where pane.problem != nil { pane.revision += 1 } }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in deck.save() }
    }
}

extension Color {
    static let deck = Color(nsColor: .controlAccentColor)
    static let canvas = Color(nsColor: NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return NSColor(srgbRed: 0.105, green: 0.108, blue: 0.126, alpha: 1)
        }
        return NSColor(srgbRed: 0.995, green: 0.995, blue: 1, alpha: 1)
    })
}

struct BrowserTools: ToolbarContent {
    @Bindable var deck: Deck

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .navigation) {
            Button("Back", systemImage: "chevron.left") { deck.pane.back() }.disabled(deck.pane.backStack.isEmpty || deck.page != .files)
            Button("Forward", systemImage: "chevron.right") { deck.pane.forward() }.disabled(deck.pane.forwardStack.isEmpty || deck.page != .files)
            Button("Up", systemImage: "arrow.up") { deck.show(deck.pane.directory.deletingLastPathComponent()) }
        }
        ToolbarItemGroup {
            Menu("New", systemImage: "plus") {
                Button("New Tab", systemImage: "plus.square.on.square") { deck.openTab() }
                Button("New File…", systemImage: "doc.badge.plus") { deck.page = .files; deck.input = .file }
                Button("New Folder…", systemImage: "folder.badge.plus") { deck.page = .files; deck.input = .folder }
                Button("Open Folder…", systemImage: "folder") { deck.choose() }
                Button("New Workspace…", systemImage: "square.stack") { deck.input = .space }
            }
            if deck.page == .files {
                Picker("View", selection: $deck.library.display) {
                    ForEach(Display.allCases, id: \.self) { Label($0.rawValue, systemImage: $0.symbol).tag($0) }
                }.pickerStyle(.segmented).help("File view")
                Menu("Sort", systemImage: "arrow.up.arrow.down") {
                    Picker("Sort by", selection: $deck.library.ordering) {
                        ForEach(Ordering.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Toggle("Reverse Order", isOn: $deck.library.reversed)
                    Toggle("Show Hidden Files", isOn: $deck.library.hidden)
                }
                Menu("Layout", systemImage: deck.tab.arrangement.symbol) {
                    ForEach(Arrangement.allCases, id: \.self) { layout in
                        Button(layout.rawValue, systemImage: layout.symbol) { deck.arrange(layout) }
                    }
                    Divider()
                    Button("Save Layout…") { deck.input = .layout }
                }
                Button("Inspector", systemImage: "sidebar.right") { deck.library.preview.toggle() }
                    .disabled(deck.tab.panes.count != 1)
            }
        }
    }
}
