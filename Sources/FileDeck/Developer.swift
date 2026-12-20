import SwiftUI

struct PackageFolder: Identifiable {
    let tool: String
    let id: URL
}

enum Developer {
    static func packages(home: URL = .homeDirectory) -> [PackageFolder] {
        let fm = FileManager.default
        var found: [PackageFolder] = []
        func list(_ tool: String, _ root: URL) {
            let urls = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
            for url in urls {
                if tool == "npm" && url.title.hasPrefix("@") { list("npm scope", url); continue }
                if tool == "Python" && url.pathExtension != "dist-info" { continue }
                found.append(PackageFolder(tool: tool, id: url))
            }
        }
        for prefix in ["/opt/homebrew", "/usr/local"] {
            list("Homebrew", URL(fileURLWithPath: prefix + "/Cellar"))
            list("Casks", URL(fileURLWithPath: prefix + "/Caskroom"))
            list("npm", URL(fileURLWithPath: prefix + "/lib/node_modules"))
        }
        list("Cargo", home.appendingPathComponent(".cargo/bin"))
        list("Go", home.appendingPathComponent("go/bin"))
        let python = home.appendingPathComponent("Library/Python")
        for version in (try? fm.contentsOfDirectory(at: python, includingPropertiesForKeys: nil)) ?? [] {
            list("Python", version.appendingPathComponent("lib/python/site-packages"))
        }
        return found.sorted { $0.id.title.localizedStandardCompare($1.id.title) == .orderedAscending }
    }

    static func listeners() throws -> [String] {
        let output = try command("/usr/sbin/lsof", ["-nP", "-iTCP", "-sTCP:LISTEN", "-Fpcn"])
        var pid = "", name = ""
        return output.components(separatedBy: .newlines).compactMap { line in
            let value = String(line.dropFirst())
            switch line.first {
            case "p": pid = value; return nil
            case "c": name = value; return nil
            case "n": return "\(name)  ·  PID \(pid)  ·  \(value)"
            default: return nil
            }
        }
    }
}

struct DeveloperView: View {
    let deck: Deck
    @State private var packages: [PackageFolder] = []
    @State private var servers: [String] = []
    @State private var problem: String?
    @State private var query = ""
    @State private var revision = 0
    @State private var loading = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Developer").font(.title.bold())
                Spacer()
                if loading { ProgressView().controlSize(.small) }
                Button("Refresh") { revision += 1 }
            }
            Text("Local TCP listeners and software found in common installation folders.").foregroundStyle(.secondary)
            TextField("Filter processes and packages", text: $query).textFieldStyle(.roundedBorder)
            List {
                Section("Listening on this Mac") {
                    if let problem { Text(problem).foregroundStyle(.secondary) }
                    ForEach(Array(servers.enumerated()), id: \.offset) { _, server in
                        if query.isEmpty || server.localizedStandardContains(query) {
                            Text(server).monospacedDigit().textSelection(.enabled)
                        }
                    }
                }
                Section("Installed tools and packages") {
                    ForEach(packages.filter { query.isEmpty || $0.id.title.localizedStandardContains(query) || $0.tool.localizedStandardContains(query) }) { package in
                        HStack {
                            Text(package.tool).foregroundStyle(.secondary).frame(width: 96, alignment: .leading)
                            Text(package.id.title).lineLimit(1)
                            Spacer()
                            Button("Reveal") { deck.show(package.id.deletingLastPathComponent()) }.help(package.id.path)
                        }
                    }
                }
            }
        }
        .padding(22)
        .task(id: revision) {
            loading = true
            let result = await Task.detached(priority: .utility) {
                (Developer.packages(), try? Developer.listeners())
            }.value
            guard !Task.isCancelled else { return }
            packages = result.0
            servers = result.1 ?? []
            problem = result.1 == nil ? "No visible listeners or lsof unavailable." : nil
            loading = false
        }
    }
}
