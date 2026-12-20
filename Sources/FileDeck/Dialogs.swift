import SwiftUI

struct InputView: View {
    let form: Input
    let deck: Deck
    @State private var text = ""
    @State private var find = ""
    @State private var problem: String?
    @State private var matches: [URL] = []
    @FocusState private var focused: Bool

    var many: Bool { form == .rename && deck.pane.selection.count > 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(form.rawValue).font(.title2.bold())
            if many {
                TextField("Find text in \(deck.pane.selection.count) names", text: $find)
                Text("Leave Find empty to add a prefix.").font(.callout).foregroundStyle(.secondary)
            }
            if form == .note {
                TextEditor(text: $text).font(.body).frame(height: 137).focused($focused)
            } else {
                TextField(many ? "Replacement or prefix" : form == .link ? "https://…" : form.rawValue, text: $text)
                    .focused($focused).textFieldStyle(.roundedBorder)
            }
            if form == .path {
                ForEach(matches, id: \.self) { url in
                    Button { text = url.shortPath + "/" } label: { Label(url.title, systemImage: "folder") }.buttonStyle(.plain)
                }
            }
            if let problem { Text(problem).foregroundStyle(.red) }
            HStack {
                Spacer()
                Button("Cancel") { deck.input = nil }.keyboardShortcut(.cancelAction)
                Button(many ? "Review…" : "OK") {
                    do {
                        try deck.submit(form, text: text, find: find)
                        deck.input = nil
                    } catch { problem = error.localizedDescription }
                }.keyboardShortcut(.defaultAction)
            }
        }.padding(24).frame(width: 420)
        .onAppear {
            switch form {
            case .rename where !many: text = deck.pane.selection.first?.title ?? ""
            case .path: text = deck.pane.directory.shortPath + "/"
            case .note: text = deck.library.notes[deck.pane.directory.path] ?? ""
            case .renameTab: text = deck.tab.label
            default: break
            }
            focused = true
        }
        .task(id: text) {
            guard form == .path else { return }
            let value = text, base = deck.pane.directory
            try? await Task.sleep(for: .milliseconds(140))
            guard !Task.isCancelled else { return }
            let choices = await Task.detached {
                let url = URL(fileURLWithPath: (value as NSString).expandingTildeInPath, relativeTo: base)
                let directory = value.hasSuffix("/") ? url : url.deletingLastPathComponent()
                let prefix = value.hasSuffix("/") ? "" : url.title.lowercased()
                let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isDirectoryKey],
                                                                         options: [.skipsHiddenFiles])) ?? []
                return Array(files.lazy.filter { $0.title.lowercased().hasPrefix(prefix) && $0.isFolder }.prefix(5))
            }.value
            if !Task.isCancelled { matches = choices }
        }
    }
}

struct ReviewView: View {
    let review: Review
    let deck: Deck
    @State private var chosen: Set<UUID>
    init(review: Review, deck: Deck) {
        self.review = review
        self.deck = deck
        _chosen = State(initialValue: Set(review.changes.map(\.id)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text(review.title).font(.title2.bold())
                Spacer()
                Button("All") { chosen = Set(review.changes.map(\.id)) }
                Button("None") { chosen.removeAll() }
            }
            if review.changes.first?.action == .tidy {
                Text("Folders, hidden files and recent or incomplete downloads stay in place.").foregroundStyle(.secondary)
            }
            List(review.changes) { change in
                Toggle(isOn: Binding(get: { chosen.contains(change.id) }, set: { on in
                    if on { chosen.insert(change.id) } else { chosen.remove(change.id) }
                })) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(change.source.shortPath).lineLimit(1).truncationMode(.middle)
                        if change.target != nil {
                            Text("→  " + change.summary).font(.callout).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }.padding(.vertical, 4)
                }.help(change.source.shortPath + "\n" + change.summary)
            }.frame(height: 290)
            HStack {
                Text("\(chosen.count) of \(review.changes.count) selected").foregroundStyle(.secondary)
                Spacer()
                Button("Cancel") { deck.review = nil }.keyboardShortcut(.cancelAction)
                Button(review.changes.first?.action == .trash ? "Move to Trash" : "Apply") {
                    deck.review = nil
                    deck.enqueue(review.changes.filter { chosen.contains($0.id) })
                }.keyboardShortcut(.defaultAction).disabled(chosen.isEmpty)
            }
        }.padding(24).frame(width: 620)
    }
}

struct MarkdownView: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss
    @State private var original: String?
    @State private var text = ""
    @State private var message: String?
    @State private var confirm = false
    private var dirty: Bool { original != nil && original != text }

    var body: some View {
        VStack {
            HStack {
                Text(url.title).font(.headline)
                Spacer()
                Button("Close") { if dirty { confirm = true } else { dismiss() } }.keyboardShortcut(.cancelAction)
                Button("Save") { save() }.keyboardShortcut("s").disabled(!dirty)
            }
            if let message { Text(message).foregroundStyle(.red) }
            HSplitView {
                TextEditor(text: $text).font(.system(.body, design: .monospaced)).disabled(original == nil)
                ScrollView {
                    VStack(alignment: .leading, spacing: 9) {
                        let lines = text.components(separatedBy: .newlines)
                        ForEach(lines.indices, id: \.self) { index in
                            let line = lines[index]
                            let level = line.prefix(while: { $0 == "#" }).count
                            let value = level > 0 ? String(line.dropFirst(level)) : line
                            Text((try? AttributedString(markdown: value, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(value))
                                .font(level == 1 ? .title : level > 1 ? .title3 : .body)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding().textSelection(.enabled)
                }
                .environment(\.openURL, OpenURLAction { ["http", "https"].contains($0.scheme?.lowercased() ?? "") ? .systemAction : .discarded })
            }
        }
        .padding(18).frame(width: 780, height: 490)
        .interactiveDismissDisabled(dirty)
        .confirmationDialog("Discard unsaved changes?", isPresented: $confirm) {
            Button("Discard", role: .destructive) { dismiss() }
        }
        .onAppear {
            do {
                guard let stamp = Stamp(url), stamp.size <= 1_000_000, Entry(url).regular else {
                    throw FileProblem("Choose a local Markdown file up to 1 MB.")
                }
                text = try String(contentsOf: url, encoding: .utf8)
                original = text
            } catch { message = error.localizedDescription }
        }
    }

    private func save() {
        do {
            guard Entry(url).regular, let original, try Data(contentsOf: url) == Data(original.utf8) else {
                throw FileProblem("The original changed on disk. Copy your edits before reopening.")
            }
            try text.write(to: url, atomically: true, encoding: .utf8)
            self.original = text
            message = nil
        } catch { message = error.localizedDescription }
    }
}
