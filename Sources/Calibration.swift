import AppKit
import Carbon.HIToolbox
import SwiftUI

extension Shortcut {
    static let calibrate = Shortcut(code:UInt32(kVK_ANSI_C),flags:UInt32(controlKey | optionKey),key:"C")
    static let alternateCalibration = Shortcut(code:UInt32(kVK_ANSI_M),flags:UInt32(controlKey | optionKey),key:"M")
}

/// Register editing keys only while the HUD is visible. Nothing is written to disk.
final class LiveCalibration {
    let keys: ExitKeys
    let panel: NSView
    let mapping: PointerMapping
    private var mark: (Int,UInt32)?
    private var badge: NSHostingView<CalibrationBadge>?
    private var dismiss: DispatchWorkItem?
    private var toggleKey = ""
    private var coarse = false
    private var reset = false
    private var exitKey = ""

    init(keys:ExitKeys,panel:NSView,mapping:PointerMapping) {
        self.keys = keys
        self.panel = panel
        self.mapping = mapping
    }
    func start(exit:Shortcut) {
        exitKey = exit.display
        for key in [Shortcut.calibrate, .alternateCalibration] where key != exit {
            if keys.add(key,action:{ [weak self] in self?.toggle() }) {
                toggleKey = key.display
                break
            }
        }
        let preset = mapping.sourceCorrection == .zero ? "" : "已启用窗口微调     ·     "
        flash(toggleKey.isEmpty ? "校准热键被占用，请在主界面调整" : "\(preset)\(toggleKey) 临时校准鼠标     ·     \(exitKey) 退出全屏")
    }
    private func bind(_ code:Int, _ flags:Int = 0, _ action:@escaping () -> Void) -> Bool {
        keys.add(Shortcut(code:UInt32(code),flags:UInt32(flags),key:""),action:action)
    }
    func toggle() {
        if let mark {
            keys.rollback(mark)
            self.mark = nil
            flash("已应用本次校准    ·    退出全屏后自动复原")
            return
        }
        let checkpoint = keys.checkpoint()
        let directions = [(kVK_LeftArrow,-1.0,0.0),(kVK_RightArrow,1.0,0.0),
                          (kVK_UpArrow,0.0,-1.0),(kVK_DownArrow,0.0,1.0)]
        func arrows(_ flags:Int, gain:Bool, step:Double) -> Bool {
            let start = keys.checkpoint()
            for (code,dx,dy) in directions {
                guard bind(code,flags,{ [weak self] in
                    self?.mapping.calibration.adjust(dx:dx*step,dy:dy*step,gain:gain)
                    self?.refresh()
                }) else { keys.rollback(start); return false }
            }
            return true
        }
        guard arrows(0,gain:false,step:1), arrows(shiftKey,gain:true,step:1) else {
            keys.rollback(checkpoint)
            flash("方向键被占用，请用主界面「临时校准」调整")
            return
        }
        mark = checkpoint
        coarse = arrows(optionKey,gain:false,step:10)
        reset = bind(kVK_ANSI_0) { [weak self] in
            self?.mapping.calibration = MouseCalibration()
            self?.refresh()
        }
        refresh()
    }
    private func refresh() {
        let info = "方向键  移动 1 pt" + (coarse ? "     ⌥  快移 10 pt" : "") + "     ⇧  调比例 0.5%" +
            (reset ? "     0  复原" : "") + "     \(toggleKey)  完成"
        show(CalibrationBadge(value:mapping.calibration.summary,help:info))
    }
    private func flash(_ message:String) {
        show(CalibrationBadge(value:nil,help:message))
        let item = DispatchWorkItem { [weak self] in self?.badge?.removeFromSuperview(); self?.badge=nil }
        dismiss = item
        DispatchQueue.main.asyncAfter(deadline:.now()+2.8,execute:item)
    }
    private func show(_ content:CalibrationBadge) {
        dismiss?.cancel()
        let hud = badge ?? NSHostingView(rootView:content)
        hud.rootView = content
        if badge == nil { panel.addSubview(hud); badge = hud }
        let size = hud.fittingSize
        hud.frame = CGRect(x:(panel.bounds.width-size.width)/2,y:panel.bounds.height-60-size.height,
                           width:size.width,height:size.height)
    }
    func stop() {
        dismiss?.cancel()
        badge?.removeFromSuperview()
        badge = nil
        if let mark { keys.rollback(mark) }
        self.mark = nil
    }
}

private struct CalibrationBadge:View {
    let value:String?
    let help:String
    var body:some View {
        VStack(spacing:6) {
            if let value {
                Text("临时校准    " + value).font(.system(size:16,weight:.semibold)).monospacedDigit()
            }
            Text(help).font(.system(size:13,weight:.medium))
        }
        .foregroundStyle(.white).padding(.horizontal,20).padding(.vertical,12)
        .background(.black.opacity(0.82),in:.rect(cornerRadius:19))
        .overlay(RoundedRectangle(cornerRadius:19).strokeBorder(.white.opacity(0.23)))
        .fixedSize()
    }
}

struct CalibrationEditor:View {
    @Binding var value: MouseCalibration
    @Binding var usePresetCorrection: Bool
    let key:String
    var body:some View {
        VStack(alignment:.leading,spacing:13) {
            HStack {
                Text("临时校准").font(.title3.bold())
                Spacer()
                Button("复原临时参数") { value = MouseCalibration() }.disabled(value == MouseCalibration())
            }
            Toggle("使用窗口预设微调", isOn: $usePresetCorrection)
            Text("用于完整显示下带标准顶部标题栏的已测比例。临时校准可叠加。")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Divider()
            Text("整体点偏时，向相反方向修正。正值向右、向下。").font(.callout)
            adjust("水平偏移", $value.x, -500...500, 1, "pt")
            adjust("垂直偏移", $value.y, -500...500, 1, "pt")
            Divider()
            Text("中心准确、边缘点偏时调比例。落点偏外就减小。").font(.callout)
            adjust("水平比例", $value.horizontal, 25...200, 0.5, "%")
            adjust("垂直比例", $value.vertical, 25...200, 0.5, "%")
            Divider()
            Text("临时参数仅下一次放大有效。全屏中按 \(key) 打开或关闭微调，方向键移动，⇧ 加方向键调比例。")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
        }.padding(20).frame(width:420)
    }
    private func adjust(_ name:String,_ field:Binding<Double>,_ range:ClosedRange<Double>,_ step:Double,_ unit:String) -> some View {
        HStack(spacing:10) {
            Text(name).frame(width:60,alignment:.leading)
            Slider(value:Binding(get:{ field.wrappedValue }, set:{ field.wrappedValue = ($0/step).rounded()*step }),
                   in:range).accessibilityLabel(name)
            Text(String(format:step == 1 ? "%+.0f %@" : "%.1f%@",field.wrappedValue,unit))
                .monospacedDigit().frame(width:68,alignment:.trailing)
            Stepper(name,value:field,in:range,step:step).labelsHidden()
        }
    }
}
