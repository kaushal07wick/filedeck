# FileDeck

FileDeck is an open-source macOS file manager built with SwiftUI and AppKit. Keep up to four folders in view, collect project files and links in one workspace, and review bulk changes before applying them.

## Try it locally

Use macOS 15 or newer with Xcode 16 or newer and its command line tools. The package uses Apple frameworks without third-party dependencies.

```sh
git clone https://github.com/kaushal07wick/filedeck.git
cd filedeck
swift test
./scripts/bundle.sh
open dist/FileDeck.app
```

The build script makes a locally signed app for the current Mac. FileDeck has no installer or update service. The window test needs a logged-in graphical session and renders offscreen.

## Interactive HTML design

Open [Design/index.html](Design/index.html) in a local checkout. The preview starts in Downloads with fictional data. Select a file, press Space to preview it or Return to rename it. Double-click a folder to browse it. The sidebar, view controls, search, tabs, split panes and inspector share the same sample library. Reloading restores the initial state. The preview has no access to your Mac’s files or system tools.

Run `node scripts/design.mjs --serve` to preview edits at [localhost](http://127.0.0.1:4178/). Run `node scripts/design.mjs` to export a single offline file at `dist/FileDeck.html`. Both commands use the artwork bundled with FileDeck.

Run the interaction checks in headless Firefox from the repository root with Node.js and npm installed.

```sh
node scripts/design.mjs
npm install --prefix .build/art-tools playwright@1.66.0
.build/art-tools/node_modules/.bin/playwright install firefox
cp scripts/test-design.mjs .build/art-tools/
node .build/art-tools/test-design.mjs
```

## Working with files

- **Browse** in Glass icon, Material Texture, list or column view. Open a tab, split it into panes, then save the arrangement from the Layout menu. Pin or rename tabs from their context menus.
- **Find** by name in the current folder or its descendants, search local UTF-8 text with line excerpts, or use Spotlight to search indexed names across the Mac. Recursive results are capped at 2,000. Content search covers recognized text, JSON and XML files up to 2 MB each.
- **Preview** with Quick Look or the inspector. The Markdown sheet offers basic formatted text beside the source and checks for changes on disk before saving.
- **Organize** loose files by kind from the folder menu or inspector. Review destinations, deselect any rows you want to keep in place and apply the plan. Hidden files, recognized partial downloads, folders and files added or changed in the past two minutes are excluded.
- **Collect** files, folders and web links in a workspace. Use the shelf to drag references between apps. Removing a reference leaves the original in place.
- **Inspect storage** by scanning a folder you choose. Compare sizes, review large files and select duplicate copies individually. Duplicate checks use SHA-256 and recheck the kept file before moving a copy to Trash. The total is logical file size. Hidden items, package contents and known undownloaded iCloud items are excluded.
- **Inspect development tools** with a Git branch indicator, Open in Terminal, a read-only list of TCP listeners and an inventory of common Homebrew, npm, Python, Cargo and Go installation paths. Custom toolchains may be missing.

## Folder artwork

The blue Glass and orange Material Texture layers come from [FreeUI Folders](https://freeui.frommybalcony.com/components/folders/). Use the first two controls in the View picker to switch between them. Hover over a Glass folder to lift the papers behind its frosted cover, or hover over a textured folder to preview up to three names. Reduce Motion disables the movement. The search field uses Liquid Glass on macOS 26 and newer with a solid fallback.

The eight PNG layers ship with the source. To regenerate them, run the following from the repository root with Node.js and npm installed. The rendering tools stay in the build folder.

```sh
mkdir -p .build/folders
curl -fLsS https://freeui.frommybalcony.com/downloads/folders.zip -o .build/folders.zip
unzip -qo .build/folders.zip -d .build/folders
npm install --prefix .build/art-tools playwright@1.66.0
.build/art-tools/node_modules/.bin/playwright install webkit
cp scripts/freeui.mjs .build/art-tools/
node .build/art-tools/freeui.mjs .build/folders
```

The same component is available with `freeui add folders`. Its [MIT notice](FreeUI-LICENSE.txt) is included in the app.

## Folder permissions

FileDeck uses the access macOS grants to the running app. For broad access, choose **FileDeck → Open Full Disk Access Settings…** and add the selected FileDeck app in System Settings. Relaunch if macOS requests it. Keep the app in a consistent location. macOS may require another approval after a locally signed rebuild.

## Keyboard controls

| Shortcut | Action |
| --- | --- |
| ⌘O / ⌘L | Choose a folder / enter a path |
| ⌘T / ⇧⌘W | New tab / close an unpinned tab |
| ⌘D | Toggle side-by-side panes |
| F5 / F6 | Review copying / moving to the next pane |
| ⌘F / ⌘K | Focus search / search this Mac |
| Space / ⌥⌘I | Quick Look / toggle the inspector |
| ⌘N / ⇧⌘N | New file / new folder |
| ⇧⌘R | Rename the selection |
| ⌘X / ⌘C / ⌘V | Cut / copy / review paste |
| ⌘Delete / ⌘Z | Review Trash / undo a file operation |
| ⇧⌘. | Toggle hidden files |

## File safety and current limits

This is an early build. Test bulk changes on a sample folder first. FileDeck proposes numbered names for copy and move conflicts. Same-volume moves use exclusive renames. To transfer across volumes, copy and verify before removing the source. Queued work can be stopped between items. A failed batch can partially succeed.

Undo keeps the last 50 file operation batches in memory for the current run. Recovery depends on the affected files remaining available and the destination being free. Emptying Trash, external edits or quitting can prevent recovery. Keep backups of important data. Markdown saves and changes to workspace membership are separate from file operation undo.

Paths, workspace membership, folder notes, bookmarks and session settings live in local preferences. Moving an item in another app can leave a stale reference. FileDeck has no account or analytics. macOS may ask for permission when you access a protected folder.

## License

[MIT](LICENSE)
