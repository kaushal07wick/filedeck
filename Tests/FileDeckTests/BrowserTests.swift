import AppKit
import SwiftUI
import XCTest
@testable import FileDeck

final class BrowserTests: XCTestCase {
    @MainActor
    func testSessionAndCollections() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let deck = Deck(defaults: defaults)
        let path = URL(fileURLWithPath: "/tmp/Design", isDirectory: true)
        deck.openTab(at: path)
        deck.arrange(.four)
        deck.tab.pinned = true
        try deck.submit(.layout, text: "Studio", find: "")
        try deck.submit(.space, text: "Product", find: "")
        let group = try XCTUnwrap(deck.selectedGroup)
        deck.add([path, path], to: group.id)
        try deck.submit(.link, text: "https://example.org/", find: "")
        XCTAssertThrowsError(try deck.submit(.link, text: "file:///etc", find: ""))
        deck.save()
        let reopened = Deck(defaults: defaults)
        XCTAssertEqual(reopened.tabs.count, 2)
        XCTAssertEqual(reopened.tab.panes.count, 4)
        XCTAssertEqual(reopened.pane.directory, path)
        XCTAssertEqual(reopened.library.layouts.first?.name, "Studio")
        XCTAssertEqual(reopened.library.spaces.first?.items.count, 2)
        reopened.closeTab(1)
        XCTAssertEqual(reopened.tabs.count, 2)
        reopened.tab.index = 3
        reopened.arrange(.one)
        XCTAssertEqual(reopened.pane.directory, path)
    }

    func testDuplicateDetectionAndStaleKeeper() throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: folder) }
        for name in ["a", "b", "c", ".hidden"] {
            try Data((name == "c" ? "diff" : "same").utf8).write(to: folder.appendingPathComponent(name))
        }
        try fm.createSymbolicLink(at: folder.appendingPathComponent("link"), withDestinationURL: folder.appendingPathComponent("a"))
        try fm.linkItem(at: folder.appendingPathComponent("c"), to: folder.appendingPathComponent("hardlink"))
        let report = try Scan.inspect(folder)
        XCTAssertEqual(report.count, 3)
        XCTAssertEqual(report.duplicates.count, 1)
        let pair = try XCTUnwrap(report.duplicates.first)
        let change = Change(.trash, pair.id, duplicate: pair)
        try Data("changed".utf8).write(to: pair.keeper)
        XCTAssertEqual(BatchResult.run([change]).completed, 0)
        XCTAssertEqual(try Data(contentsOf: pair.id), Data("same".utf8))
    }

    func testTrashAndPutBack() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("FileDeck-\(UUID().uuidString).txt")
        try Data("test".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let result = BatchResult.run([Change(.trash, file)])
        XCTAssertEqual(result.completed, 1, "\(result.errors)")
        XCTAssertNil(Stamp(file))
        let restore = BatchResult.run(result.undo)
        XCTAssertEqual(restore.completed, 1, "\(restore.errors)")
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "test")
    }

    @MainActor
    func testWindowLayout() throws {
        _ = NSApplication.shared
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let deck = Deck(defaults: defaults)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(suite).appendingPathComponent("Studio")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root.deletingLastPathComponent()) }
        for name in ["Assets", "Design", "Developer", "Downloads", "Projects", "Reports", "Studio notes"] {
            try FileManager.default.createDirectory(at: root.appendingPathComponent(name), withIntermediateDirectories: false)
        }
        for name in ["Brief.md", "Budget.csv", "Preview.jpg", "Presentation.pdf", "Notes.txt"] {
            try Data(name.utf8).write(to: root.appendingPathComponent(name))
        }
        deck.pane.go(root)
        deck.pane.listing = try Listing.read(root, hidden: false)
        deck.pane.listing.items = Ordering.name.ordered(deck.pane.listing.items, reversed: false)
        for (mode, scheme) in [(Display.list, ColorScheme.dark), (.icons, .light), (.material, .dark), (.columns, .dark)] {
            deck.library.display = mode
            let host = NSHostingView(rootView: Browser(deck: deck).environment(\.colorScheme, scheme))
            let frame = NSRect(x: 0, y: 0, width: 1090, height: 700)
            let window = NSWindow(contentRect: frame, styleMask: [.titled, .resizable], backing: .buffered, defer: false)
            window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            XCTAssertGreaterThanOrEqual(host.bounds.width, 840)
            let image = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: image)
            XCTAssertGreaterThan(image.pixelsHigh, 500)
            // A missing resource can still leave the text visible over an empty inspector.
            var copperPixels = 0
            for x in stride(from: image.pixelsWide * 4 / 5, to: image.pixelsWide, by: 12) {
                for y in stride(from: 0, to: image.pixelsHigh, by: 12) {
                    guard let color = image.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                    if color.redComponent > 0.5 && color.redComponent - color.greenComponent > 0.2
                        && color.greenComponent > color.blueComponent + 0.05 { copperPixels += 1 }
                }
            }
            XCTAssertGreaterThan(copperPixels, 45, "Missing Material Texture card in \(mode.rawValue)")
            if let path = ProcessInfo.processInfo.environment["FILEDECK_SNAPSHOT"] {
                let url = URL(fileURLWithPath: path).deletingPathExtension()
                    .appendingPathExtension(mode.rawValue + ".png")
                try image.representation(using: .png, properties: [:])?.write(to: url)
            }
        }
    }

    @MainActor
    func testGlassFolder() throws {
        let glyph = FileGlyph(url: URL(fileURLWithPath: "/Downloads"), folder: true, size: 104)
        let renderer = ImageRenderer(content: glyph)
        renderer.scale = 4
        let image = NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage))
        func sample(_ x: Int, _ y: Int) throws -> NSColor {
            try XCTUnwrap(image.colorAt(x: x * 4, y: y * 4)?.usingColorSpace(.sRGB))
        }
        let tab = try sample(22, 16)
        XCTAssertGreaterThan(tab.blueComponent - tab.redComponent, 0.5)
        let paper = try sample(45, 29)
        XCTAssertGreaterThan(paper.redComponent, paper.blueComponent)
        // The frosted front softens the paper edge and fades to white at the base.
        let inside = try sample(24, 55)
        let outside = try sample(20, 55)
        XCTAssertLessThan(abs(inside.redComponent - outside.redComponent), 0.12)
        XCTAssertGreaterThan(try sample(52, 90).redComponent, 0.86)
        let lifted = ImageRenderer(content: GlassFolder(size: 104, hovering: true))
        lifted.scale = renderer.scale
        let hovered = NSBitmapImageRep(cgImage: try XCTUnwrap(lifted.cgImage))
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            XCTAssertGreaterThan(try XCTUnwrap(hovered.colorAt(x: 200, y: 44)).alphaComponent, 0.9)
        }
        for y in [150, 200, 300, 360] {
            XCTAssertEqual(image.colorAt(x: 200, y: y), hovered.colorAt(x: 200, y: y), "Cover moved on hover")
        }
        if let path = ProcessInfo.processInfo.environment["FILEDECK_SNAPSHOT"] {
            let url = URL(fileURLWithPath: path).deletingPathExtension().appendingPathExtension("Glass.png")
            try image.representation(using: .png, properties: [:])?.write(to: url)
            try hovered.representation(using: .png, properties: [:])?.write(to: url.appendingPathExtension("hover.png"))
        }
    }

    func testFreeUIArtworkAndSymbols() throws {
        for layer in ["Glass", "GlassBack", "GlassCover", "GlassPage", "GlassPaper",
                      "TextureBack", "TexturePaper", "TexturePocket"] {
            let url = try XCTUnwrap(Bundle.folderArt.url(forResource: layer, withExtension: "png"))
            let image = try XCTUnwrap(NSImage(contentsOf: url))
            XCTAssertTrue(image.isValid)
        }
        XCTAssertEqual(textureSymbol(for: "Downloads"), "arrow.down.circle")
        XCTAssertEqual(textureSymbol(for: "DESIGN"), "photo")
        XCTAssertNil(textureSymbol(for: "Client 07"))
    }
}
