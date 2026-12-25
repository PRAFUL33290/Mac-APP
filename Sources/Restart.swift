import SwiftUI
import AppKit

/// Réglage macOS « Rouvrir les fenêtres lors de la prochaine session ».
/// On écrit dans les préférences de l'utilisateur, sans mot de passe administrateur.
enum ReopenWindowsSetting {
    private static let domain = "com.apple.loginwindow" as CFString
    // Case cochée par défaut dans la fenêtre « Redémarrer ».
    private static let savesState = "TALLogoutSavesState" as CFString
    // Relance des apps à l'ouverture de session.
    private static let relaunchApps = "LoginwindowLaunchesRelaunchApps" as CFString

    static var isDisabled: Bool {
        CFPreferencesAppSynchronize(domain)
        return (CFPreferencesCopyAppValue(savesState, domain) as? Bool) == false
    }

    /// `true` : ne plus rouvrir. `false` : on efface nos réglages, macOS reprend son comportement d'origine.
    @discardableResult
    static func setDisabled(_ disabled: Bool) -> Bool {
        let value: CFPropertyList? = disabled ? kCFBooleanFalse : nil
        CFPreferencesSetAppValue(savesState, value, domain)
        CFPreferencesSetAppValue(relaunchApps, value, domain)
        return CFPreferencesAppSynchronize(domain)
    }
}

final class RestartModel: ObservableObject {
    @Published private(set) var reopenDisabled = ReopenWindowsSetting.isDisabled
    @Published private(set) var isRestarting = false
    @Published var message: String?

    func refresh() {
        let current = ReopenWindowsSetting.isDisabled
        if current != reopenDisabled { reopenDisabled = current }
    }

    func setReopenDisabled(_ disabled: Bool) {
        if !ReopenWindowsSetting.setDisabled(disabled) {
            message = "macOS a refusé d'enregistrer ce réglage."
        }
        refresh()
    }

    /// Ferme d'abord toutes les apps (comme ⌘Q), puis redémarre : macOS n'a alors plus rien à rouvrir.
    /// Si une app reste ouverte (document non enregistré…), on ne redémarre pas.
    func restartCleanly() {
        guard !isRestarting else { return }
        isRestarting = true
        openApps().forEach { $0.terminate() }
        waitThenRestart(until: Date().addingTimeInterval(30))
    }

    private func waitThenRestart(until deadline: Date) {
        let remaining = openApps()
        if remaining.isEmpty {
            restartWithFinder()
        } else if Date() < deadline {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.waitThenRestart(until: deadline) }
        } else {
            isRestarting = false
            let names = remaining.map { $0.localizedName ?? "App" }.joined(separator: ", ")
            message = "Redémarrage annulé. Ces apps sont encore ouvertes, sans doute pour un travail à enregistrer : \(names).\n\nFermez-les, puis réessayez."
        }
    }

    private func restartWithFinder() {
        var error: NSDictionary?
        NSAppleScript(source: "tell application \"Finder\" to restart")?.executeAndReturnError(&error)
        isRestarting = false
        if error != nil {
            message = "macOS n'a pas autorisé le redémarrage. Vos apps sont fermées : vous pouvez redémarrer avec le menu Pomme.\n\nPour la prochaine fois, autorisez Mac Nettoyeur à contrôler le Finder dans les réglages de confidentialité de macOS, rubrique « Automatisation »."
        }
    }

    /// Apps visibles dans le Dock, sauf le Finder (toujours ouvert) et Mac Nettoyeur.
    private func openApps() -> [NSRunningApplication] {
        let me = ProcessInfo.processInfo.processIdentifier
        return NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular
                && !$0.isTerminated
                && $0.bundleIdentifier != "com.apple.finder"
                && $0.processIdentifier != me
        }
    }
}

/// Carte « Redémarrer sans rouvrir les fenêtres » de l'écran Performance.
struct RestartCard: View {
    @EnvironmentObject var model: RestartModel
    @State private var confirm = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Redémarrer sans rouvrir les fenêtres 🔄").font(.headline)
            Toggle(isOn: Binding(get: { self.model.reopenDisabled },
                                 set: { self.model.setReopenDisabled($0) })) {
                Text("Ne pas rouvrir les anciennes fenêtres après un redémarrage")
            }
            Text("Si la case « Rouvrir les fenêtres » est quand même cochée au moment de redémarrer, décochez-la : c'est elle qui décide.")
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: { self.confirm = true }) {
                Text(model.isRestarting ? "Fermeture des apps…" : "Tout fermer et redémarrer…")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(model.isRestarting)
            .alert(isPresented: $confirm) {
                Alert(title: Text("Fermer toutes les apps et redémarrer ?"),
                      message: Text("Les apps sont fermées normalement : si un document n'est pas enregistré, l'app vous le demande et le redémarrage attend."),
                      primaryButton: .default(Text("Redémarrer")) { self.model.restartCleanly() },
                      secondaryButton: .cancel(Text("Annuler")))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18)
        .onAppear { self.model.refresh() }
        .alert(isPresented: Binding(get: { self.model.message != nil },
                                    set: { if !$0 { self.model.message = nil } })) {
            Alert(title: Text("Redémarrage"),
                  message: Text(model.message ?? ""),
                  dismissButton: .default(Text("OK")))
        }
    }
}
