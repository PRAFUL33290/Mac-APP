import Foundation
import AppKit

// Partagé par la version récente et la version Catalina :
// uniquement des outils disponibles depuis macOS 10.15.

/// Répartition de la mémoire vive, en octets (comme dans le Moniteur d'activité).
struct MemoryBreakdown {
    var app: Double = 0         // utilisée par les applications
    var wired: Double = 0       // réservée par le système, impossible à libérer
    var compressed: Double = 0  // compressée par macOS pour gagner de la place
    var cached: Double = 0      // copies de fichiers récents, libérées automatiquement si besoin
    var free: Double = 0        // libre immédiatement
}

struct AppMemory: Identifiable {
    let id: Int32        // identifiant du processus (PID)
    let name: String
    let bytes: Double    // mémoire de l'app + de tous ses sous-processus
    let icon: NSImage?
}

enum MemoryInfo {
    static func format(_ bytes: Double) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(max(0, bytes)), countStyle: .memory)
    }

    /// Lit la commande `vm_stat` de macOS et la traduit en catégories compréhensibles.
    static func breakdown() -> MemoryBreakdown {
        let output = SystemInfo.run("/usr/bin/vm_stat", [])
        var pageSize = 4096.0
        if let range = output.range(of: "page size of ") {
            let digits = output[range.upperBound...].prefix { $0.isNumber }
            pageSize = Double(digits) ?? 4096
        }
        var bytes: [String: Double] = [:]
        for line in output.split(separator: "\n") {
            let parts = line.split(separator: ":", maxSplits: 1)
            guard parts.count == 2 else { continue }
            let key = parts[0].trimmingCharacters(in: .whitespaces)
            let value = parts[1].trimmingCharacters(in: CharacterSet(charactersIn: " ."))
            if let pages = Double(value) { bytes[key] = pages * pageSize }
        }
        func get(_ key: String) -> Double { bytes[key] ?? 0 }

        var b = MemoryBreakdown()
        b.free = get("Pages free") + get("Pages speculative")
        b.wired = get("Pages wired down")
        b.compressed = get("Pages occupied by compressor")
        b.cached = get("File-backed pages") + get("Pages purgeable")
        b.app = max(0, get("Pages active") + get("Pages inactive")
                        - get("File-backed pages") - get("Pages purgeable"))
        return b
    }

    /// Mémoire de chaque processus + celle de tous ses « enfants »
    /// (ex. : Chrome lance un processus par onglet).
    static func memoryTree() -> [Int32: Double] {
        let output = SystemInfo.run("/bin/ps", ["-A", "-o", "pid=", "-o", "ppid=", "-o", "rss="])
        var own: [Int32: Double] = [:]
        var children: [Int32: [Int32]] = [:]
        for line in output.split(separator: "\n") {
            let parts = line.split(separator: " ", omittingEmptySubsequences: true)
            guard parts.count == 3,
                  let pid = Int32(parts[0]), let ppid = Int32(parts[1]),
                  let rssKB = Double(parts[2]) else { continue }
            own[pid] = rssKB * 1024
            children[ppid, default: []].append(pid)
        }
        var totals: [Int32: Double] = [:]
        func total(_ pid: Int32, depth: Int) -> Double {
            if let cached = totals[pid] { return cached }
            var sum = own[pid] ?? 0
            if depth < 20 {
                for child in children[pid] ?? [] where child != pid {
                    sum += total(child, depth: depth + 1)
                }
            }
            totals[pid] = sum
            return sum
        }
        for pid in own.keys { _ = total(pid, depth: 0) }
        return totals
    }

    /// Applications visibles (celles du Dock), triées de la plus gourmande à la moins gourmande.
    static func apps(memory: [Int32: Double]) -> [AppMemory] {
        let me = ProcessInfo.processInfo.processIdentifier
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular
                && $0.processIdentifier != me
                && $0.bundleIdentifier != "com.apple.finder" }
            .map { AppMemory(id: $0.processIdentifier,
                             name: $0.localizedName ?? "App",
                             bytes: memory[$0.processIdentifier] ?? 0,
                             icon: $0.icon) }
            .sorted { $0.bytes > $1.bytes }
    }
}

final class MemoryModel: ObservableObject {
    @Published var breakdown = MemoryBreakdown()
    @Published var apps: [AppMemory] = []
    @Published var selected: Set<Int32> = []
    @Published var busy = false
    @Published var loaded = false
    @Published var message: String?

    let total = Double(ProcessInfo.processInfo.physicalMemory)
    private var refreshing = false

    var used: Double { breakdown.app + breakdown.wired + breakdown.compressed }

    var selectedBytes: Double {
        apps.filter { selected.contains($0.id) }.reduce(0) { $0 + $1.bytes }
    }

    func refresh() {
        guard !refreshing else { return }
        refreshing = true
        DispatchQueue.global(qos: .utility).async {
            let newBreakdown = MemoryInfo.breakdown()
            let tree = MemoryInfo.memoryTree()
            DispatchQueue.main.async {
                self.breakdown = newBreakdown
                self.apps = MemoryInfo.apps(memory: tree)
                let stillRunning = Set(self.apps.map { $0.id })
                self.selected = self.selected.intersection(stillRunning)
                self.loaded = true
                self.refreshing = false
            }
        }
    }

    func toggle(_ id: Int32) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }

    /// Ferme proprement les apps choisies (comme ⌘Q : elles proposent d'enregistrer).
    func quitSelected() {
        let targets = apps.filter { selected.contains($0.id) }
        let estimate = targets.reduce(0) { $0 + $1.bytes }
        for app in targets {
            NSRunningApplication(processIdentifier: app.id)?.terminate()
        }
        selected = []
        message = "\(targets.count) app(s) fermée(s) : environ \(MemoryInfo.format(estimate)) de mémoire libérée.\n\nSi une app avait un document non enregistré, elle vous demande quoi faire et reste ouverte en attendant."
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.refresh() }
    }

    /// Lance l'outil officiel `purge` de macOS (demande le mot de passe administrateur).
    func purge() {
        busy = true
        let freeBefore = breakdown.free
        DispatchQueue.global(qos: .userInitiated).async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            process.arguments = ["-e",
                "do shell script \"/usr/sbin/purge\" with administrator privileges with prompt \"Mac Nettoyeur veut libérer la mémoire inactive.\""]
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            var succeeded = false
            do {
                try process.run()
                process.waitUntilExit()
                succeeded = process.terminationStatus == 0
            } catch {
                succeeded = false
            }
            Thread.sleep(forTimeInterval: 1)
            let after = MemoryInfo.breakdown()
            let ok = succeeded
            DispatchQueue.main.async {
                self.busy = false
                self.breakdown = after
                if ok {
                    let gained = max(0, after.free - freeBefore)
                    self.message = "Mémoire inactive libérée : environ \(MemoryInfo.format(gained)) de plus sont disponibles.\n\nC'est normal si ce chiffre redescend dans les minutes qui suivent : macOS réutilise la mémoire libre pour accélérer votre Mac."
                } else {
                    self.message = "Opération annulée : le mot de passe administrateur n'a pas été saisi."
                }
                self.refresh()
            }
        }
    }
}
