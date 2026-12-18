import AppKit
import ScreenCaptureKit
import SwiftUI

final class Controller: NSObject, ObservableObject, NSWindowDelegate {
    @Published var scaling = Scaling(rawValue: UserDefaults.standard.string(forKey:"scaling") ?? "") ?? .stretch {
        didSet { UserDefaults.standard.set(scaling.rawValue,forKey:"scaling") }
    }
    @Published var pointer = PointerMode(rawValue: UserDefaults.standard.string(forKey:"pointer") ?? "") ?? .arrow {
        didSet { UserDefaults.standard.set(pointer.rawValue,forKey:"pointer"); if pointer == .raw { calibration = MouseCalibration() } }
    }
    @Published var shortcut = (try? JSONDecoder().decode(Shortcut.self, from: UserDefaults.standard.data(forKey:"key") ?? Data())) ?? .standard {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(shortcut),forKey:"key") }
    }
    @Published var profile: WindowProfile = .desktop
    @Published var centered = false
    @Published var calibration = MouseCalibration()
    @Published var usePresetCorrection = UserDefaults.standard.object(forKey: "usePresetCorrection") as? Bool ?? true {
        didSet { UserDefaults.standard.set(usePresetCorrection, forKey: "usePresetCorrection") }
    }
    var calibrationKey: String {
        (shortcut == .calibrate ? Shortcut.alternateCalibration : .calibrate).display
    }
    @Published var canMap = AXIsProcessTrusted()
    @Published var allowed = CGPreflightScreenCaptureAccess()
    @Published var recording = false
    @Published var busy = false
    @Published var note = ""
    var home: NSWindow!
    private var panels = [SelectionPanel]()
    private var session: Magnifier?
    private var monitor: Any?
    private var token = UUID()
    private let keys = ExitKeys()
    var active: Bool { busy || !panels.isEmpty || session != nil }

    func setup() {
        keys.onExit = { [weak self] in self?.finish() }
        let nc = NotificationCenter.default
        nc.addObserver(self,selector:#selector(screenChanged),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        nc.addObserver(self,selector:#selector(refresh),name:NSApplication.didBecomeActiveNotification,object:nil)
        let ws = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.activeSpaceDidChangeNotification] {
            ws.addObserver(self, selector:#selector(screenChanged), name:name, object:nil)
        }
        ws.addObserver(self,selector:#selector(switched(_:)),name:NSWorkspace.didActivateApplicationNotification,object:nil)
    }

    @objc func refresh() {
        let access = AXIsProcessTrusted()
        if access && !canMap { note = "" }
        canMap = access
        let now = CGPreflightScreenCaptureAccess()
        if now && !allowed { note = "" }
        allowed = now
    }
    @objc private func screenChanged() {
        if active { finish(activate:false) }
    }
    @objc private func switched(_ n: Notification) {
        guard let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
        if !panels.isEmpty && app.processIdentifier != getpid() { finish(activate:false); return }
        if session != nil && app.processIdentifier == getpid() {
            finish()
            return
        }
        if let pid = session?.target.pid, app.processIdentifier != pid {
            finish(activate:false)
        }
    }
    func permission() {
        guard !allowed else { note = "仅在放大时本地处理画面，不保存视频或采集声音。"; return }
        if CGRequestScreenCaptureAccess() {
            refresh()
            if allowed { note = "已授权，可以选取窗口或框选区域。" }
        }
        if !allowed {
            note = "请在系统设置中允许 LensPlay 录制屏幕，按提示重新打开应用。"
            if let url = URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") { NSWorkspace.shared.open(url) }
        }
    }
    func mappingPermission() {
        refresh()
        guard !canMap else { return }
        note = "请在辅助功能中允许 LensPlay 映射鼠标，或选择「游戏原生」。"
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String:true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        if let url = URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
    func toggleRecorder() {
        if recording { cancelRecording(); return }
        recording = true
        note = "按下组合键或 F1–F20，按 Esc 取消。"
        monitor = NSEvent.addLocalMonitorForEvents(matching:.keyDown) { [weak self] e in
            guard let self else { return e }
            if e.keyCode == 53 { self.cancelRecording(); return nil }
            guard let shortcut = Shortcut.read(e) else { self.note = "请加入 ⌃、⌥ 或 ⌘ 修饰键，或使用功能键。"; return nil }
            guard self.keys.add(shortcut) else { self.note = "该快捷键已被占用，请换一个。"; return nil }
            self.keys.clear()
            self.shortcut = shortcut
            self.cancelRecording()
            return nil
        }
    }
    func windowDidResignKey(_ notification: Notification) { if recording { cancelRecording() } }
    private func cancelRecording() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = false
        note = ""
    }
    func begin(region: Bool) {
        guard !active else { return }
        cancelRecording()
        refresh()
        guard allowed else { permission(); return }
        if pointer == .arrow && !canMap { mappingPermission(); return }
        guard keys.add(shortcut) else { note = "退出快捷键已被占用，请重新设定。"; return }
        if shortcut != .backup { _ = keys.add(.backup) }
        busy = true
        let id = UUID()
        token = id
        Task { @MainActor [self] in
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(true,onScreenWindowsOnly:true)
                guard token == id else { return }
                home.orderOut(nil)
                try await Task.sleep(nanoseconds:120_000_000)
                guard token == id else { return }
                let order = orderedWindows().compactMap { $0[kCGWindowNumber as String] as? CGWindowID }
                let windows = content.windows.filter { w in
                    w.owningApplication?.processID != getpid() && w.windowLayer == 0 && w.isOnScreen &&
                    w.frame.width >= 32 && w.frame.height >= 32 && order.contains(w.windowID)
                }.sorted { (order.firstIndex(of:$0.windowID) ?? .max) < (order.firstIndex(of:$1.windowID) ?? .max) }
                if windows.isEmpty && !region { throw LensError("没有可选窗口，请先打开游戏。") }
                for screen in NSScreen.screens {
                    let view = SelectionView(screen:screen, windows:windows, region:region, profile:profile, centered:centered, shortcut:shortcut.display) { [weak self] target in
                        guard let self, self.token == id else { return }
                        self.dismissPicker()
                        guard let target else { self.finish(); return }
                        self.launch(target,content:content,id:id)
                    }
                    let panel = SelectionPanel(contentRect:screen.frame,styleMask:.borderless,backing:.buffered,defer:false)
                    panel.isReleasedWhenClosed = false
                    panel.isOpaque = false
                    panel.hidesOnDeactivate = false
                    panel.level = .screenSaver
                    panel.backgroundColor = .clear
                    panel.acceptsMouseMovedEvents = true
                    panel.contentView = view
                    panel.setFrame(screen.frame,display:true)
                    panels.append(panel)
                    panel.makeKeyAndOrderFront(nil)
                    panel.makeFirstResponder(view)
                    view.update(at: view.convert(panel.mouseLocationOutsideOfEventStream,from:nil))
                }
            } catch { if token == id { finish(error.localizedDescription) } }
        }
    }

    private func launch(_ target: Target, content: SCShareableContent, id: UUID) {
        Task { @MainActor [self] in
            do {
                // Let the picker finish mouseUp before yielding activation.
                try await Task.sleep(nanoseconds:65_000_000)
                guard token == id else { return }
                if let pid = target.pid, let app = NSRunningApplication(processIdentifier:pid) {
                    NSApp.yieldActivation(to:app)
                    app.activate(options:[])
                }
                try await Task.sleep(nanoseconds:180_000_000)
                guard token == id else { return }
                let lens = try Magnifier(target, scaling: scaling, pointer: pointer, profile: profile,
                                         centered: centered, usePresetCorrection: usePresetCorrection)
                lens.onMapped = { [weak self] mapping, view in
                    guard let self, self.token == id else { return nil }
                    mapping.calibration = self.calibration
                    self.calibration = MouseCalibration()
                    let hud = LiveCalibration(keys:self.keys,panel:view,mapping:mapping)
                    hud.start(exit:self.shortcut)
                    return hud
                }
                self.session = lens
                lens.onEnd = { [weak self] msg in
                    guard let self, self.token == id else { return }
                    self.finish(msg)
                }
                try await lens.start(content:content)
            } catch { if token == id { finish(error.localizedDescription) } }
        }
    }

    private func dismissPicker() {
        for panel in panels { panel.orderOut(nil) }
        panels.removeAll()
    }
    func finish(_ message: String? = nil, activate: Bool = true) {
        token = UUID()
        dismissPicker()
        session?.stop()
        keys.clear()
        session = nil
        busy = false
        note = message ?? ""
        if activate { NSApp.activate(ignoringOtherApps:true); home.makeKeyAndOrderFront(nil) }
        else { home.orderBack(nil) }
    }
}
