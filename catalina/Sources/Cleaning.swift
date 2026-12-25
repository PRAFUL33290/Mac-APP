import Foundation
import AppKit

// MARK: - Ce qu'on sait nettoyer

enum CleanMethod {
    case delete        // suppression définitive (fichiers que macOS recrée tout seul)
    case moveToTrash   // déplacement vers la Corbeille (fichiers personnels : récupérables)
    case emptyTrash    // vider la Corbeille
}

struct CleanCategory: Identifiable {
    let id: String
    let title: String
    let explanation: String
    let icon: String
    let recommended: Bool          // coché par défaut = sans risque
    let method: CleanMethod
    let roots: [String]            // dossiers, relatifs au dossier personnel (~)
    var olderThanDays: Int? = nil  // ne garder que les éléments plus vieux que N jours
    var excluded: Set<String> = [] // noms à ne jamais toucher

    static let all: [CleanCategory] = [
        CleanCategory(
            id: "caches",
            title: "Caches des applications",
            explanation: "Fichiers temporaires que les apps (navigateurs, Spotify, Slack…) gardent pour aller plus vite. Ils grossissent sans limite ; macOS et les apps les recréent si besoin. Astuce : fermez vos apps avant de nettoyer.",
            icon: "shippingbox",
            recommended: true,
            method: .delete,
            roots: ["Library/Caches"],
            // Caches liés à iCloud / au compte Apple : on n'y touche pas pour éviter une resynchronisation.
            excluded: ["CloudKit", "com.apple.bird", "com.apple.cloudd", "com.apple.akd",
                       "FamilyCircle", "com.apple.ap.adprivacyd", "com.apple.homed"]
        ),
        CleanCategory(
            id: "logs",
            title: "Journaux (logs)",
            explanation: "Historiques techniques écrits par les apps, utiles seulement pour déboguer. Sans risque à supprimer.",
            icon: "doc.text.magnifyingglass",
            recommended: true,
            method: .delete,
            roots: ["Library/Logs"]
        ),
        CleanCategory(
            id: "dev",
            title: "Fichiers de développement",
            explanation: "Données de compilation Xcode, simulateurs, caches npm/Gradle. Souvent plusieurs dizaines de Go chez les développeurs ; tout se régénère automatiquement.",
            icon: "hammer",
            recommended: true,
            method: .delete,
            roots: ["Library/Developer/Xcode/DerivedData",
                    "Library/Developer/Xcode/iOS DeviceSupport",
                    "Library/Developer/CoreSimulator/Caches",
                    ".npm/_cacache",
                    ".gradle/caches"]
        ),
        CleanCategory(
            id: "downloads",
            title: "Téléchargements de plus de 60 jours",
            explanation: "Installeurs (.dmg, .pkg), PDF et archives oubliés. Ce sont VOS fichiers : ils sont mis dans la Corbeille, vérifiez avant de la vider.",
            icon: "arrow.down.circle",
            recommended: false,
            method: .moveToTrash,
            roots: ["Downloads"],
            olderThanDays: 60
        ),
        CleanCategory(
            id: "iosBackups",
            title: "Anciennes sauvegardes iPhone / iPad",
            explanation: "Copies complètes de vos appareils (souvent 10 à 100 Go). Ne supprimez que si vous utilisez la sauvegarde iCloud. Elles vont dans la Corbeille.",
            icon: "iphone",
            recommended: false,
            method: .moveToTrash,
            roots: ["Library/Application Support/MobileSync/Backup"]
        ),
        CleanCategory(
            id: "trash",
            title: "Corbeille",
            explanation: "Les fichiers de la Corbeille occupent toujours de l'espace tant qu'elle n'est pas vidée.",
            icon: "trash",
            recommended: true,
            method: .emptyTrash,
            roots: [".Trash"]
        ),
    ]
}

struct ScannedItem: Identifiable, Hashable {
    let url: URL
    let size: Int64
    var id: URL { url }
}

struct CleanSummary {
    var freed: Int64 = 0
    var failures = 0
    var movedToBin: Int64 = 0
    var finderNeeded = false
}

struct ScanResult {
    var items: [ScannedItem] = []
    var size: Int64 = 0
    var denied = false   // macOS a refusé l'accès (voir « Accès complet au disque »)
}

// MARK: - Analyse et suppression (travail sur le disque, hors interface)

enum DiskScanner {
    static let home = FileManager.default.homeDirectoryForCurrentUser

    static func url(_ relative: String) -> URL {
        home.appendingPathComponent(relative, isDirectory: true)
    }

    /// Taille réellement occupée sur le disque par un fichier ou un dossier.
    static func allocatedSize(of url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey,
                                         .totalFileAllocatedSizeKey, .fileAllocatedSizeKey]
        guard let values = try? url.resourceValues(forKeys: keys) else { return 0 }
        if values.isSymbolicLink == true { return 0 }
        if values.isDirectory != true {
            return Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0)
        }
        guard let enumerator = FileManager.default.enumerator(
            at: url, includingPropertiesForKeys: Array(keys), options: [],
            errorHandler: { _, _ in true }) else { return 0 }
        var total: Int64 = 0
        for case let file as URL in enumerator {
            guard let v = try? file.resourceValues(forKeys: keys), v.isRegularFile == true else { continue }
            total += Int64(v.totalFileAllocatedSize ?? v.fileAllocatedSize ?? 0)
        }
        return total
    }

    static func scan(_ category: CleanCategory) -> ScanResult {
        var result = ScanResult()
        let fm = FileManager.default
        let cutoff = category.olderThanDays.map { Date().addingTimeInterval(-Double($0) * 86_400) }
        let dateKeys: Set<URLResourceKey> = [.addedToDirectoryDateKey, .contentModificationDateKey]

        for root in category.roots {
            let rootURL = url(root)
            guard fm.fileExists(atPath: rootURL.path) else { continue }
            let children: [URL]
            do {
                children = try fm.contentsOfDirectory(at: rootURL,
                                                      includingPropertiesForKeys: Array(dateKeys),
                                                      options: [])
            } catch {
                result.denied = true
                continue
            }
            for child in children {
                let name = child.lastPathComponent
                if name == ".DS_Store" || name == ".localized" || category.excluded.contains(name) { continue }
                if let cutoff = cutoff {
                    let v = try? child.resourceValues(forKeys: dateKeys)
                    let date = v?.addedToDirectoryDate ?? v?.contentModificationDate ?? Date()
                    if date > cutoff { continue }
                }
                let size = allocatedSize(of: child)
                result.items.append(ScannedItem(url: child, size: size))
                result.size += size
            }
        }
        return result
    }

    static func clean(_ category: CleanCategory, items: [ScannedItem]) -> (freed: Int64, failures: Int) {
        let fm = FileManager.default
        var freed: Int64 = 0
        var failures = 0
        for item in items {
            do {
                switch category.method {
                case .delete, .emptyTrash:
                    try fm.removeItem(at: item.url)
                case .moveToTrash:
                    try fm.trashItem(at: item.url, resultingItemURL: nil)
                }
                freed += item.size
            } catch {
                // Certains fichiers sont protégés par macOS : on compte ce qui a quand même été supprimé.
                failures += 1
                if category.method != .moveToTrash {
                    freed += max(0, item.size - allocatedSize(of: item.url))
                }
            }
        }
        return (freed, failures)
    }

    /// Cherche les gros fichiers dans le dossier personnel (hors ~/Library et fichiers cachés).
    static func findLargeFiles(minSize: Int64) -> [ScannedItem] {
        let keys: [URLResourceKey] = [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey]
        let libraryPath = home.appendingPathComponent("Library").standardizedFileURL.path
        guard let enumerator = FileManager.default.enumerator(
            at: home, includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants],
            errorHandler: { _, _ in true }) else { return [] }

        var found: [ScannedItem] = []
        for case let file as URL in enumerator {
            if file.standardizedFileURL.path == libraryPath {
                enumerator.skipDescendants()
                continue
            }
            guard let v = try? file.resourceValues(forKeys: Set(keys)), v.isRegularFile == true else { continue }
            let size = Int64(v.totalFileAllocatedSize ?? v.fileAllocatedSize ?? 0)
            if size >= minSize { found.append(ScannedItem(url: file, size: size)) }
        }
        return Array(found.sorted { $0.size > $1.size }.prefix(300))
    }
}

// MARK: - Modèle de l'écran « Nettoyage »

final class CleanerModel: ObservableObject {
    @Published var results: [String: ScanResult] = [:]
    @Published var selected: Set<String>
    @Published var scanning: Set<String> = []
    @Published var isCleaning = false
    @Published var lastReport: String?

    let categories = CleanCategory.all

    init() {
        selected = Set(CleanCategory.all.filter(\.recommended).map(\.id))
    }

    var selectedSize: Int64 {
        categories
            .filter { selected.contains($0.id) }
            .reduce(0) { $0 + (results[$1.id]?.size ?? 0) }
    }

    var totalFound: Int64 {
        results.values.reduce(0) { $0 + $1.size }
    }

    /// File d'attente « une seule chose à la fois » : les catégories sont analysées
    /// l'une après l'autre, pour ne pas saturer le disque d'un vieux Mac.
    private let scanQueue = DispatchQueue(label: "local.macnettoyeur.scan", qos: .utility)

    func scanAll() {
        for category in categories { scan(category) }
    }

    func scan(_ category: CleanCategory) {
        guard !scanning.contains(category.id) else { return }
        scanning.insert(category.id)
        scanQueue.async {
            let result = DiskScanner.scan(category)
            DispatchQueue.main.async {
                self.results[category.id] = result
                self.scanning.remove(category.id)
            }
        }
    }

    func cleanSelected() {
        let toClean = categories.filter { selected.contains($0.id) }
        let snapshot = results
        isCleaning = true

        DispatchQueue.global(qos: .userInitiated).async {
            // 1. Le travail sur le disque se fait en arrière-plan et renvoie un résumé.
            let summary: CleanSummary = { () -> CleanSummary in
                var total = CleanSummary()
                for category in toClean {
                    guard let result = snapshot[category.id] else { continue }
                    let outcome = DiskScanner.clean(category, items: result.items)
                    if category.method == .moveToTrash {
                        total.movedToBin += outcome.freed
                    } else {
                        total.freed += outcome.freed
                        total.failures += outcome.failures
                    }
                    if category.method == .emptyTrash && (outcome.failures > 0 || result.denied) {
                        total.finderNeeded = true
                    }
                }
                return total
            }()

            // 2. De retour sur le fil principal, on met à jour l'affichage.
            DispatchQueue.main.async {
            var lines = ["Espace libéré : \(ByteFormat.string(summary.freed))."]
            if summary.finderNeeded && summary.movedToBin > 0 {
                // Sécurité : on ne vide pas la Corbeille juste après y avoir mis vos fichiers.
                lines.append("La Corbeille n'a pas été vidée, pour vous laisser vérifier les fichiers qui viennent d'y être placés.")
            } else if summary.finderNeeded {
                lines.append(self.emptyTrashWithFinder()
                             ? "La Corbeille a été vidée via le Finder."
                             : "Impossible de vider la Corbeille automatiquement (autorisez l'app à contrôler le Finder).")
            }
            if summary.movedToBin > 0 {
                lines.append("\(ByteFormat.string(summary.movedToBin)) de fichiers personnels ont été placés dans la Corbeille : vérifiez-la, puis videz-la pour récupérer cet espace.")
            }
            if summary.failures > 0 {
                lines.append("\(summary.failures) élément(s) protégé(s) par macOS ont été ignorés (c'est normal).")
            }
            self.lastReport = lines.joined(separator: "\n\n")
            self.isCleaning = false
            self.scanAll()
            }
        }
    }

    /// Demande au Finder de vider la Corbeille (utile si macOS refuse l'accès direct).
    func emptyTrashWithFinder() -> Bool {
        var error: NSDictionary?
        NSAppleScript(source: "tell application \"Finder\" to empty trash")?.executeAndReturnError(&error)
        return error == nil
    }

    func reveal(_ category: CleanCategory) {
        let fm = FileManager.default
        if let root = category.roots.map(DiskScanner.url).first(where: { fm.fileExists(atPath: $0.path) }) {
            NSWorkspace.shared.open(root)
        }
    }
}

// MARK: - Modèle de l'écran « Gros fichiers »

final class LargeFilesModel: ObservableObject {
    @Published var files: [ScannedItem] = []
    @Published var selected: Set<URL> = []
    @Published var scanning = false
    @Published var scanned = false
    @Published var minSizeMB = 500

    var selectedSize: Int64 {
        files.filter { selected.contains($0.url) }.reduce(0) { $0 + $1.size }
    }

    func scan() {
        scanning = true
        let minSize = Int64(minSizeMB) * 1_000_000
        DispatchQueue.global(qos: .userInitiated).async {
            let found = DiskScanner.findLargeFiles(minSize: minSize)
            DispatchQueue.main.async {
                self.files = found
                self.selected = []
                self.scanning = false
                self.scanned = true
            }
        }
    }

    func trashSelected() {
        var moved: Set<URL> = []
        for url in selected {
            if (try? FileManager.default.trashItem(at: url, resultingItemURL: nil)) != nil {
                moved.insert(url)
            }
        }
        files.removeAll { moved.contains($0.url) }
        selected.subtract(moved)
    }
}
