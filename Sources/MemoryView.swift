import SwiftUI
import AppKit
import Combine

// MARK: - Écran Mémoire vive

struct MemorySegment {
    let name: String
    let detail: String
    let bytes: Double
    let color: Color
}

struct MemoryView: View {
    @EnvironmentObject var model: MemoryModel
    @State private var confirmQuit = false
    private let timer = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageHeader(title: "Mémoire vive",
                           subtitle: "La mémoire vive (RAM) est l'espace de travail de votre Mac. Quand elle déborde, macOS utilise le disque (« swap ») et tout ralentit. Le moyen le plus efficace de la libérer : fermer les apps qui en consomment beaucoup.")
                overviewCard
                appsCard
                    .alert(isPresented: $confirmQuit) {
                        Alert(title: Text("Quitter \(model.selected.count) app(s) ?"),
                              message: Text("Les apps se ferment proprement, comme avec ⌘Q. Si un document n'est pas enregistré, elles vous le demanderont."),
                              primaryButton: .destructive(Text("Quitter")) { self.model.quitSelected() },
                              secondaryButton: .cancel(Text("Annuler")))
                    }
                purgeCard
            }
            .padding(.horizontal, 28)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        .onAppear { self.model.refresh() }
        .onReceive(timer) { _ in if !self.model.busy { self.model.refresh() } }
        .alert(isPresented: Binding(get: { self.model.message != nil },
                                    set: { if !$0 { self.model.message = nil } })) {
            Alert(title: Text("Mémoire vive 🧠"),
                  message: Text(model.message ?? ""),
                  dismissButton: .default(Text("OK")))
        }
    }

    private var segments: [MemorySegment] {
        let b = model.breakdown
        return [
            MemorySegment(name: "Applications", detail: "Utilisée par vos apps ouvertes.",
                          bytes: b.app, color: Theme.accentA),
            MemorySegment(name: "Système", detail: "Réservée par macOS, impossible à libérer.",
                          bytes: b.wired, color: .orange),
            MemorySegment(name: "Compressée", detail: "macOS la compresse pour gagner de la place.",
                          bytes: b.compressed, color: .pink),
            MemorySegment(name: "Fichiers en cache", detail: "Copies de fichiers récents, libérées toutes seules si besoin.",
                          bytes: b.cached, color: Color.teal),
            MemorySegment(name: "Libre", detail: "Disponible immédiatement.",
                          bytes: b.free, color: .green),
        ]
    }

    private var overviewCard: some View {
        let segs = segments
        let sum = max(segs.reduce(0) { $0 + $1.bytes }, 1)
        let pressure = model.used / max(model.total, 1)
        let level = pressure > 0.9 ? 2 : (pressure > 0.75 ? 1 : 0)
        let levelColor: Color = level == 2 ? .red : (level == 1 ? .orange : .green)
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                IconTile(systemName: "memorychip.fill", color: .purple, size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(MemoryInfo.format(model.used)) utilisés sur \(MemoryInfo.format(model.total))")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                    Text("Utilisée = applications + système + compressée. Le cache ne compte pas : il se libère tout seul.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Badge(text: ["Tout va bien", "Chargée", "Saturée"][level], color: levelColor)
            }

            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(0..<segs.count, id: \.self) { i in
                        Rectangle()
                            .fill(segs[i].color)
                            .frame(width: max(0, (geo.size.width - 8) * CGFloat(segs[i].bytes / sum)))
                    }
                }
            }
            .frame(height: 18)
            .clipShape(Capsule())
            .animation(.easeInOut(duration: 0.5))

            VStack(spacing: 8) {
                ForEach(0..<segs.count, id: \.self) { i in
                    HStack(spacing: 10) {
                        Circle().fill(segs[i].color).frame(width: 10, height: 10)
                        Text(segs[i].name).font(.system(size: 13, weight: .semibold))
                            .frame(width: 130, alignment: .leading)
                        Text(segs[i].detail).font(.system(size: 12)).foregroundColor(.secondary)
                            .lineLimit(1)
                        Spacer()
                        Text(MemoryInfo.format(segs[i].bytes))
                            .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
                    }
                }
            }
        }
        .card(padding: 18)
    }

    private var appsCard: some View {
        let maxBytes = max(model.apps.first?.bytes ?? 1, 1)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                IconTile(systemName: "macwindow.on.rectangle", color: Theme.accentA, size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Fermer les apps gourmandes").font(.headline)
                    Text("C'est la façon la plus efficace de libérer de la mémoire. Cochez les apps dont vous n'avez pas besoin.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Badge(text: "Recommandé", color: .green)
            }

            if !model.loaded {
                HStack { Spacer(); ProgressView().controlSize(.small); Spacer() }
            } else if model.apps.isEmpty {
                Text("Aucune autre app ouverte. 👍").foregroundColor(.secondary)
            } else {
                VStack(spacing: 4) {
                    ForEach(model.apps) { app in
                        AppMemoryRow(app: app,
                                     fraction: app.bytes / maxBytes,
                                     isOn: self.model.selected.contains(app.id)) {
                            self.model.toggle(app.id)
                        }
                    }
                }
            }

            HStack {
                Spacer()
                Text("Sélection : \(MemoryInfo.format(model.selectedBytes))")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                Button(action: { self.confirmQuit = true }) { Text("Quitter la sélection") }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(model.selected.isEmpty)
            }
            .padding(.top, 4)
        }
        .card(padding: 18)
    }

    private var purgeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                IconTile(systemName: "wind", color: Color.teal, size: 32)
                Text("Libérer la mémoire inactive").font(.headline)
                Spacer()
                Badge(text: "Mot de passe requis", color: .orange)
            }
            Text("Vide la mémoire inactive et les fichiers en cache avec l'outil officiel de macOS (« purge »). Utile si le Mac reste lent juste après avoir fermé de grosses apps.")
                .font(.system(size: 13))
                .fixedSize(horizontal: false, vertical: true)
            Text("💡 Bon à savoir : l'effet est temporaire. macOS remplit volontairement la mémoire libre avec des fichiers en cache pour aller plus vite. Une mémoire « pleine » n'est donc pas un problème en soi ; c'est le swap qui ralentit.")
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 12) {
                Button(action: { self.model.purge() }) { Text("🧹 Libérer la mémoire") }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(model.busy)
                if model.busy {
                    ProgressView().controlSize(.small)
                    Text("Libération en cours…").foregroundColor(.secondary)
                }
            }
        }
        .card(padding: 18)
    }
}

struct AppMemoryRow: View {
    let app: AppMemory
    let fraction: Double
    let isOn: Bool
    let onToggle: () -> Void

    private var barColor: Color {
        fraction > 0.66 ? .red : (fraction > 0.33 ? .orange : Theme.accentA)
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: app.icon ?? NSImage())
                .resizable()
                .frame(width: 28, height: 28)
            Text(app.name)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
                .frame(width: 170, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.07))
                    Capsule().fill(self.barColor)
                        .frame(width: max(4, geo.size.width * CGFloat(self.fraction)))
                }
            }
            .frame(height: 6)
            Text(MemoryInfo.format(app.bytes))
                .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
                .frame(width: 80, alignment: .trailing)
            SelectionMark(isOn: isOn, tint: Theme.accentA)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(isOn ? Theme.accentA.opacity(0.08) : Color.primary.opacity(0.03)))
        .contentShape(Rectangle())
        .onTapGesture { self.onToggle() }
    }
}
