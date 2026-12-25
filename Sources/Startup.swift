import Foundation
import AppKit

// Partagé par la version récente et la version Catalina :
// uniquement des outils disponibles depuis macOS 10.15.

/// Programme d'une autre marque qu'Apple, lancé par macOS avant l'ouverture de session.
struct StartupService: Identifiable {
    let label: String         // nom technique, ex. « com.google.keystone.daemon »
    let program: String?      // fichier lancé
    let programMissing: Bool  // le fichier n'existe plus : reste d'une app supprimée
    let enabled: Bool         // lancé au prochain démarrage ?
    var id: String { label }
}

enum DiskKind { case ssd, hardDrive, fusion, unknown }
enum DiskHealth { case good, failing, unknown }

struct StartupReport {
    var diskKind = DiskKind.unknown
    var diskHealth = DiskHealth.unknown
    var services: [StartupService] = []
    var kernelExtensions: [String] = []
    var externalVolumes: [String] = []
}

/// Cherche ce qui peut allonger la barre de chargement blanche. Lecture seule, sans mot de passe.
enum StartupInfo {
    static let daemonsFolder = "/Library/LaunchDaemons"
    static let extensionsFolder = "/Library/Extensions"

    static func report() -> StartupReport {
        var r = StartupReport()
        (r.diskKind, r.diskHealth) = startupDisk()
        r.services = services()
        r.kernelExtensions = kernelExtensions()
        r.externalVolumes = externalVolumes()
        return r
    }

    // MARK: Disque

    private static func diskutilInfo(_ disk: String) -> [String: Any] {
        let output = SystemInfo.run("/usr/sbin/diskutil", ["info", "-plist", disk])
        let plist = try? PropertyListSerialization.propertyList(from: Data(output.utf8), options: [], format: nil)
        return plist as? [String: Any] ?? [:]
    }

    private static func startupDisk() -> (DiskKind, DiskHealth) {
        let root = diskutilInfo("/")
        // Avec APFS, « / » est un volume virtuel : on remonte aux disques physiques (deux pour un Fusion Drive).
        let stores = (root["APFSPhysicalStores"] as? [[String: Any]] ?? [])
            .compactMap { $0["APFSPhysicalStore"] as? String }
        let disks = stores.isEmpty ? [root] : stores.map { diskutilInfo($0) }

        let solid = disks.compactMap { $0["SolidState"] as? Bool }
        let kind: DiskKind
        if solid.isEmpty {
            kind = .unknown
        } else if solid.contains(true) && solid.contains(false) {
            kind = .fusion
        } else {
            kind = solid[0] ? .ssd : .hardDrive
        }

        let smart = disks.compactMap { $0["SMARTStatus"] as? String }
        let health: DiskHealth
        if smart.contains(where: { $0.lowercased().contains("fail") }) {
            health = .failing
        } else if smart.count == disks.count && smart.allSatisfy({ $0 == "Verified" }) {
            health = .good
        } else {
            health = .unknown
        }
        return (kind, health)
    }

    // MARK: Programmes lancés avant l'ouverture de session

    static func services() -> [StartupService] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: daemonsFolder)) ?? []
        let overrides = parseDisabled(SystemInfo.run("/bin/launchctl", ["print-disabled", "system"]))
        var found: [String: StartupService] = [:]
        for name in names where name.hasSuffix(".plist") {
            guard let data = FileManager.default.contents(atPath: daemonsFolder + "/" + name),
                  let object = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
                  let plist = object as? [String: Any],
                  let label = plist["Label"] as? String,
                  isSafe(label), !label.hasPrefix("com.apple.") else { continue }
            let program = plist["Program"] as? String ?? (plist["ProgramArguments"] as? [String])?.first
            let disabled = overrides[label] ?? (plist["Disabled"] as? Bool ?? false)
            found[label] = StartupService(label: label,
                                          program: program,
                                          programMissing: program.map(isMissing) ?? false,
                                          enabled: !disabled)
        }
        return found.values.sorted { $0.label.lowercased() < $1.label.lowercased() }
    }

    /// Le nom est placé dans une commande administrateur : on refuse tout caractère inhabituel.
    static func isSafe(_ label: String) -> Bool {
        label.range(of: "^[A-Za-z0-9][A-Za-z0-9._-]*$", options: .regularExpression) != nil
    }

    /// Lignes attendues : `"nom" => true` (Catalina) ou `"nom" => disabled` (versions récentes).
    static func parseDisabled(_ text: String) -> [String: Bool] {
        var result: [String: Bool] = [:]
        for line in text.split(separator: "\n") {
            guard let arrow = line.range(of: "=>") else { continue }
            let label = line[..<arrow.lowerBound].trimmingCharacters(in: CharacterSet(charactersIn: " \t\""))
            let value = line[arrow.upperBound...].trimmingCharacters(in: .whitespaces)
            switch value {
            case "true", "disabled": result[label] = true
            case "false", "enabled": result[label] = false
            default: break
            }
        }
        return result
    }

    /// Vrai seulement si on est sûr que le fichier a disparu (et pas simplement illisible pour nous).
    private static func isMissing(_ path: String) -> Bool {
        let fm = FileManager.default
        guard path.hasPrefix("/"), !fm.fileExists(atPath: path) else { return false }
        var parent = (path as NSString).deletingLastPathComponent
        while parent != "/" && !fm.fileExists(atPath: parent) {
            parent = (parent as NSString).deletingLastPathComponent
        }
        return fm.isReadableFile(atPath: parent) && fm.isExecutableFile(atPath: parent)
    }

    /// Change l'état des programmes choisis, avec un seul mot de passe. Aucun fichier n'est supprimé.
    static func apply(disable: [String], enable: [String]) {
        let commands = disable.filter(isSafe).map { "/bin/launchctl disable system/\($0)" }
            + enable.filter(isSafe).map { "/bin/launchctl enable system/\($0)" }
        guard !commands.isEmpty else { return }
        _ = SystemInfo.run("/usr/bin/osascript", ["-e",
            "do shell script \"\(commands.joined(separator: "; "))\" with administrator privileges with prompt \"Mac Nettoyeur veut modifier les programmes lancés au démarrage.\""])
    }

    // MARK: Extensions système et disques branchés

    private static func kernelExtensions() -> [String] {
        // Pilotes livrés par macOS lui-même dans ce dossier.
        let fromApple = ["ACS6x", "ArcMSR", "ATTO", "CalDigitHDProDrv", "HighPoint", "PromiseSTEX", "SoftRAID"]
        let names = (try? FileManager.default.contentsOfDirectory(atPath: extensionsFolder)) ?? []
        return names
            .filter { name in name.hasSuffix(".kext") && !fromApple.contains { name.hasPrefix($0) } }
            .map { String($0.dropLast(5)) }
            .sorted()
    }

    private static func externalVolumes() -> [String] {
        let keys: [URLResourceKey] = [.volumeNameKey, .volumeIsInternalKey, .volumeIsLocalKey, .volumeIsReadOnlyKey]
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys,
                                                         options: [.skipHiddenVolumes]) ?? []
        return urls.compactMap { url in
            guard url.path.hasPrefix("/Volumes/"),
                  let v = try? url.resourceValues(forKeys: Set(keys)),
                  v.volumeIsInternal == false, v.volumeIsLocal == true,
                  v.volumeIsReadOnly == false else { return nil }   // ignore les images disque (.dmg)
            return v.volumeName ?? url.lastPathComponent
        }
    }
}

final class StartupModel: ObservableObject {
    @Published private(set) var report = StartupReport()
    @Published private(set) var loaded = false
    @Published private(set) var busy = false
    /// Programmes dont l'utilisateur a changé la coche, pas encore appliqués.
    @Published private(set) var changed: Set<String> = []
    @Published var message: String?

    var toDisable: [String] { report.services.filter { $0.enabled && changed.contains($0.label) }.map { $0.label } }
    var toEnable: [String] { report.services.filter { !$0.enabled && changed.contains($0.label) }.map { $0.label } }

    func willStart(_ service: StartupService) -> Bool {
        service.enabled != changed.contains(service.label)
    }

    func toggle(_ service: StartupService) {
        guard !busy else { return }
        if changed.contains(service.label) { changed.remove(service.label) } else { changed.insert(service.label) }
    }

    func refresh() {
        guard !busy else { return }
        busy = true
        DispatchQueue.global(qos: .utility).async {
            let report = StartupInfo.report()
            DispatchQueue.main.async {
                self.report = report
                self.changed.formIntersection(report.services.map { $0.label })
                self.loaded = true
                self.busy = false
            }
        }
    }

    func applyChanges() {
        guard !busy, !changed.isEmpty else { return }
        busy = true
        let disable = toDisable, enable = toEnable
        DispatchQueue.global(qos: .userInitiated).async {
            StartupInfo.apply(disable: disable, enable: enable)
            // On relit l'état réel plutôt que de supposer que la commande a marché.
            let services = StartupInfo.services()
            let state = Dictionary(uniqueKeysWithValues: services.map { ($0.label, $0.enabled) })
            let failed = disable.filter { state[$0] != false } + enable.filter { state[$0] != true }
            DispatchQueue.main.async {
                self.report.services = services
                self.changed = Set(failed).intersection(services.map { $0.label })
                self.busy = false
                self.message = failed.isEmpty
                    ? "C'est enregistré. L'effet se verra au prochain redémarrage.\n\nSi quelque chose ne marche plus, recochez le programme ici puis cliquez sur « Appliquer »."
                    : "Rien n'a changé pour : \(failed.joined(separator: ", ")).\n\nLe mot de passe administrateur n'a pas été saisi, ou macOS a refusé."
            }
        }
    }
}
