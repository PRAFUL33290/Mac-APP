import Foundation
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

@MainActor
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
        Task {
            defer { isRestarting = false }
            openApps().forEach { $0.terminate() }

            let deadline = Date().addingTimeInterval(30)
            while !openApps().isEmpty && Date() < deadline {
                try? await Task.sleep(nanoseconds: 500_000_000)
            }

            let remaining = openApps().compactMap(\.localizedName)
            guard remaining.isEmpty else {
                message = "Redémarrage annulé. Ces apps sont encore ouvertes, sans doute pour un travail à enregistrer : \(remaining.joined(separator: ", ")). Fermez-les, puis réessayez."
                return
            }

            var error: NSDictionary?
            NSAppleScript(source: "tell application \"Finder\" to restart")?.executeAndReturnError(&error)
            if error != nil {
                message = "macOS n'a pas autorisé le redémarrage. Vos apps sont fermées : utilisez le menu Pomme → Redémarrer, ou autorisez Mac Nettoyeur à contrôler le Finder dans Réglages Système → Confidentialité et sécurité → Automatisation."
            }
        }
    }

    /// Apps visibles dans le Dock, sauf le Finder (toujours ouvert) et Mac Nettoyeur.
    private func openApps() -> [NSRunningApplication] {
        NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular
                && !$0.isTerminated
                && $0.bundleIdentifier != "com.apple.finder"
                && $0.processIdentifier != ProcessInfo.processInfo.processIdentifier
        }
    }
}
