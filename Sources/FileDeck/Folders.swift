import SwiftUI

// FreeUI Folders layers, rendered by scripts/freeui.mjs. See FreeUI-LICENSE.txt.
extension Bundle {
    static let folderArt = Bundle.main.url(forResource: "FileDeck_FileDeck", withExtension: "bundle")
        .flatMap(Bundle.init(url:)) ?? .module
}

private let artwork: [String: NSImage] = {
    let urls = Bundle.folderArt.urls(forResourcesWithExtension: "png", subdirectory: nil) ?? []
    var images: [String: NSImage] = [:]
    for url in urls {
        images[url.deletingPathExtension().lastPathComponent] = NSImage(contentsOf: url)
    }
    return images
}()

private func layer(_ name: String) -> some View {
    Image(nsImage: artwork[name] ?? NSImage(named: NSImage.folderName)!)
        .resizable().interpolation(.high)
}

struct FolderMark {
    let symbol: String?
    let shift: Double
    let tint: Color

    init(_ symbol: String?, _ shift: Double = 0, _ tint: Color = .blue) {
        self.symbol = symbol
        self.shift = shift
        self.tint = tint
    }

    static func named(_ name: String) -> FolderMark {
        switch name.lowercased() {
        case "downloads": FolderMark("arrow.down.circle", -74, .green)
        case "applications", "apps": FolderMark("square.grid.2x2", 42, .indigo)
        case "workspace", "workspaces", "projects": FolderMark("square.stack.3d.up", 42, .indigo)
        case "desktop": FolderMark("desktopcomputer")
        case "pictures", "photos", "images", "design": FolderMark("photo", 112, .pink)
        case "music", "audio": FolderMark("music.note", 135, .pink)
        case "movies", "videos": FolderMark("film", 65, .purple)
        case "documents": FolderMark("doc.text")
        case "developer", "development", "code", "src": FolderMark("chevron.left.forwardslash.chevron.right", 176, .orange)
        case "library", "storage": FolderMark("square.stack", -34, .teal)
        case "public", "shared": FolderMark("person.2", -67, .green)
        case "archives", "backup", "backups": FolderMark("archivebox", 175, .orange)
        case "icloud drive", "com~apple~clouddocs": FolderMark("icloud")
        case "reports", "spreadsheets": FolderMark("chart.bar", -72, .green)
        case "assets": FolderMark("sparkles", -35, .teal)
        default: FolderMark(nil)
        }
    }
}

struct GlassFolder: View {
    let mark: FolderMark
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @State private var pointer: Double?

    private var open: Bool { !reduceMotion && pointer != nil }
    private var unit: CGFloat { size / 104 }

    var body: some View {
        ZStack {
            if size < 45 {
                layer("Glass").hueRotation(.degrees(mark.shift))
            } else {
                Rectangle().fill(mark.tint.gradient).mask(layer("GlassBack"))
                layer("GlassPage")
                    .rotationEffect(.degrees(open ? -10 : 0))
                    .offset(x: open ? -6 * unit : 0, y: open ? -22 * unit : 0)
                layer("GlassPaper")
                    .rotationEffect(.degrees(open ? 9 : 0))
                    .offset(x: open ? 6 * unit : 0, y: open ? -30 * unit : 0)
                layer("GlassCover").hueRotation(.degrees(mark.shift))
                    .rotation3DEffect(.degrees(open ? 34 : 0), axis: (1, 0, 0), anchor: UnitPoint(x: 0.5, y: 0.9))
            }
            ZStack {
                let cover = RoundedRectangle(cornerRadius: unit * 14, style: .continuous)
                cover.fill(LinearGradient(colors: [
                    mark.tint.opacity(opaque ? 1 : 0.24), mark.tint.opacity(opaque ? 1 : 0.76)
                ], startPoint: .topLeading, endPoint: .bottomTrailing))
                cover.strokeBorder(.white.opacity(0.56), lineWidth: max(0.45, unit))
                if let symbol = mark.symbol {
                    Image(systemName: symbol).font(.system(size: unit * 28, weight: .bold))
                        .foregroundStyle(.white).shadow(color: .black.opacity(0.26), radius: unit, y: unit)
                }
            }
            .frame(width: unit * 92, height: unit * 58)
            .rotation3DEffect(.degrees(open ? 34 : 0), axis: (1, 0, 0), anchor: .bottom)
            .offset(y: unit * 13)
        }
        .frame(width: size, height: size)
        .rotation3DEffect(.degrees(reduceMotion ? 0 : (pointer ?? 0) * 12), axis: (0, 1, 0))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: pointer)
        .animation(reduceMotion ? nil : .spring(duration: 0.48, bounce: 0.25), value: open)
        .onContinuousHover { phase in
            guard size >= 45, !reduceMotion else { return }
            switch phase {
            case .active(let point): pointer = max(-1, min(1, 2 * point.x / size - 1))
            case .ended: pointer = nil
            }
        }
        .accessibilityHidden(true)
    }
}

struct FileGlyph: View {
    let url: URL
    let folder: Bool
    let size: CGFloat

    var body: some View {
        if folder {
            GlassFolder(mark: .named(url.title), size: size)
        } else {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                .resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
        }
    }
}

struct TextureFolder: View {
    let title: String
    let caption: String
    let files: [Entry]
    var entry: Entry? = nil
    @State private var peek: [Entry] = []
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var bytes: Int64 { files.lazy.filter(\.regular).reduce(0) { $0 + $1.bytes } }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            ZStack(alignment: .topLeading) {
                layer("TextureBack")
                let sheets = entry == nil ? Array(files.prefix(3)) : peek
                ForEach(0..<(entry != nil && sheets.isEmpty ? 2 : sheets.count), id: \.self) { index in
                    layer("TexturePaper")
                        .frame(width: w * 0.76, height: w * 0.39)
                        .shadow(color: .black.opacity(0.15), radius: 3, y: 1)
                        .overlay(alignment: .topLeading) {
                            if sheets.indices.contains(index) {
                                let file = sheets[index]
                                Label(file.name, systemImage: file.folder ? "folder.fill" : "doc.fill")
                                    .font(.system(size: max(8, w * 0.043), weight: .medium))
                                    .lineLimit(1).truncationMode(.middle).foregroundStyle(Color(white: 0.17))
                                    .padding(.horizontal, 7).padding(.top, w * 0.017).opacity(hovering ? 1 : 0)
                            }
                        }
                        .offset(x: w * (0.065 + CGFloat(index) * 0.048),
                                y: w * (hovering ? 0.145 + CGFloat(index) * 0.094 : 0.39 + CGFloat(index) * 0.011))
                        .animation(reduceMotion ? nil : .spring(duration: 0.38, bounce: 0.08).delay(Double(index) * 0.045), value: hovering)
                }
                layer("TexturePocket")
                VStack(alignment: .leading, spacing: 0) {
                    Spacer()
                    Text(title.uppercased()).font(.system(size: max(13, w * 0.067), weight: .semibold, design: .monospaced))
                        .truncationMode(.middle)
                    Text(caption.uppercased()).font(.system(size: max(9, w * 0.041), design: .monospaced)).padding(.top, 3)
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        if let entry {
                            Text(entry.modified, format: .dateTime.month().day().year())
                            Spacer(minLength: 0)
                            Image(systemName: FolderMark.named(title).symbol ?? "folder")
                        } else {
                            Text("\(files.count)").font(.system(size: max(14, w * 0.075), weight: .bold, design: .monospaced))
                            Text(files.count == 1 ? "ITEM" : "ITEMS")
                            Spacer(minLength: 0)
                            if bytes > 0 { Text(byteText(bytes).uppercased()) }
                        }
                    }.font(.system(size: max(9, w * 0.043), weight: .medium, design: .monospaced))
                        .padding(.top, w * 0.047)
                }
                .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.85).padding(w * 0.06)
            }
        }
        .aspectRatio(1 / 0.97, contentMode: .fit)
        .shadow(color: .black.opacity(0.12), radius: 7, y: 4)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .task(id: hovering) {
            guard hovering, let entry else { return }
            try? await Task.sleep(for: .milliseconds(230))
            guard !Task.isCancelled else { return }
            let sample = await Task.detached(priority: .utility) {
                guard let walker = FileManager.default.enumerator(at: entry.id, includingPropertiesForKeys: Array(Entry.keys),
                    options: [.skipsHiddenFiles, .skipsSubdirectoryDescendants]) else { return [Entry]() }
                return walker.prefix(3).compactMap { ($0 as? URL).map(Entry.init) }
            }.value
            if !Task.isCancelled { peek = sample }
        }
        .accessibilityElement(children: .combine)
        .help("Sizes include listed files only. Hover to preview names.")
    }
}

extension View {
    @ViewBuilder func searchSurface(opaque: Bool) -> some View {
        if #available(macOS 26.0, *), !opaque {
            background(.primary.opacity(0.045), in: Capsule())
                .glassEffect(.regular, in: Capsule())
                .overlay(Capsule().strokeBorder(.primary.opacity(0.08)))
        } else {
            background(Color(nsColor: .controlBackgroundColor), in: Capsule())
                .overlay(Capsule().strokeBorder(.primary.opacity(0.1)))
        }
    }
}
