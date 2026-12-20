import AppKit
import SwiftUI
import XCTest
@testable import FileDeck

final class SidebarTests: XCTestCase {
    @MainActor
    func testClicksFollowVisibleSidebarRowsUnderToolbar() async throws {
        _ = NSApplication.shared
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let deck = Deck(defaults: defaults)
        let host = NSHostingView(rootView: Sidebar(deck: deck))
        let frame = NSRect(x: 0, y: 0, width: 209, height: 650)
        let window = NSWindow(contentRect: frame, styleMask: [.titled, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.contentView = host
        window.toolbar = NSToolbar()
        window.alphaValue = 0
        window.orderBack(nil)
        defer { window.orderOut(nil) }

        // Find the painted selection at its trailing edge without assuming a toolbar height.
        func stripe() async throws -> [CGFloat] {
            try await Task.sleep(for: .milliseconds(60))
            host.layoutSubtreeIfNeeded()
            let image = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: image)
            return try (0..<image.pixelsHigh).map { y in
                let pixel = try XCTUnwrap(image.colorAt(x: image.pixelsWide * 4 / 5, y: y)?.usingColorSpace(.sRGB))
                return (pixel.redComponent - 0.5) * pixel.alphaComponent
            }
        }

        deck.browse(FileManager.default.temporaryDirectory)
        let reference = try await stripe()
        for name in ["Downloads", "Documents", "Pictures"] {
            let folder = URL.homeDirectory.appendingPathComponent(name, isDirectory: true)
            deck.browse(folder)
            let pixels = try await stripe()
            let changed = pixels.indices.filter { abs(reference[$0] - pixels[$0]) > 0.02 }
            let first = try XCTUnwrap(changed.first)
            let last = try XCTUnwrap(changed.last)
            let scale = host.bounds.height / CGFloat(pixels.count)
            for fraction in [0.1, 0.5, 0.9] {
                deck.page = .storage
                let y = (CGFloat(first) + CGFloat(last - first) * fraction) * scale
                let point = host.convert(NSPoint(x: 80, y: y), to: nil)
                for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                    let event = try XCTUnwrap(NSEvent.mouseEvent(
                        with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                        windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
                    window.sendEvent(event)
                }
                try await Task.sleep(for: .milliseconds(40))
                XCTAssertEqual(deck.page, .files)
                XCTAssertEqual(deck.pane.directory.path, folder.path, "Click at y = \(y) on \(name)")
            }
        }
    }
}
