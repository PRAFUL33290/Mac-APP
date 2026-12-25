import AppKit
import SwiftUI

// Sur Catalina, SwiftUI ne sait pas encore créer une app tout seul :
// on crée la fenêtre « à l'ancienne » avec AppKit, puis on y place l'interface SwiftUI.

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    let cleaner = CleanerModel()
    let largeFiles = LargeFilesModel()
    let performance = PerformanceModel()
    let memory = MemoryModel()
    let restart = RestartModel()
    let chrome = ChromeModel()
    let startup = StartupModel()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Mac Nettoyeur ne se rouvre pas non plus tout seul après un redémarrage.
        NSApp.disableRelaunchOnLogin()

        let root = ContentView()
            .environmentObject(cleaner)
            .environmentObject(largeFiles)
            .environmentObject(performance)
            .environmentObject(memory)
            .environmentObject(restart)
            .environmentObject(chrome)
            .environmentObject(startup)
            .frame(minWidth: 900, minHeight: 620)

        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1020, height: 720),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false)
        window.title = "Mac Nettoyeur"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = false
        window.center()
        window.setFrameAutosaveName("FenetrePrincipale")
        window.contentView = NSHostingView(rootView: root)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)

// Barre de menus minimale : Quitter (⌘Q), Masquer (⌘H), Copier/Coller.
let mainMenu = NSMenu()
let appMenuItem = NSMenuItem()
mainMenu.addItem(appMenuItem)
let appMenu = NSMenu()
appMenu.addItem(withTitle: "Masquer Mac Nettoyeur", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
appMenu.addItem(NSMenuItem.separator())
appMenu.addItem(withTitle: "Quitter Mac Nettoyeur", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
appMenuItem.submenu = appMenu

let editMenuItem = NSMenuItem()
mainMenu.addItem(editMenuItem)
let editMenu = NSMenu(title: "Édition")
editMenu.addItem(withTitle: "Copier", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
editMenu.addItem(withTitle: "Coller", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
editMenu.addItem(withTitle: "Tout sélectionner", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
editMenuItem.submenu = editMenu

let windowMenuItem = NSMenuItem()
mainMenu.addItem(windowMenuItem)
let windowMenu = NSMenu(title: "Fenêtre")
windowMenu.addItem(withTitle: "Placer dans le Dock", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
windowMenu.addItem(withTitle: "Fermer", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
windowMenuItem.submenu = windowMenu

app.mainMenu = mainMenu
app.run()
