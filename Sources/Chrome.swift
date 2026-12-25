import SwiftUI
import AppKit

/// Relance Google Chrome avec ou sans ses extensions.
/// L'option `--disable-extensions` de Chrome ne désinstalle rien : elle vaut jusqu'à la prochaine fermeture de Chrome.
final class ChromeModel: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var withoutExtensions = false
    @Published private(set) var busy = false
    @Published var message: String?

    private static let bundleID = "com.google.Chrome"
    private static let flag = "--disable-extensions"

    var appURL: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.bundleID) }

    private var instances: [NSRunningApplication] {
        NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundleID).filter { !$0.isTerminated }
    }

    func refresh() {
        let pids = instances.map { $0.processIdentifier }
        DispatchQueue.global(qos: .utility).async {
            // Les options de lancement de Chrome se lisent dans la liste des processus.
            let disabled = pids.contains { pid in
                SystemInfo.run("/bin/ps", ["-ww", "-p", String(pid), "-o", "args="])
                    .split(whereSeparator: { $0.isWhitespace })
                    .contains { $0 == Self.flag }
            }
            DispatchQueue.main.async {
                if self.isRunning != !pids.isEmpty { self.isRunning = !pids.isEmpty }
                if self.withoutExtensions != disabled { self.withoutExtensions = disabled }
            }
        }
    }

    /// Ferme Chrome proprement (comme ⌘Q), attend sa fermeture, puis le rouvre avec les mêmes onglets.
    func relaunch(withoutExtensions: Bool) {
        guard !busy, let url = appURL else { return }
        busy = true
        let wasRunning = !instances.isEmpty
        instances.forEach { $0.terminate() }
        var arguments = withoutExtensions ? [Self.flag] : []
        if wasRunning { arguments.append("--restore-last-session") }
        waitThenLaunch(url, arguments: arguments, until: Date().addingTimeInterval(20))
    }

    private func waitThenLaunch(_ url: URL, arguments: [String], until deadline: Date) {
        if instances.isEmpty {
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.arguments = arguments
            NSWorkspace.shared.openApplication(at: url, configuration: configuration) { _, error in
                DispatchQueue.main.async {
                    self.busy = false
                    if let error = error {
                        self.message = "Chrome n'a pas pu être relancé : \(error.localizedDescription)"
                    }
                    self.refresh()
                }
            }
        } else if Date() < deadline {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self.waitThenLaunch(url, arguments: arguments, until: deadline)
            }
        } else {
            busy = false
            message = "Chrome est encore ouvert : il attend peut-être une réponse de votre part (téléchargement en cours, formulaire…). Fermez-le, puis réessayez."
            refresh()
        }
    }
}

/// Carte « Chrome » de l'écran Performance (masquée si Chrome n'est pas installé).
struct ChromeCard: View {
    @EnvironmentObject var model: ChromeModel
    @State private var confirm = false
    private let timer = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    var body: some View {
        Group {
            if model.appURL != nil { card }
        }
    }

    private var status: String {
        if !model.isRunning { return "Chrome est fermé." }
        return model.withoutExtensions ? "Chrome tourne sans extensions ✅" : "Chrome tourne avec ses extensions."
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Chrome rame ? Essayez sans extensions 🧩").font(.headline)
            Text(status).font(.system(size: 13, weight: .medium))
            Text("Rien n'est désinstallé : les extensions reviennent à la prochaine ouverture normale de Chrome. Attention, sans extensions, votre bloqueur de publicités et votre gestionnaire de mots de passe sont aussi coupés.\n\nPour régler le problème durablement, tapez chrome://extensions dans la barre d'adresse de Chrome, puis désactivez les extensions une par une pour trouver la coupable.")
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: {
                if self.model.isRunning { self.confirm = true } else { self.relaunch() }
            }) {
                Text(buttonTitle)
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(model.busy)
            .alert(isPresented: $confirm) {
                Alert(title: Text("Fermer et relancer Chrome ?"),
                      message: Text("Vos onglets seront rouverts, sauf ceux de navigation privée. Terminez d'abord les formulaires et téléchargements en cours."),
                      primaryButton: .default(Text("Relancer")) { self.relaunch() },
                      secondaryButton: .cancel(Text("Annuler")))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18)
        .onAppear { self.model.refresh() }
        .onReceive(timer) { _ in self.model.refresh() }
        .alert(isPresented: Binding(get: { self.model.message != nil },
                                    set: { if !$0 { self.model.message = nil } })) {
            Alert(title: Text("Chrome"),
                  message: Text(model.message ?? ""),
                  dismissButton: .default(Text("OK")))
        }
    }

    private var buttonTitle: String {
        if model.busy { return "Relance de Chrome…" }
        if model.withoutExtensions { return "Relancer avec les extensions" }
        return model.isRunning ? "Relancer sans extensions" : "Ouvrir sans extensions"
    }

    private func relaunch() {
        model.relaunch(withoutExtensions: !model.withoutExtensions)
    }
}
