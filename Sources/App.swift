import SwiftUI

// Point d'entrée de l'application.
// Les trois "modèles" (cerveaux de chaque écran) sont créés une seule fois ici
// pour que leurs résultats soient conservés quand on change d'onglet.
@main
struct MacNettoyeurApp: App {
    @StateObject private var cleaner = CleanerModel()
    @StateObject private var largeFiles = LargeFilesModel()
    @StateObject private var performance = PerformanceModel()

    var body: some Scene {
        WindowGroup("Mac Nettoyeur") {
            ContentView()
                .environmentObject(cleaner)
                .environmentObject(largeFiles)
                .environmentObject(performance)
                .frame(minWidth: 860, minHeight: 580)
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
    @State private var page: Page = .clean

    var body: some View {
        HStack(spacing: 0) {
            // Menu de gauche : de simples boutons, toujours visibles.
            VStack(alignment: .leading, spacing: 4) {
                Label("Mac Nettoyeur", systemImage: "sparkles")
                    .font(.title3.bold())
                    .padding(.bottom, 14)
                ForEach(Page.allCases) { p in
                    Button {
                        page = p
                    } label: {
                        Label(p.title, systemImage: p.icon)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(page == p ? Color.accentColor.opacity(0.25) : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 8))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(16)
            .frame(width: 210)
            .frame(maxHeight: .infinity)
            .background(Color(nsColor: .underPageBackgroundColor))

            Divider()

            // Zone principale : l'écran choisi.
            Group {
                switch page {
                case .clean: CleanView()
                case .large: LargeFilesView()
                case .performance: PerformanceView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .windowBackgroundColor))
        }
    }
}

enum ByteFormat {
    static func string(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
