import SwiftUI
import AppKit
import Combine

// Version Catalina (macOS 10.15) : uniquement des éléments SwiftUI « première génération ».
// Les icônes SF Symbols n'existant pas sur Catalina, on utilise des émojis.

// MARK: - Thème et composants

enum Theme {
    static let accentA = Color(red: 0.32, green: 0.42, blue: 1.0)
    static let accentB = Color(red: 0.66, green: 0.30, blue: 0.96)
    static let teal = Color(red: 0.19, green: 0.69, blue: 0.78)
    static let indigo = Color(red: 0.35, green: 0.34, blue: 0.84)

    static var gradient: LinearGradient {
        LinearGradient(gradient: Gradient(colors: [accentA, accentB]),
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static func color(for id: String) -> Color {
        switch id {
        case "caches": return .blue
        case "logs": return teal
        case "dev": return indigo
        case "downloads": return .orange
        case "iosBackups": return .pink
        case "trash": return .red
        default: return .gray
        }
    }

    static func emoji(for id: String) -> String {
        switch id {
        case "caches": return "📦"
        case "logs": return "📄"
        case "dev": return "🛠"
        case "downloads": return "⬇️"
        case "iosBackups": return "📱"
        case "trash": return "🗑"
        default: return "•"
        }
    }

    static let cardBackground = Color(NSColor.controlBackgroundColor)
    static let windowBackground = Color(NSColor.windowBackgroundColor)
}

enum ByteFormat {
    static func string(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

extension View {
    func card(padding: CGFloat = 16, highlighted: Bool = false, tint: Color = Theme.accentA) -> some View {
        self
            .padding(padding)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.cardBackground))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(highlighted ? tint.opacity(0.8) : Color.primary.opacity(0.08),
                              lineWidth: highlighted ? 1.5 : 1))
            .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 3)
    }
}

/// Petite roue d'attente (ProgressView n'existe pas sur Catalina).
struct Spinner: NSViewRepresentable {
    func makeNSView(context: Context) -> NSProgressIndicator {
        let indicator = NSProgressIndicator()
        indicator.style = .spinning
        indicator.controlSize = .small
        indicator.isDisplayedWhenStopped = false
        indicator.startAnimation(nil)
        return indicator
    }

    func updateNSView(_ nsView: NSProgressIndicator, context: Context) {}
}

/// Fond translucide natif de la barre latérale.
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

struct PageHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 30, weight: .bold, design: .rounded))
            Text(subtitle)
                .font(.system(size: 13))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct EmojiTile: View {
    let emoji: String
    let color: Color
    var size: CGFloat = 42

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
            .fill(LinearGradient(gradient: Gradient(colors: [color.opacity(0.55), color]),
                                 startPoint: .top, endPoint: .bottom))
            .frame(width: size, height: size)
            .overlay(Text(emoji).font(.system(size: size * 0.48)))
            .shadow(color: color.opacity(0.35), radius: 4, x: 0, y: 2)
    }
}

struct Badge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(0.15)))
    }
}

struct RingGauge<Center: View>: View {
    let progress: Double
    let colors: [Color]
    var lineWidth: CGFloat = 14
    let center: Center

    init(progress: Double, colors: [Color], lineWidth: CGFloat = 14, @ViewBuilder center: () -> Center) {
        self.progress = progress
        self.colors = colors
        self.lineWidth = lineWidth
        self.center = center()
    }

    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(max(0.002, min(progress, 1))))
                .stroke(LinearGradient(gradient: Gradient(colors: colors),
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.7))
            center
        }
        .padding(lineWidth / 2)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PrimaryLabel(label: configuration.label, isPressed: configuration.isPressed)
    }

    private struct PrimaryLabel: View {
        let label: ButtonStyleConfiguration.Label
        let isPressed: Bool
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            label
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 22)
                .padding(.vertical, 10)
                .background(Capsule().fill(Theme.gradient))
                .shadow(color: Theme.accentB.opacity(isEnabled ? 0.4 : 0), radius: 8, x: 0, y: 4)
                .opacity(isEnabled ? (isPressed ? 0.85 : 1) : 0.4)
                .scaleEffect(isPressed ? 0.97 : 1)
        }
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        SecondaryLabel(label: configuration.label, isPressed: configuration.isPressed)
    }

    private struct SecondaryLabel: View {
        let label: ButtonStyleConfiguration.Label
        let isPressed: Bool
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            label
                .font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(Capsule().fill(Color.primary.opacity(isPressed ? 0.12 : 0.07)))
                .opacity(isEnabled ? 1 : 0.4)
        }
    }
}

/// Coche ronde dessinée (pas d'icônes système sur Catalina).
struct SelectionMark: View {
    let isOn: Bool
    let tint: Color

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(isOn ? tint : Color.secondary.opacity(0.45), lineWidth: 1.5)
                .background(Circle().fill(isOn ? tint : Color.clear))
            if isOn {
                Text("✓").font(.system(size: 13, weight: .bold)).foregroundColor(.white)
            }
        }
        .frame(width: 22, height: 22)
    }
}

struct SmallRoundButton: View {
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(symbol)
                .font(.system(size: 12))
                .frame(width: 26, height: 26)
                .background(Circle().fill(Color.primary.opacity(0.06)))
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Structure principale

enum Page: String, CaseIterable, Identifiable {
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

    var emoji: String {
        switch self {
        case .clean: return "✨"
        case .large: return "📁"
        case .memory: return "🧠"
        case .startup: return "🚀"
        case .performance: return "⚡️"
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
                if page == .clean {
                    CleanView()
                } else if page == .large {
                    LargeFilesView()
                } else if page == .memory {
                    MemoryView()
                } else if page == .startup {
                    StartupView()
                } else {
                    PerformanceView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.windowBackground)
        }
        .edgesIgnoringSafeArea(.all)
        .onAppear { self.performance.refresh() }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Theme.gradient)
                    .frame(width: 34, height: 34)
                    .overlay(Text("✨").font(.system(size: 17)))
                    .shadow(color: Theme.accentB.opacity(0.4), radius: 6, x: 0, y: 3)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Mac Nettoyeur").font(.system(size: 14, weight: .bold, design: .rounded))
                    Text("Entretien du Mac").font(.system(size: 11)).foregroundColor(.secondary)
                }
            }
            .padding(.bottom, 18)

            ForEach(Page.allCases) { p in
                SidebarItem(page: p, selected: self.page == p) {
                    self.page = p
                }
            }

            Spacer()

            diskWidget
        }
        .padding(.horizontal, 14)
        .padding(.top, 52)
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
            Text("💽 Disque")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.secondary)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.1))
                    Capsule().fill(color).frame(width: geo.size.width * CGFloat(used))
                }
            }
            .frame(height: 6)
            Text(s.diskTotal > 0 ? "\(ByteFormat.string(s.diskFree)) libres" : "…")
                .font(.system(size: 11).monospacedDigit())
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
                Text(page.emoji).font(.system(size: 13)).frame(width: 22)
                Text(page.title)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundColor(selected ? .white : .primary)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                Group {
                    if selected {
                        RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.gradient)
                    } else {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.primary.opacity(hovering ? 0.06 : 0))
                    }
                }
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .onHover { self.hovering = $0 }
    }
}

// MARK: - Écran Nettoyage

struct CleanView: View {
    @EnvironmentObject var model: CleanerModel
    @State private var confirm = false

    private var isBusy: Bool { !model.scanning.isEmpty || model.isCleaning }

    private var ratio: Double {
        model.totalFound > 0 ? Double(model.selectedSize) / Double(model.totalFound) : 0
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageHeader(title: "Nettoyage",
                           subtitle: "Libérez de l'espace en supprimant ce qui ne sert plus. Les éléments sans risque sont déjà sélectionnés.")
                hero
                    .alert(isPresented: $confirm) {
                        Alert(title: Text("Nettoyer \(ByteFormat.string(model.selectedSize)) ?"),
                              message: Text("Caches, journaux et fichiers de développement sont supprimés définitivement (ils se recréent seuls). Vos fichiers personnels sont seulement placés dans la Corbeille."),
                              primaryButton: .destructive(Text("Nettoyer")) { self.model.cleanSelected() },
                              secondaryButton: .cancel(Text("Annuler")))
                    }
                Text("CATÉGORIES")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .padding(.top, 6)
                ForEach(model.categories) { category in
                    CategoryRow(category: category)
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        // Pas d'analyse automatique à l'ouverture : sur un vieux disque, ça fait ramer le Mac.
        // L'analyse ne démarre que lorsqu'on clique sur « Analyser ».
        .alert(isPresented: Binding(get: { self.model.lastReport != nil },
                                    set: { if !$0 { self.model.lastReport = nil } })) {
            Alert(title: Text("Nettoyage terminé ✨"),
                  message: Text(model.lastReport ?? ""),
                  dismissButton: .default(Text("OK")))
        }
    }

    private var hero: some View {
        HStack(spacing: 30) {
            RingGauge(progress: ratio, colors: [Theme.accentA, Theme.accentB], lineWidth: 14) {
                VStack(spacing: 2) {
                    if isBusy {
                        Spinner()
                    } else {
                        Text(ByteFormat.string(model.selectedSize))
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                        Text("sélectionnés").font(.system(size: 11)).foregroundColor(.secondary)
                    }
                }
                .padding(20)
            }
            .frame(width: 160, height: 160)

            VStack(alignment: .leading, spacing: 12) {
                Text(statusTitle).font(.system(size: 20, weight: .semibold, design: .rounded))
                Text("Cliquez sur une carte pour l'ajouter ou la retirer du nettoyage. Fermez vos applications avant de nettoyer leurs caches.")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Button(action: { self.confirm = true }) { Text("✨ Nettoyer") }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(isBusy || model.selected.isEmpty || model.results.isEmpty)
                    if model.results.isEmpty {
                        Button(action: { self.model.scanAll() }) { Text("🔍 Analyser") }
                            .buttonStyle(PrimaryButtonStyle())
                            .disabled(isBusy)
                    } else {
                        Button(action: { self.model.scanAll() }) { Text("↻ Analyser à nouveau") }
                            .buttonStyle(SecondaryButtonStyle())
                            .disabled(isBusy)
                    }
                }
                .padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .padding(24)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.cardBackground)
                RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.gradient).opacity(0.08)
            }
        )
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(Theme.accentB.opacity(0.2), lineWidth: 1))
        .shadow(color: Theme.accentB.opacity(0.12), radius: 14, x: 0, y: 6)
    }

    private var statusTitle: String {
        if model.isCleaning { return "Nettoyage en cours…" }
        if !model.scanning.isEmpty { return "Analyse de votre Mac…" }
        if model.results.isEmpty { return "Prêt à analyser votre Mac" }
        return "\(ByteFormat.string(model.totalFound)) peuvent être libérés"
    }
}

struct CategoryRow: View {
    @EnvironmentObject var model: CleanerModel
    let category: CleanCategory

    private var isOn: Bool { model.selected.contains(category.id) }
    private var tint: Color { Theme.color(for: category.id) }

    var body: some View {
        HStack(spacing: 14) {
            EmojiTile(emoji: Theme.emoji(for: category.id), color: tint, size: 44)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(category.title).font(.system(size: 14, weight: .semibold))
                    Badge(text: category.recommended ? "Sans risque" : "À vérifier",
                          color: category.recommended ? .green : .orange)
                }
                Text(category.explanation)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 12)

            sizeView.frame(minWidth: 90, alignment: .trailing)

            SmallRoundButton(symbol: "📂") { self.model.reveal(self.category) }

            SelectionMark(isOn: isOn, tint: tint)
        }
        .card(padding: 14, highlighted: isOn, tint: tint)
        .contentShape(Rectangle())
        .onTapGesture {
            if self.isOn { self.model.selected.remove(self.category.id) } else { self.model.selected.insert(self.category.id) }
        }
    }

    private var sizeView: some View {
        Group {
            if model.scanning.contains(category.id) {
                Spinner()
            } else if model.results[category.id] == nil {
                Text("—").foregroundColor(.secondary)
            } else if model.results[category.id]!.denied && model.results[category.id]!.items.isEmpty {
                Text("Taille inconnue").font(.system(size: 11)).foregroundColor(.secondary)
            } else {
                Text(ByteFormat.string(model.results[category.id]!.size))
                    .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundColor(model.results[category.id]!.size > 0 ? .primary : .secondary)
            }
        }
    }
}

// MARK: - Écran Gros fichiers

struct LargeFilesView: View {
    @EnvironmentObject var model: LargeFilesModel
    @State private var confirm = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    PageHeader(title: "Gros fichiers",
                               subtitle: "Quelques vidéos, images disque ou archives oubliées pèsent souvent plus que tout le reste. Rien n'est supprimé sans votre choix.")
                    controls
                    content
                }
                .padding(.horizontal, 28)
                .padding(.top, 36)
                .padding(.bottom, 20)
            }

            if !model.files.isEmpty {
                Divider()
                HStack {
                    Text("\(model.files.count) fichier(s) trouvé(s)").foregroundColor(.secondary)
                    Spacer()
                    Text("Sélection : \(ByteFormat.string(model.selectedSize))")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                    Button(action: { self.confirm = true }) { Text("🗑 Mettre à la Corbeille") }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(model.selected.isEmpty)
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 14)
                .background(Theme.windowBackground)
            }
        }
        .alert(isPresented: $confirm) {
            Alert(title: Text("Placer \(model.selected.count) fichier(s) dans la Corbeille ?"),
                  message: Text("Vous pourrez encore les récupérer depuis la Corbeille. L'espace est libéré quand vous la videz."),
                  primaryButton: .destructive(Text("Mettre à la Corbeille")) { self.model.trashSelected() },
                  secondaryButton: .cancel(Text("Annuler")))
        }
    }

    private var controls: some View {
        HStack(spacing: 16) {
            EmojiTile(emoji: "🔎", color: .orange, size: 38)
            VStack(alignment: .leading, spacing: 6) {
                Text("Taille minimum").font(.system(size: 12, weight: .semibold)).foregroundColor(.secondary)
                Picker("", selection: $model.minSizeMB) {
                    Text("100 Mo").tag(100)
                    Text("250 Mo").tag(250)
                    Text("500 Mo").tag(500)
                    Text("1 Go").tag(1000)
                    Text("5 Go").tag(5000)
                }
                .labelsHidden()
                .pickerStyle(SegmentedPickerStyle())
                .frame(maxWidth: 380)
            }
            Spacer()
            Button(action: { self.model.scan() }) { Text(model.scanned ? "🔎 Relancer" : "🔎 Rechercher") }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.scanning)
        }
        .card(padding: 16)
    }

    private var content: some View {
        Group {
            if model.scanning {
                EmptyState(emoji: nil, title: "Analyse en cours…",
                           message: "Parcours de votre dossier personnel. Cela peut prendre une minute.")
            } else if !model.scanned {
                EmptyState(emoji: "🔍", title: "Prêt à chercher",
                           message: "Choisissez une taille minimum puis cliquez sur « Rechercher ».")
            } else if model.files.isEmpty {
                EmptyState(emoji: "✅", title: "Rien d'encombrant",
                           message: "Aucun fichier au-dessus de ce seuil. 👍")
            } else {
                VStack(spacing: 10) {
                    ForEach(model.files) { file in
                        LargeFileRow(file: file)
                    }
                }
            }
        }
    }
}

struct EmptyState: View {
    let emoji: String?
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            if emoji != nil {
                Text(emoji!).font(.system(size: 40))
            } else {
                Spinner()
            }
            Text(title).font(.system(size: 16, weight: .semibold, design: .rounded))
            Text(message).foregroundColor(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }
}

struct LargeFileRow: View {
    @EnvironmentObject var model: LargeFilesModel
    let file: ScannedItem

    private var isOn: Bool { model.selected.contains(file.url) }

    var body: some View {
        HStack(spacing: 14) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: file.url.path))
                .resizable()
                .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 3) {
                Text(file.url.lastPathComponent)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(file.url.deletingLastPathComponent().path
                        .replacingOccurrences(of: DiskScanner.home.path, with: "~"))
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 12)

            Text(ByteFormat.string(file.size))
                .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())

            SmallRoundButton(symbol: "🔍") {
                NSWorkspace.shared.activateFileViewerSelecting([self.file.url])
            }

            SelectionMark(isOn: isOn, tint: .orange)
        }
        .card(padding: 12, highlighted: isOn, tint: .orange)
        .contentShape(Rectangle())
        .onTapGesture {
            if self.isOn { self.model.selected.remove(self.file.url) } else { self.model.selected.insert(self.file.url) }
        }
    }
}

// MARK: - Écran Performance

struct PerformanceView: View {
    @EnvironmentObject var model: PerformanceModel
    private let timer = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageHeader(title: "Performance",
                           subtitle: "Un Mac lent vient presque toujours d'un disque trop plein, d'une mémoire saturée ou d'une app trop gourmande. Mise à jour toutes les 5 secondes.")
                HStack(alignment: .top, spacing: 16) {
                    diskCard
                    memoryCard
                }
                uptimeCard
                RestartCard()
                ChromeCard()
                processCard
                tipsCard
            }
            .padding(.horizontal, 28)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        .onAppear { self.model.refresh() }
        .onReceive(timer) { _ in self.model.refresh() }
    }

    private func statusColor(_ level: Int) -> Color {
        level >= 2 ? .red : (level == 1 ? .orange : .green)
    }

    private var diskCard: some View {
        let s = model.snapshot
        let freeRatio = s.diskTotal > 0 ? Double(s.diskFree) / Double(s.diskTotal) : 1
        let level = freeRatio < 0.10 ? 2 : (freeRatio < 0.20 ? 1 : 0)
        let color = statusColor(level)
        return VStack(spacing: 14) {
            HStack {
                EmojiTile(emoji: "💽", color: .blue, size: 32)
                Text("Espace disque").font(.headline)
                Spacer()
                Badge(text: ["Bon", "Juste", "Critique"][level], color: color)
            }
            RingGauge(progress: 1 - freeRatio, colors: [color.opacity(0.6), color], lineWidth: 12) {
                VStack(spacing: 2) {
                    Text(ByteFormat.string(s.diskFree))
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text("libres").font(.system(size: 11)).foregroundColor(.secondary)
                }
                .padding(14)
            }
            .frame(width: 130, height: 130)
            Text(level == 2
                 ? "macOS manque de place pour travailler. Libérez de l'espace en priorité."
                 : level == 1
                    ? "Un peu juste : visez au moins 20 % d'espace libre."
                    : "Très bien, le disque ne ralentit pas votre Mac.")
                .font(.system(size: 13))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text("sur \(ByteFormat.string(s.diskTotal))").font(.system(size: 11)).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .card(padding: 18)
    }

    private var memoryCard: some View {
        let s = model.snapshot
        let free = s.memoryFreePercent ?? 100
        let swapGB = (s.swapUsedMB ?? 0) / 1024
        let level = free < 15 ? 2 : (free < 30 ? 1 : 0)
        let color = statusColor(level)
        let totalGB = Int((Double(model.memoryTotal) / 1_073_741_824).rounded())
        return VStack(spacing: 14) {
            HStack {
                EmojiTile(emoji: "🧠", color: .purple, size: 32)
                Text("Mémoire vive").font(.headline)
                Spacer()
                Badge(text: ["Bon", "Chargée", "Saturée"][level], color: color)
            }
            RingGauge(progress: Double(100 - free) / 100, colors: [color.opacity(0.6), color], lineWidth: 12) {
                VStack(spacing: 2) {
                    Text(s.memoryFreePercent.map { "\($0) %" } ?? "—")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                    Text("disponible").font(.system(size: 11)).foregroundColor(.secondary)
                }
                .padding(14)
            }
            .frame(width: 130, height: 130)
            Text(swapGB > 2
                 ? String(format: "%.1f Go de « swap » : la RAM déborde sur le disque, plus lent. Fermez des apps et des onglets.", swapGB)
                 : "La mémoire est bien gérée.")
                .font(.system(size: 13))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text("\(totalGB) Go installés").font(.system(size: 11)).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .card(padding: 18)
    }

    private var uptimeCard: some View {
        let days = model.uptimeDays
        let tooLong = days > 7
        return HStack(spacing: 14) {
            EmojiTile(emoji: "🔌", color: tooLong ? .orange : .green, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(days < 1 ? "Redémarré il y a moins d'un jour" : "Redémarré il y a \(Int(days)) jour(s)")
                    .font(.system(size: 14, weight: .semibold))
                Text(tooLong
                     ? "Pensez à redémarrer : cela vide la mémoire et arrête les processus bloqués. C'est le geste le plus efficace contre la lenteur."
                     : "Parfait, un redémarrage récent garde le Mac en forme.")
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .card(padding: 16)
    }

    private var processCard: some View {
        let top = model.topProcesses
        let maxMemory = max(top.map { $0.memoryMB }.max() ?? 1, 1)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                EmojiTile(emoji: "📊", color: .pink, size: 32)
                Text("Ce qui consomme le plus").font(.headline)
                Spacer()
                Picker("", selection: $model.sortByMemory) {
                    Text("Processeur").tag(false)
                    Text("Mémoire").tag(true)
                }
                .labelsHidden()
                .pickerStyle(SegmentedPickerStyle())
                .frame(width: 220)
            }

            if !model.loaded {
                HStack { Spacer(); Spinner(); Spacer() }
            } else {
                VStack(spacing: 2) {
                    ForEach(top) { p in
                        ProcessRow(process: p,
                                   fraction: self.model.sortByMemory ? p.memoryMB / maxMemory : min(p.cpu / 100, 1),
                                   canQuit: self.model.isRegularApp(p.id)) {
                            self.model.quitApp(p.id)
                        }
                    }
                }
            }
            Text("100 % de processeur = un cœur entièrement occupé. « Quitter » ferme l'app proprement, comme ⌘Q.")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
        .card(padding: 18)
    }

    private var tipsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                EmojiTile(emoji: "💡", color: .yellow, size: 32)
                Text("Conseils").font(.headline)
            }
            TipRow(emoji: "🚀", text: "Les apps lancées au démarrage ralentissent l'ouverture de session. Réglez-les dans Préférences Système → Utilisateurs et groupes → Ouverture.")
            TipRow(emoji: "🌐", text: "Les navigateurs avec des dizaines d'onglets sont la première cause de manque de mémoire.")
            TipRow(emoji: "⬆️", text: "Installez les dernières mises à jour de sécurité de Catalina : elles corrigent aussi des problèmes de performance.")
            HStack(spacing: 10) {
                Button(action: {
                    NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Library/PreferencePanes/Accounts.prefPane"))
                }) { Text("Apps au démarrage") }
                .buttonStyle(SecondaryButtonStyle())
                Button(action: {
                    NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"))
                }) { Text("Moniteur d'activité") }
                .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.top, 4)
        }
        .card(padding: 18)
    }
}

struct TipRow: View {
    let emoji: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(emoji).frame(width: 20)
            Text(text).font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct ProcessRow: View {
    let process: ProcRow
    let fraction: Double
    let canQuit: Bool
    let onQuit: () -> Void
    @State private var hovering = false

    private var barColor: Color {
        fraction > 0.8 ? .red : (fraction > 0.5 ? .orange : Theme.accentA)
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(process.name)
                .font(.system(size: 13))
                .lineLimit(1)
                .frame(width: 190, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.07))
                    Capsule().fill(self.barColor).frame(width: max(4, geo.size.width * CGFloat(self.fraction)))
                }
            }
            .frame(height: 6)
            Text(String(format: "%.0f %%", process.cpu))
                .font(.system(size: 12).monospacedDigit())
                .frame(width: 50, alignment: .trailing)
            Text(String(format: "%.0f Mo", process.memoryMB))
                .font(.system(size: 12).monospacedDigit())
                .foregroundColor(.secondary)
                .frame(width: 70, alignment: .trailing)
            Group {
                if canQuit {
                    Button(action: onQuit) { Text("Quitter") }
                        .buttonStyle(SecondaryButtonStyle())
                } else {
                    Color.clear
                }
            }
            .frame(width: 90, height: 30)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(hovering ? 0.05 : 0)))
        .onHover { self.hovering = $0 }
    }
}
