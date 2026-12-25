import SwiftUI
import AppKit

// MARK: - Écran Démarrage (la barre de chargement blanche)

struct StartupView: View {
    @EnvironmentObject var model: StartupModel
    @EnvironmentObject var performance: PerformanceModel
    @State private var confirm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageHeader(title: "Démarrage",
                           subtitle: "Pendant la barre blanche, macOS lit le disque, vérifie son état, puis charge les pilotes et les programmes de fond. Voici ce qui peut la rallonger sur votre Mac.")
                diagnosisCard
                servicesCard
                    .alert(isPresented: $confirm) {
                        Alert(title: Text("Modifier les programmes du démarrage ?"),
                              message: Text(confirmText),
                              primaryButton: .default(Text("Appliquer")) { self.model.applyChanges() },
                              secondaryButton: .cancel(Text("Annuler")))
                    }
                repairCard
            }
            .padding(.horizontal, 28)
            .padding(.top, 36)
            .padding(.bottom, 28)
        }
        .onAppear {
            self.model.refresh()
            self.performance.refresh()
        }
        .alert(isPresented: Binding(get: { self.model.message != nil },
                                    set: { if !$0 { self.model.message = nil } })) {
            Alert(title: Text("Démarrage 🚀"),
                  message: Text(model.message ?? ""),
                  dismissButton: .default(Text("OK")))
        }
    }

    private var confirmText: String {
        var lines: [String] = []
        if !model.toDisable.isEmpty { lines.append("Ne plus lancer : " + model.toDisable.joined(separator: ", ")) }
        if !model.toEnable.isEmpty { lines.append("Relancer : " + model.toEnable.joined(separator: ", ")) }
        lines.append("Un antivirus, un VPN ou une sauvegarde désactivés ne fonctionnent plus. Rien n'est supprimé : vous pourrez recocher.")
        return lines.joined(separator: "\n\n")
    }

    // MARK: Diagnostic

    private var diagnosisCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Diagnostic 🔎").font(.headline)
                Spacer()
                Button(action: { self.model.refresh() }) { Text(model.busy ? "Analyse…" : "Actualiser") }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(model.busy)
            }
            if model.loaded {
                linkRow
                healthRow
                kindRow
                spaceRow
                extensionsRow
                volumesRow
            } else {
                Text("Analyse en cours…").foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18)
    }

    private var linkRow: some View {
        switch model.report.diskLink {
        case .inside:
            return FindingRow(level: .good, title: "macOS est sur le disque interne", detail: "C'est le branchement le plus rapide.")
        case .slowUSB:
            return FindingRow(level: .bad, title: "macOS est sur un disque externe, en USB lent",
                              detail: "La connexion tourne en USB 2 : c'est très probablement la cause. Branchez le disque directement au Mac avec un câble de données USB 3. Ne le débranchez jamais quand le Mac est allumé.")
        case .fastUSB:
            return FindingRow(level: .warning, title: "macOS est sur un disque externe, en USB rapide",
                              detail: "Le câble est bon. Vérifiez que ce disque est choisi comme disque de démarrage (étape 2). Ne le débranchez jamais quand le Mac est allumé.")
        case .external:
            return FindingRow(level: .warning, title: "macOS est sur un disque externe",
                              detail: "Le démarrage dépend du câble et du port. Branchez-le directement au Mac, sans hub. Ne le débranchez jamais quand le Mac est allumé.")
        case .unknown:
            return FindingRow(level: .unknown, title: "Branchement du disque inconnu", detail: "macOS ne donne pas l'information.")
        }
    }

    private var healthRow: some View {
        switch model.report.diskHealth {
        case .failing:
            return FindingRow(level: .bad, title: "État du disque : panne annoncée",
                              detail: "Sauvegardez vos fichiers maintenant, avant toute autre chose, puis faites remplacer le disque.")
        case .good:
            return FindingRow(level: .good, title: "État du disque : aucune panne annoncée",
                              detail: "Ce contrôle (SMART) ne voit pas tout. Si la lenteur est apparue d'un coup, gardez une sauvegarde à jour.")
        case .unknown:
            return FindingRow(level: .unknown, title: "État du disque : inconnu",
                              detail: "Ce disque ne donne pas l'information. Lancez « S.O.S. » dans Utilitaire de disque.")
        }
    }

    private var kindRow: some View {
        switch model.report.diskKind {
        case .hardDrive:
            return FindingRow(level: .warning, title: "Disque dur classique",
                              detail: "Le démarrage lit des milliers de petits fichiers, ce qu'un disque dur fait lentement. Le remplacer par un SSD est le gain le plus fort possible.")
        case .fusion:
            return FindingRow(level: .warning, title: "Fusion Drive (petit SSD + disque dur)",
                              detail: "Quand il se remplit, une partie de macOS est lue sur le disque dur, plus lent.")
        case .ssd:
            return FindingRow(level: .good, title: "Disque SSD",
                              detail: model.report.diskLink == .inside ? "Rapide : ce n'est sans doute pas lui qui limite le démarrage."
                                                                       : "Rapide en lui-même, mais limité par son câble et son boîtier.")
        case .unknown:
            return FindingRow(level: .unknown, title: "Type de disque inconnu", detail: "macOS ne donne pas l'information.")
        }
    }

    private var spaceRow: some View {
        let s = performance.snapshot
        guard s.diskTotal > 0 else {
            return FindingRow(level: .unknown, title: "Espace libre inconnu", detail: "Lecture en cours.")
        }
        let ratio = Double(s.diskFree) / Double(s.diskTotal)
        return FindingRow(level: ratio < 0.10 ? .bad : (ratio < 0.20 ? .warning : .good),
                          title: "Espace libre : \(ByteFormat.string(s.diskFree)) (\(Int(ratio * 100)) %)",
                          detail: ratio < 0.20 ? "Visez au moins 20 % : utilisez les écrans Nettoyage et Gros fichiers."
                                               : "Suffisant pour démarrer normalement.")
    }

    private var extensionsRow: some View {
        let list = model.report.kernelExtensions
        return FindingRow(level: list.isEmpty ? .good : .warning,
                          title: list.isEmpty ? "Aucun pilote ajouté" : "Pilotes ajoutés : \(list.count)",
                          detail: list.isEmpty ? "Seuls les pilotes de macOS sont chargés."
                              : list.joined(separator: ", ") + ". Si vous n'utilisez plus l'app ou l'appareil concerné, passez par son programme de désinstallation.")
    }

    private var volumesRow: some View {
        let list = model.report.externalVolumes
        return FindingRow(level: list.isEmpty ? .good : .warning,
                          title: list.isEmpty ? "Aucun autre disque externe" : "Autres disques externes : \(list.joined(separator: ", "))",
                          detail: list.isEmpty ? "Rien à attendre de ce côté."
                              : "macOS peut les attendre au démarrage. Éjectez-les, débranchez-les, puis redémarrez pour comparer.")
    }

    // MARK: Programmes lancés avant l'ouverture de session

    private var servicesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Programmes lancés au démarrage ⚙️").font(.headline)
                Spacer()
                Badge(text: "Mot de passe requis", color: .orange)
            }
            Text("Ils démarrent avant même l'ouverture de session. Décochez ceux dont vous n'avez pas besoin. Ceux d'Apple ne sont pas affichés.")
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !model.loaded {
                Text("Analyse en cours…").foregroundColor(.secondary)
            } else if model.report.services.isEmpty {
                Text("Aucun programme ajouté. 👍").foregroundColor(.secondary)
            } else {
                VStack(spacing: 4) {
                    ForEach(model.report.services) { service in
                        ServiceRow(service: service, isOn: self.model.willStart(service)) {
                            self.model.toggle(service)
                        }
                    }
                }
                HStack {
                    Spacer()
                    Button(action: { self.confirm = true }) { Text("Appliquer") }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(model.busy || model.changed.isEmpty)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18)
    }

    // MARK: Réparations guidées

    private var repairCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Réparer, dans l'ordre 🔧").font(.headline)
            Text("Chronométrez un redémarrage après chaque étape : vous saurez laquelle a marché.")
                .font(.system(size: 12))
                .foregroundColor(.secondary)
            RepairStep(number: 1, title: "Vérifier le disque",
                       detail: "Dans Utilitaire de disque, choisissez votre disque puis « S.O.S. ». Le Mac peut se figer quelques minutes, c'est normal.",
                       button: "Ouvrir") {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Disk Utility.app"))
            }
            RepairStep(number: 2, title: "Choisir le disque de démarrage",
                       detail: "Sélectionnez votre disque habituel. Sans ce choix, le Mac cherche à chaque fois sur quoi démarrer.",
                       button: "Ouvrir") { Self.openStartupDisk() }
            RepairStep(number: 3, title: "Démarrer une fois en mode sans échec", detail: Self.safeModeHelp)
            #if arch(x86_64)
            RepairStep(number: 4, title: "Réinitialiser la NVRAM",
                       detail: "Éteignez, rallumez et maintenez aussitôt ⌥ ⌘ P R pendant 20 secondes. Refaites ensuite l'étape 2 : ce choix est effacé.")
            #endif
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18)
    }

    private static var safeModeHelp: String {
        #if arch(x86_64)
        let how = "Redémarrez en maintenant la touche Maj (⇧) jusqu'à la fenêtre de connexion."
        #else
        let how = "Éteignez, puis maintenez le bouton d'allumage jusqu'aux options. Choisissez le disque, maintenez Maj (⇧) et continuez en mode sans échec."
        #endif
        return how + " macOS vérifie le disque et refait des caches : ce démarrage-là est long. Redémarrez ensuite normalement."
    }

    private static func openStartupDisk() {
        if #available(macOS 13.0, *) {
            if let url = URL(string: "x-apple.systempreferences:com.apple.Startup-Disk-Settings.extension") {
                NSWorkspace.shared.open(url)
            }
        } else {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Library/PreferencePanes/StartupDisk.prefPane"))
        }
    }
}

struct FindingRow: View {
    enum Level { case good, warning, bad, unknown }
    let level: Level
    let title: String
    let detail: String

    private var symbol: String {
        switch level {
        case .good: return "✅"
        case .warning: return "⚠️"
        case .bad: return "🚨"
        case .unknown: return "❔"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(symbol).font(.system(size: 15)).frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
}

struct ServiceRow: View {
    let service: StartupService
    let isOn: Bool
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            SelectionMark(isOn: isOn, tint: Theme.accentA)
            VStack(alignment: .leading, spacing: 2) {
                Text(service.label).font(.system(size: 13, weight: .medium)).lineLimit(1)
                Text(service.program ?? "Programme non précisé")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            if service.programMissing { Badge(text: "Reste d'une app supprimée", color: .orange) }
            if !service.enabled { Badge(text: "Désactivé", color: .gray) }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.03)))
        .contentShape(Rectangle())
        .onTapGesture { self.onToggle() }
    }
}

struct RepairStep: View {
    let number: Int
    let title: String
    let detail: String
    var button: String?
    var action: () -> Void = {}

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Theme.accentA))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if button != nil {
                Button(action: action) { Text(button ?? "") }.buttonStyle(SecondaryButtonStyle())
            }
        }
    }
}
