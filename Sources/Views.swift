import SwiftUI
import AppKit
import Combine

// MARK: - Thème et composants réutilisables

enum Theme {
    static let accentA = Color(red: 0.32, green: 0.42, blue: 1.0)
    static let accentB = Color(red: 0.66, green: 0.30, blue: 0.96)
    static var gradient: LinearGradient {
        LinearGradient(colors: [accentA, accentB], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// Une couleur par catégorie, pour les reconnaître d'un coup d'œil.
    static func color(for id: String) -> Color {
        switch id {
        case "caches": return .blue
        case "logs": return .teal
        case "dev": return .indigo
        case "downloads": return .orange
        case "iosBackups": return .pink
        case "trash": return .red
        default: return .gray
        }
    }
}

extension View {
    /// Style « carte » : fond, coins arrondis, fine bordure et ombre légère.
    func card(padding: CGFloat = 16, highlighted: Bool = false, tint: Color = .accentColor) -> some View {
        self
            .padding(padding)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(highlighted ? tint.opacity(0.8) : Color.primary.opacity(0.08),
                              lineWidth: highlighted ? 1.5 : 1))
            .shadow(color: Color.black.opacity(0.06), radius: 8, y: 3)
    }
}

struct PageHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 30, weight: .bold, design: .rounded))
            Text(subtitle)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct IconTile: View {
    let systemName: String
    let color: Color
    var size: CGFloat = 42

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
            .fill(LinearGradient(colors: [color.opacity(0.7), color], startPoint: .top, endPoint: .bottom))
            .frame(width: size, height: size)
            .overlay(Image(systemName: systemName)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(.white))
            .shadow(color: color.opacity(0.35), radius: 4, y: 2)
    }
}

struct Badge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(color.opacity(0.15), in: Capsule())
    }
}

/// Anneau de progression (comme les anneaux d'activité de l'Apple Watch).
struct RingGauge<Center: View>: View {
    let progress: Double
    let colors: [Color]
    var lineWidth: CGFloat = 14
    @ViewBuilder let center: Center

    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.002, min(progress, 1)))
                .stroke(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.7), value: progress)
            center
        }
        .padding(lineWidth / 2)
    }
}

/// Bouton principal en dégradé.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PrimaryButtonLabel(configuration: configuration)
    }

    private struct PrimaryButtonLabel: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 22)
                .padding(.vertical, 10)
                .background(Capsule().fill(Theme.gradient))
                .shadow(color: Theme.accentB.opacity(isEnabled ? 0.4 : 0), radius: 8, y: 4)
                .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.4)
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
                .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
        }
    }
}

/// Bouton secondaire discret.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        SecondaryButtonLabel(configuration: configuration)
    }

    private struct SecondaryButtonLabel: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(Capsule().fill(Color.primary.opacity(configuration.isPressed ? 0.12 : 0.07)))
                .opacity(isEnabled ? 1 : 0.4)
        }
    }
}

/// Coche ronde, colorée quand l'élément est sélectionné.
struct SelectionMark: View {
    let isOn: Bool
    let tint: Color

    var body: some View {
        Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
            .font(.system(size: 22))
            .foregroundStyle(isOn ? tint : Color.secondary.opacity(0.45))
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
                Text("CATÉGORIES")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.top, 6)
                ForEach(model.categories) { category in
                    CategoryRow(category: category)
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        .onAppear { if model.results.isEmpty { model.scanAll() } }
        .confirmationDialog(Text("Nettoyer \(ByteFormat.string(model.selectedSize)) ?"),
                            isPresented: $confirm) {
            Button("Nettoyer", role: .destructive) { model.cleanSelected() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Caches, journaux et fichiers de développement sont supprimés définitivement (ils se recréent seuls). Vos fichiers personnels sont seulement placés dans la Corbeille.")
        }
        .alert("Nettoyage terminé ✨",
               isPresented: Binding(get: { model.lastReport != nil },
                                    set: { if !$0 { model.lastReport = nil } })) {
            Button("OK") {}
        } message: {
            Text(model.lastReport ?? "")
        }
    }

    private var hero: some View {
        HStack(spacing: 30) {
            RingGauge(progress: ratio, colors: [Theme.accentA, Theme.accentB], lineWidth: 14) {
                VStack(spacing: 2) {
                    if isBusy {
                        ProgressView().controlSize(.small)
                    } else {
                        Text(ByteFormat.string(model.selectedSize))
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                        Text("sélectionnés")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(20)
            }
            .frame(width: 160, height: 160)

            VStack(alignment: .leading, spacing: 12) {
                Text(statusTitle)
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                Text("Cliquez sur une carte pour l'ajouter ou la retirer du nettoyage. Fermez vos applications avant de nettoyer leurs caches.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Button { confirm = true } label: {
                        Label("Nettoyer", systemImage: "sparkles")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(isBusy || model.selected.isEmpty || model.results.isEmpty)

                    Button { model.scanAll() } label: {
                        Label("Analyser à nouveau", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(isBusy)
                }
                .padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .padding(24)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Theme.gradient.opacity(0.08))
            }
        )
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(Theme.accentB.opacity(0.2), lineWidth: 1))
        .shadow(color: Theme.accentB.opacity(0.12), radius: 14, y: 6)
    }

    private var statusTitle: String {
        if model.isCleaning { return "Nettoyage en cours…" }
        if !model.scanning.isEmpty { return "Analyse de votre Mac…" }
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
            IconTile(systemName: category.icon, color: tint, size: 44)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(category.title).font(.system(size: 14, weight: .semibold))
                    Badge(text: category.recommended ? "Sans risque" : "À vérifier",
                          color: category.recommended ? .green : .orange)
                }
                Text(category.explanation)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 12)

            sizeView.frame(minWidth: 90, alignment: .trailing)

            Button { model.reveal(category) } label: {
                Image(systemName: "folder")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .padding(6)
                    .background(Circle().fill(Color.primary.opacity(0.06)))
            }
            .buttonStyle(.plain)
            .help("Ouvrir le dossier dans le Finder")

            SelectionMark(isOn: isOn, tint: tint)
        }
        .card(padding: 14, highlighted: isOn, tint: tint)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeOut(duration: 0.15)) {
                if isOn { model.selected.remove(category.id) } else { model.selected.insert(category.id) }
            }
        }
    }

    @ViewBuilder private var sizeView: some View {
        if model.scanning.contains(category.id) {
            ProgressView().controlSize(.small)
        } else if let result = model.results[category.id] {
            if result.denied && result.items.isEmpty {
                Text("Taille inconnue")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .help("macOS bloque la lecture. Donnez l'« Accès complet au disque » à l'app dans Réglages Système → Confidentialité et sécurité.")
            } else {
                Text(ByteFormat.string(result.size))
                    .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(result.size > 0 ? Color.primary : Color.secondary)
            }
        } else {
            Text("—").foregroundStyle(.secondary)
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
                    Text("\(model.files.count) fichier(s) trouvé(s)").foregroundStyle(.secondary)
                    Spacer()
                    Text("Sélection : \(ByteFormat.string(model.selectedSize))")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                    Button { confirm = true } label: {
                        Label("Mettre à la Corbeille", systemImage: "trash")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(model.selected.isEmpty)
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 14)
                .background(.bar)
            }
        }
        .confirmationDialog(Text("Placer \(model.selected.count) fichier(s) dans la Corbeille ?"),
                            isPresented: $confirm) {
            Button("Mettre à la Corbeille", role: .destructive) { model.trashSelected() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Vous pourrez encore les récupérer depuis la Corbeille. L'espace est libéré quand vous la videz.")
        }
    }

    private var controls: some View {
        HStack(spacing: 16) {
            IconTile(systemName: "magnifyingglass", color: .orange, size: 38)
            VStack(alignment: .leading, spacing: 6) {
                Text("Taille minimum").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                Picker("", selection: $model.minSizeMB) {
                    Text("100 Mo").tag(100)
                    Text("250 Mo").tag(250)
                    Text("500 Mo").tag(500)
                    Text("1 Go").tag(1000)
                    Text("5 Go").tag(5000)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(maxWidth: 380)
            }
            Spacer()
            Button { model.scan() } label: {
                Label(model.scanned ? "Relancer" : "Rechercher", systemImage: "sparkle.magnifyingglass")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(model.scanning)
        }
        .card(padding: 16)
    }

    @ViewBuilder private var content: some View {
        if model.scanning {
            EmptyState(icon: nil,
                       title: "Analyse en cours…",
                       message: "Parcours de votre dossier personnel. Cela peut prendre une minute.")
        } else if !model.scanned {
            EmptyState(icon: "doc.text.magnifyingglass",
                       title: "Prêt à chercher",
                       message: "Choisissez une taille minimum puis cliquez sur « Rechercher ».")
        } else if model.files.isEmpty {
            EmptyState(icon: "checkmark.seal.fill",
                       title: "Rien d'encombrant",
                       message: "Aucun fichier au-dessus de ce seuil. 👍")
        } else {
            LazyVStack(spacing: 10) {
                ForEach(model.files) { file in
                    LargeFileRow(file: file)
                }
            }
        }
    }
}

struct EmptyState: View {
    let icon: String?
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            if let icon = icon {
                Image(systemName: icon)
                    .font(.system(size: 42))
                    .foregroundStyle(Theme.gradient)
            } else {
                ProgressView()
            }
            Text(title).font(.system(size: 16, weight: .semibold, design: .rounded))
            Text(message).foregroundStyle(.secondary).multilineTextAlignment(.center)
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
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 12)

            Text(ByteFormat.string(file.size))
                .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())

            Button {
                NSWorkspace.shared.activateFileViewerSelecting([file.url])
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(6)
                    .background(Circle().fill(Color.primary.opacity(0.06)))
            }
            .buttonStyle(.plain)
            .help("Afficher dans le Finder")

            SelectionMark(isOn: isOn, tint: .orange)
        }
        .card(padding: 12, highlighted: isOn, tint: .orange)
        .contentShape(Rectangle())
        .onTapGesture {
            if isOn { model.selected.remove(file.url) } else { model.selected.insert(file.url) }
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
        .onAppear { model.refresh() }
        .onReceive(timer) { _ in model.refresh() }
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
                IconTile(systemName: "internaldrive.fill", color: .blue, size: 32)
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
                    Text("libres").font(.caption).foregroundStyle(.secondary)
                }
                .padding(14)
            }
            .frame(width: 130, height: 130)
            Text(level == 2
                 ? "macOS manque de place pour travailler. Libérez de l'espace en priorité."
                 : level == 1
                    ? "Un peu juste : visez au moins 20 % d'espace libre."
                    : "Très bien, le disque ne ralentit pas votre Mac.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text("sur \(ByteFormat.string(s.diskTotal))").font(.caption).foregroundStyle(.tertiary)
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
                IconTile(systemName: "memorychip.fill", color: .purple, size: 32)
                Text("Mémoire vive").font(.headline)
                Spacer()
                Badge(text: ["Bon", "Chargée", "Saturée"][level], color: color)
            }
            RingGauge(progress: Double(100 - free) / 100, colors: [color.opacity(0.6), color], lineWidth: 12) {
                VStack(spacing: 2) {
                    Text(s.memoryFreePercent.map { "\($0) %" } ?? "—")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                    Text("disponible").font(.caption).foregroundStyle(.secondary)
                }
                .padding(14)
            }
            .frame(width: 130, height: 130)
            Text(swapGB > 2
                 ? String(format: "%.1f Go de « swap » : la RAM déborde sur le disque, plus lent. Fermez des apps et des onglets.", swapGB)
                 : "La mémoire est bien gérée.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text("\(totalGB) Go installés").font(.caption).foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
        .card(padding: 18)
    }

    private var uptimeCard: some View {
        let days = model.uptimeDays
        let tooLong = days > 7
        return HStack(spacing: 14) {
            IconTile(systemName: "power", color: tooLong ? .orange : .green, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(days < 1 ? "Redémarré il y a moins d'un jour" : "Redémarré il y a \(Int(days)) jour(s)")
                    .font(.system(size: 14, weight: .semibold))
                Text(tooLong
                     ? "Pensez à redémarrer : cela vide la mémoire et arrête les processus bloqués. C'est le geste le plus efficace contre la lenteur."
                     : "Parfait, un redémarrage récent garde le Mac en forme.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .card(padding: 16)
    }

    private var processCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                IconTile(systemName: "chart.bar.fill", color: .pink, size: 32)
                Text("Ce qui consomme le plus").font(.headline)
                Spacer()
                Picker("", selection: $model.sortByMemory) {
                    Text("Processeur").tag(false)
                    Text("Mémoire").tag(true)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 220)
            }

            if !model.loaded {
                ProgressView().frame(maxWidth: .infinity)
            } else {
                let maxMemory = max(model.topProcesses.map(\.memoryMB).max() ?? 1, 1)
                VStack(spacing: 2) {
                    ForEach(model.topProcesses) { p in
                        ProcessRow(process: p,
                                   fraction: model.sortByMemory ? p.memoryMB / maxMemory : min(p.cpu / 100, 1),
                                   canQuit: model.isRegularApp(p.id)) {
                            model.quitApp(p.id)
                        }
                    }
                }
            }
            Text("100 % de processeur = un cœur entièrement occupé. « Quitter » ferme l'app proprement, comme ⌘Q.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .card(padding: 18)
    }

    private var tipsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                IconTile(systemName: "lightbulb.fill", color: .yellow, size: 32)
                Text("Conseils").font(.headline)
            }
            TipRow(icon: "power.circle", text: "Les apps lancées au démarrage ralentissent l'ouverture de session et occupent la mémoire en permanence.")
            TipRow(icon: "safari", text: "Les navigateurs avec des dizaines d'onglets sont la première cause de manque de mémoire.")
            TipRow(icon: "arrow.down.circle", text: "Installez les mises à jour de macOS : elles corrigent souvent des problèmes de performance.")
            HStack(spacing: 10) {
                Button {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    Label("Apps au démarrage", systemImage: "list.bullet.rectangle")
                }
                .buttonStyle(SecondaryButtonStyle())
                Button {
                    NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"))
                } label: {
                    Label("Moniteur d'activité", systemImage: "waveform.path.ecg")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.top, 4)
        }
        .card(padding: 18)
    }
}

struct TipRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(Theme.gradient)
                .frame(width: 20)
            Text(text)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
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
                    Capsule().fill(barColor).frame(width: max(4, geo.size.width * fraction))
                }
            }
            .frame(height: 6)
            Text(String(format: "%.0f %%", process.cpu))
                .font(.system(size: 12).monospacedDigit())
                .frame(width: 50, alignment: .trailing)
            Text(String(format: "%.0f Mo", process.memoryMB))
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 70, alignment: .trailing)
            Group {
                if canQuit {
                    Button("Quitter", action: onQuit)
                        .buttonStyle(SecondaryButtonStyle())
                        .controlSize(.small)
                } else {
                    Color.clear
                }
            }
            .frame(width: 90, height: 30)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(hovering ? 0.05 : 0)))
        .onHover { hovering = $0 }
    }
}
