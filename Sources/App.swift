import SwiftUI
import AppKit

// Point d'entrée de l'application.
// Les trois "modèles" (cerveaux de chaque écran) sont créés une seule fois ici
// pour que leurs résultats soient conservés quand on change d'onglet.
@main
struct MacNettoyeurApp: App {
    @StateObject private var cleaner = CleanerModel()
    @StateObject private var largeFiles = LargeFilesModel()
    @StateObject private var performance = PerformanceModel()
    @StateObject private var memory = MemoryModel()
    @StateObject private var restart = RestartModel()
    @StateObject private var chrome = ChromeModel()
    @StateObject private var startup = StartupModel()

    var body: some Scene {
        WindowGroup("Mac Nettoyeur") {
            ContentView()
                .environmentObject(cleaner)
                .environmentObject(largeFiles)
                .environmentObject(performance)
                .environmentObject(memory)
                .environmentObject(restart)
                .environmentObject(chrome)
                .environmentObject(startup)
                .frame(minWidth: 900, minHeight: 620)
                // Mac Nettoyeur ne se rouvre pas non plus tout seul après un redémarrage.
                .onAppear { NSApplication.shared.disableRelaunchOnLogin() }
        }
        .windowStyle(.hiddenTitleBar)
    }
}

enum Page: String, CaseIterable, Identifiable, Hashable {
    case clean, large, memory, startup, performance

    var id: String { rawValue }

    var title: String {
        switch self {
        case .clean: return "Nettoyage"
        case .large: return "Gros fichiers"
        case .memory: return "Mémoire vive"
        case .startup: return "Démarrage"
        case .performance: return "Performance"
        }
    }

    var icon: String {
        switch self {
        case .clean: return "sparkles"
        case .large: return "doc.on.doc.fill"
        case .memory: return "memorychip"
        case .startup: return "power"
        case .performance: return "speedometer"
        }
    }

    var color: Color {
        switch self {
        case .clean: return Theme.accentA
        case .large: return .orange
        case .memory: return .purple
        case .startup: return .pink
        case .performance: return .green
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var performance: PerformanceModel
    // Onglet d'ouverture (option « -startPage memory », utile pour les captures de contrôle).
    @State private var page: Page = Page(rawValue: UserDefaults.standard.string(forKey: "startPage") ?? "") ?? .clean

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            Group {
                switch page {
                case .clean: CleanView()
                case .large: LargeFilesView()
                case .memory: MemoryView()
                case .startup: StartupView()
                case .performance: PerformanceView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .ignoresSafeArea()
        .onAppear { performance.refresh() }
    }

    // Menu de gauche, avec l'effet translucide des barres latérales de macOS.
    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Theme.gradient)
                    .frame(width: 34, height: 34)
                    .overlay(Image(systemName: "sparkles")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white))
                    .shadow(color: Theme.accentB.opacity(0.4), radius: 6, y: 3)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Mac Nettoyeur").font(.system(size: 14, weight: .bold, design: .rounded))
                    Text("Entretien du Mac").font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.bottom, 18)

            ForEach(Page.allCases) { p in
                SidebarItem(page: p, selected: page == p) {
                    withAnimation(.easeOut(duration: 0.15)) { page = p }
                }
            }

            Spacer()

            diskWidget
        }
        .padding(.horizontal, 14)
        .padding(.top, 52)       // laisse la place aux boutons rouge/orange/vert de la fenêtre
        .padding(.bottom, 16)
        .frame(width: 220)
        .frame(maxHeight: .infinity)
        .background(VisualEffectBackground())
    }

    private var diskWidget: some View {
        let s = performance.snapshot
        let used = s.diskTotal > 0 ? 1 - Double(s.diskFree) / Double(s.diskTotal) : 0
        let color: Color = used > 0.9 ? .red : (used > 0.8 ? .orange : .green)
        return VStack(alignment: .leading, spacing: 6) {
            Label("Disque", systemImage: "internaldrive.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.1))
                    Capsule().fill(color).frame(width: geo.size.width * used)
                }
            }
            .frame(height: 6)
            Text(s.diskTotal > 0 ? "\(ByteFormat.string(s.diskFree)) libres" : "…")
                .font(.caption.monospacedDigit())
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.05)))
    }
}

struct SidebarItem: View {
    let page: Page
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: page.icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(selected ? Color.white : page.color)
                    .frame(width: 22)
                Text(page.title)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Color.white : Color.primary)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? AnyShapeStyle(Theme.gradient)
                                   : AnyShapeStyle(Color.primary.opacity(hovering ? 0.06 : 0)))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// Fond translucide natif de macOS (comme la barre latérale du Finder).
struct VisualEffectBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .sidebar
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

enum ByteFormat {
    static func string(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
