import SwiftUI
import AppKit
import Combine

// MARK: - Écran Nettoyage

struct CleanView: View {
    @EnvironmentObject var model: CleanerModel
    @State private var confirm = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Nettoyage").font(.largeTitle.bold())
                    Text("Cochez ce que vous voulez nettoyer. Les éléments en vert sont sans risque ; ceux marqués « À vérifier » concernent vos fichiers et partent dans la Corbeille.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button {
                    model.scanAll()
                } label: {
                    Label("Analyser", systemImage: "arrow.clockwise")
                }
                .disabled(!model.scanning.isEmpty || model.isCleaning)
            }
            .padding(20)

            Divider()

            List {
                ForEach(model.categories) { category in
                    CategoryRow(category: category)
                }
            }

            Divider()

            HStack {
                if !model.scanning.isEmpty {
                    ProgressView().controlSize(.small)
                    Text("Analyse en cours…").foregroundStyle(.secondary)
                } else if model.isCleaning {
                    ProgressView().controlSize(.small)
                    Text("Nettoyage en cours…").foregroundStyle(.secondary)
                } else {
                    Text("Trouvé : \(ByteFormat.string(model.totalFound))").foregroundStyle(.secondary)
                }
                Spacer()
                Text("Sélection : \(ByteFormat.string(model.selectedSize))").font(.headline)
                Button("Nettoyer") { confirm = true }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(model.isCleaning || model.selected.isEmpty || !model.scanning.isEmpty || model.results.isEmpty)
            }
            .padding(16)
        }
        .onAppear { if model.results.isEmpty { model.scanAll() } }
        .confirmationDialog(Text("Nettoyer \(ByteFormat.string(model.selectedSize)) ?"),
                            isPresented: $confirm) {
            Button("Nettoyer", role: .destructive) { model.cleanSelected() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Caches, journaux et fichiers de développement sont supprimés définitivement (ils se recréent seuls). Vos fichiers personnels sont seulement placés dans la Corbeille.")
        }
        .alert("Nettoyage terminé",
               isPresented: Binding(get: { model.lastReport != nil },
                                    set: { if !$0 { model.lastReport = nil } })) {
            Button("OK") {}
        } message: {
            Text(model.lastReport ?? "")
        }
    }
}

struct CategoryRow: View {
    @EnvironmentObject var model: CleanerModel
    let category: CleanCategory

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Toggle("", isOn: Binding(
                get: { model.selected.contains(category.id) },
                set: { isOn in
                    if isOn { model.selected.insert(category.id) } else { model.selected.remove(category.id) }
                }))
                .labelsHidden()
                .toggleStyle(.checkbox)

            Image(systemName: category.icon)
                .font(.title2)
                .foregroundStyle(category.recommended ? Color.green : Color.orange)
                .frame(width: 30)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(category.title).font(.headline)
                    if !category.recommended {
                        Text("À vérifier")
                            .font(.caption.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.orange.opacity(0.2), in: Capsule())
                    }
                }
                Text(category.explanation)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 16)

            VStack(alignment: .trailing, spacing: 6) {
                sizeView
                Button("Afficher") { model.reveal(category) }
                    .buttonStyle(.link)
                    .font(.caption)
            }
            .frame(minWidth: 110, alignment: .trailing)
        }
        .padding(.vertical, 8)
    }

    @ViewBuilder private var sizeView: some View {
        if model.scanning.contains(category.id) {
            ProgressView().controlSize(.small)
        } else if let result = model.results[category.id] {
            if result.denied && result.items.isEmpty {
                Text("Taille inconnue")
                    .foregroundStyle(.secondary)
                    .help("macOS bloque la lecture. Donnez l'« Accès complet au disque » à l'app (voir le README).")
            } else {
                Text(ByteFormat.string(result.size))
                    .font(.title3.monospacedDigit().bold())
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
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Gros fichiers").font(.largeTitle.bold())
                    Text("Souvent, quelques vidéos, images disque ou archives oubliées pèsent plus que tout le reste. Rien n'est supprimé sans votre choix : les fichiers cochés vont dans la Corbeille.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Picker("Taille minimum", selection: $model.minSizeMB) {
                    Text("100 Mo").tag(100)
                    Text("250 Mo").tag(250)
                    Text("500 Mo").tag(500)
                    Text("1 Go").tag(1000)
                    Text("5 Go").tag(5000)
                }
                .frame(width: 220)
                Button {
                    model.scan()
                } label: {
                    Label("Rechercher", systemImage: "magnifyingglass")
                }
                .disabled(model.scanning)
            }
            .padding(20)

            Divider()

            if model.scanning {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Parcours de votre dossier personnel… (peut prendre une minute)")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if !model.scanned {
                Text("Cliquez sur « Rechercher » pour lancer l'analyse.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if model.files.isEmpty {
                Text("Aucun fichier au-dessus de ce seuil. 👍")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(model.files) { file in
                    LargeFileRow(file: file)
                }
            }

            Divider()

            HStack {
                Text("\(model.files.count) fichier(s)").foregroundStyle(.secondary)
                Spacer()
                Text("Sélection : \(ByteFormat.string(model.selectedSize))").font(.headline)
                Button("Mettre à la Corbeille") { confirm = true }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(model.selected.isEmpty)
            }
            .padding(16)
        }
        .confirmationDialog(Text("Placer \(model.selected.count) fichier(s) dans la Corbeille ?"),
                            isPresented: $confirm) {
            Button("Mettre à la Corbeille", role: .destructive) { model.trashSelected() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Vous pourrez encore les récupérer depuis la Corbeille. L'espace est libéré quand vous la videz.")
        }
    }
}

struct LargeFileRow: View {
    @EnvironmentObject var model: LargeFilesModel
    let file: ScannedItem

    var body: some View {
        HStack(spacing: 12) {
            Toggle("", isOn: Binding(
                get: { model.selected.contains(file.url) },
                set: { isOn in
                    if isOn { model.selected.insert(file.url) } else { model.selected.remove(file.url) }
                }))
                .labelsHidden()
                .toggleStyle(.checkbox)

            Image(nsImage: NSWorkspace.shared.icon(forFile: file.url.path))
                .resizable()
                .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(file.url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                Text(file.url.deletingLastPathComponent().path
                        .replacingOccurrences(of: DiskScanner.home.path, with: "~"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            Text(ByteFormat.string(file.size)).font(.body.monospacedDigit().bold())

            Button {
                NSWorkspace.shared.activateFileViewerSelecting([file.url])
            } label: {
                Image(systemName: "magnifyingglass")
            }
            .buttonStyle(.borderless)
            .help("Afficher dans le Finder")
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Écran Performance

struct Card<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon).font(.headline)
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
    }
}

struct PerformanceView: View {
    @EnvironmentObject var model: PerformanceModel
    @EnvironmentObject var restart: RestartModel
    @State private var confirmRestart = false
    private let timer = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Performance").font(.largeTitle.bold())
                Text("Un Mac lent vient presque toujours de l'une de ces trois causes : disque presque plein, mémoire saturée, ou une app qui consomme trop. Cet écran se met à jour toutes les 5 secondes.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(alignment: .top, spacing: 16) {
                    diskCard
                    memoryCard
                }
                uptimeCard
                processCard
                tipsCard
            }
            .padding(20)
        }
        .onAppear { model.refresh(); restart.refresh() }
        .onReceive(timer) { _ in model.refresh(); restart.refresh() }
        .confirmationDialog("Fermer toutes les apps et redémarrer ?", isPresented: $confirmRestart) {
            Button("Redémarrer") { restart.restartCleanly() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Les apps sont fermées normalement : si un document n'est pas enregistré, l'app vous le demande et le redémarrage attend.")
        }
        .alert("Redémarrage",
               isPresented: Binding(get: { restart.message != nil },
                                    set: { if !$0 { restart.message = nil } })) {
            Button("OK") {}
        } message: {
            Text(restart.message ?? "")
        }
    }

    private var diskCard: some View {
        let s = model.snapshot
        let freeRatio = s.diskTotal > 0 ? Double(s.diskFree) / Double(s.diskTotal) : 1
        let color: Color = freeRatio < 0.10 ? .red : (freeRatio < 0.20 ? .orange : .green)
        return Card(title: "Espace disque", icon: "internaldrive") {
            ProgressView(value: 1 - freeRatio).tint(color)
            Text("\(ByteFormat.string(s.diskFree)) libres sur \(ByteFormat.string(s.diskTotal))")
                .font(.title3.bold())
            Text(freeRatio < 0.10
                 ? "Critique : macOS a besoin d'espace libre pour sa mémoire virtuelle et ses mises à jour. Libérez de l'espace en priorité."
                 : freeRatio < 0.20
                    ? "Un peu juste. Visez au moins 20 % d'espace libre pour un Mac fluide."
                    : "Très bien, l'espace disque ne ralentit pas votre Mac.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var memoryCard: some View {
        let s = model.snapshot
        let free = s.memoryFreePercent ?? 100
        let swap = s.swapUsedMB ?? 0
        let color: Color = free < 15 ? .red : (free < 30 ? .orange : .green)
        let totalGB = Double(model.memoryTotal) / 1_073_741_824
        return Card(title: "Mémoire vive (RAM)", icon: "memorychip") {
            ProgressView(value: Double(100 - free) / 100).tint(color)
            Text(s.memoryFreePercent.map { "\($0) % disponible sur \(Int(totalGB.rounded())) Go" }
                 ?? "\(Int(totalGB.rounded())) Go installés")
                .font(.title3.bold())
            Text(String(format: "Swap utilisé : %.1f Go", swap / 1024))
                .font(.callout)
            Text(swap > 2048
                 ? "Le « swap » est de la RAM de secours écrite sur le disque, beaucoup plus lente. Fermez les apps et onglets inutiles."
                 : "La mémoire est bien gérée.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var uptimeCard: some View {
        let days = model.uptimeDays
        return Card(title: "Dernier redémarrage", icon: "power") {
            Text(days < 1 ? "Il y a moins d'un jour" : "Il y a \(Int(days)) jour(s)").font(.title3.bold())
            if days > 7 {
                Text("Redémarrer vide la mémoire, les fichiers temporaires système et termine les processus bloqués. C'est le geste le plus efficace contre la lenteur.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            Toggle("Ne pas rouvrir les anciennes fenêtres après un redémarrage",
                   isOn: Binding(get: { restart.reopenDisabled },
                                 set: { restart.setReopenDisabled($0) }))
            Text("Si macOS affiche quand même la case « Rouvrir les fenêtres » au moment de redémarrer, décochez-la : elle est prioritaire.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Tout fermer et redémarrer…") { confirmRestart = true }
                    .disabled(restart.isRestarting)
                if restart.isRestarting {
                    ProgressView().controlSize(.small)
                    Text("Fermeture des apps…").font(.callout).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var processCard: some View {
        Card(title: "Ce qui consomme le plus", icon: "chart.bar") {
            Picker("Trier par", selection: $model.sortByMemory) {
                Text("Processeur").tag(false)
                Text("Mémoire").tag(true)
            }
            .pickerStyle(.segmented)
            .frame(width: 260)

            if !model.loaded {
                ProgressView()
            } else {
                VStack(spacing: 6) {
                    ForEach(model.topProcesses) { p in
                        HStack {
                            Text(p.name).lineLimit(1)
                            Spacer()
                            Text(String(format: "%.0f %%", p.cpu))
                                .monospacedDigit()
                                .frame(width: 70, alignment: .trailing)
                                .foregroundStyle(p.cpu > 80 ? Color.red : Color.primary)
                            Text(String(format: "%.0f Mo", p.memoryMB))
                                .monospacedDigit()
                                .frame(width: 90, alignment: .trailing)
                            if model.isRegularApp(p.id) {
                                Button("Quitter") { model.quitApp(p.id) }
                                    .controlSize(.small)
                                    .frame(width: 70)
                            } else {
                                Color.clear.frame(width: 70, height: 1)
                            }
                        }
                        Divider()
                    }
                }
            }
            Text("Un pourcentage CPU de 100 % = un cœur entièrement occupé. Le bouton « Quitter » ferme l'app proprement (comme ⌘Q).")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var tipsCard: some View {
        Card(title: "Autres réglages utiles", icon: "lightbulb") {
            VStack(alignment: .leading, spacing: 8) {
                Text("• Les apps qui se lancent au démarrage ralentissent l'ouverture de session et occupent la mémoire en permanence.")
                Text("• Les navigateurs avec des dizaines d'onglets sont la première cause de manque de RAM.")
                Text("• Installez les mises à jour de macOS : elles corrigent souvent des problèmes de performance.")
            }
            .font(.callout)
            HStack {
                Button("Gérer les apps au démarrage") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") {
                        NSWorkspace.shared.open(url)
                    }
                }
                Button("Ouvrir le Moniteur d'activité") {
                    NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"))
                }
            }
        }
    }
}
