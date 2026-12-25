import SwiftUI

// Point d'entrée de l'application.
// Les "modèles" (cerveaux de chaque écran) sont créés une seule fois ici
// pour que leurs résultats soient conservés quand on change d'onglet.
@main
struct MacNettoyeurApp: App {
    @StateObject private var cleaner = CleanerModel()
    @StateObject private var largeFiles = LargeFilesModel()
    @StateObject private var performance = PerformanceModel()
    @StateObject private var restart = RestartModel()

    var body: some Scene {
        WindowGroup("Mac Nettoyeur") {
            ContentView()
                .environmentObject(cleaner)
                .environmentObject(largeFiles)
                .environmentObject(performance)
                .environmentObject(restart)
                .frame(minWidth: 860, minHeight: 580)
                // Mac Nettoyeur ne se rouvre pas non plus tout seul après un redémarrage.
                .onAppear { NSApplication.shared.disableRelaunchOnLogin() }
        }
    }
}

enum Page: String, CaseIterable, Identifiable, Hashable {
    case clean, large, performance

    var id: String { rawValue }

    var title: String {
        switch self {
        case .clean: return "Nettoyage"
        case .large: return "Gros fichiers"
        case .performance: return "Performance"
        }
    }

    var icon: String {
        switch self {
        case .clean: return "sparkles"
        case .large: return "doc.richtext"
        case .performance: return "speedometer"
        }
    }
}

struct ContentView: View {
    @State private var page: Page? = .clean

    var body: some View {
        NavigationSplitView {
            List(Page.allCases, selection: $page) { p in
                Label(p.title, systemImage: p.icon).tag(p)
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            switch page ?? .clean {
            case .clean: CleanView()
            case .large: LargeFilesView()
            case .performance: PerformanceView()
            }
        }
    }
}

enum ByteFormat {
    static func string(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
