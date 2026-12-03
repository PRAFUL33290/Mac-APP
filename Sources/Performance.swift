import Foundation
import AppKit

struct ProcRow: Identifiable, Sendable {
    let id: Int32        // identifiant du processus (PID)
    let name: String
    let cpu: Double      // % d'un cœur de processeur
    let memoryMB: Double
}

struct SystemSnapshot: Sendable {
    var diskTotal: Int64 = 0
    var diskFree: Int64 = 0
    var memoryFreePercent: Int?
    var swapUsedMB: Double?
    var processes: [ProcRow] = []
}

/// Lit l'état du système avec les outils intégrés à macOS (sysctl, ps).
enum SystemInfo {
    static func snapshot() -> SystemSnapshot {
        var s = SystemSnapshot()
        let home = FileManager.default.homeDirectoryForCurrentUser
        if let v = try? home.resourceValues(forKeys: [.volumeTotalCapacityKey,
                                                      .volumeAvailableCapacityForImportantUsageKey]) {
            s.diskTotal = Int64(v.volumeTotalCapacity ?? 0)
            s.diskFree = v.volumeAvailableCapacityForImportantUsage ?? 0
        }
        let level = run("/usr/sbin/sysctl", ["-n", "kern.memorystatus_level"])
            .trimmingCharacters(in: .whitespacesAndNewlines)
        s.memoryFreePercent = Int(level)
        s.swapUsedMB = parseSwap(run("/usr/sbin/sysctl", ["-n", "vm.swapusage"]))
        s.processes = processes()
        return s
    }

    static func run(_ path: String, _ args: [String]) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = args
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return "" }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }

    /// Exemple d'entrée : "total = 2048.00M  used = 1024.50M  free = 1023.50M  (encrypted)"
    static func parseSwap(_ text: String) -> Double? {
        guard let range = text.range(of: "used = ") else { return nil }
        let token = text[range.upperBound...].prefix { !$0.isWhitespace }
        guard let unit = token.last,
              let value = Double(token.dropLast().replacingOccurrences(of: ",", with: ".")) else { return nil }
        switch unit {
        case "G": return value * 1024
        case "K": return value / 1024
        default: return value
        }
    }

    static func processes() -> [ProcRow] {
        let output = run("/bin/ps", ["-Ac", "-o", "pid=", "-o", "pcpu=", "-o", "rss=", "-o", "comm="])
        return output.split(separator: "\n").compactMap { (line) -> ProcRow? in
            let parts = line.split(separator: " ", maxSplits: 3, omittingEmptySubsequences: true)
            guard parts.count == 4,
                  let pid = Int32(parts[0]),
                  let cpu = Double(parts[1].replacingOccurrences(of: ",", with: ".")),
                  let rssKB = Double(parts[2]) else { return nil }
            return ProcRow(id: pid,
                           name: parts[3].trimmingCharacters(in: .whitespaces),
                           cpu: cpu,
                           memoryMB: rssKB / 1024)
        }
    }
}

@MainActor
final class PerformanceModel: ObservableObject {
    @Published var snapshot = SystemSnapshot()
    @Published var sortByMemory = false
    @Published var loaded = false
    let memoryTotal = ProcessInfo.processInfo.physicalMemory
    private var refreshing = false

    var uptimeDays: Double { ProcessInfo.processInfo.systemUptime / 86_400 }

    var topProcesses: [ProcRow] {
        let sorted = snapshot.processes.sorted {
            sortByMemory ? $0.memoryMB > $1.memoryMB : $0.cpu > $1.cpu
        }
        return Array(sorted.prefix(12))
    }

    func refresh() {
        guard !refreshing else { return }
        refreshing = true
        Task.detached(priority: .utility) {
            let snap = SystemInfo.snapshot()
            await MainActor.run {
                self.snapshot = snap
                self.loaded = true
                self.refreshing = false
            }
        }
    }

    func isRegularApp(_ pid: Int32) -> Bool {
        NSRunningApplication(processIdentifier: pid)?.activationPolicy == .regular
    }

    func quitApp(_ pid: Int32) {
        NSRunningApplication(processIdentifier: pid)?.terminate()
        refresh()
    }
}
