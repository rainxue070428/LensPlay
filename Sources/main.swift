import AppKit
import SwiftUI

final class Delegate: NSObject, NSApplicationDelegate {
    let controller = Controller()
    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        let appMenu = NSMenu()
        let root = NSMenuItem()
        menu.addItem(root)
        root.submenu = appMenu
        appMenu.addItem(withTitle:"关于 LensPlay", action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle:"隐藏 LensPlay",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        appMenu.addItem(withTitle:"退出 LensPlay",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        NSApp.mainMenu = menu
        let window = NSWindow(contentRect:NSRect(x:0,y:0,width:730,height:592),
                              styleMask:[.titled,.closable,.miniaturizable,.fullSizeContentView],backing:.buffered,defer:false)
        window.title = "LensPlay"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.backgroundColor = .clear
        window.isOpaque = false
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView:Dashboard(model:controller))
        host.safeAreaRegions = []
        let glass = NSGlassEffectView(frame:NSRect(x:0,y:0,width:730,height:592))
        glass.style = .regular
        glass.cornerRadius = 26
        host.frame = glass.bounds
        host.autoresizingMask = [.width,.height]
        glass.contentView = host
        window.contentView = glass
        window.delegate = controller
        controller.home = window
        controller.setup()
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool { !controller.active }
    func applicationShouldHandleReopen(_ sender:NSApplication, hasVisibleWindows:Bool) -> Bool {
        if controller.active { controller.finish() }
        else { controller.home.makeKeyAndOrderFront(nil) }
        return true
    }
    func applicationWillTerminate(_ notification:Notification) { if controller.active { controller.finish(activate:false) } }
}

let app = NSApplication.shared
let delegate = Delegate()
app.setActivationPolicy(.regular)
app.delegate = delegate
app.run()
