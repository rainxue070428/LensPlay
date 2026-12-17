import SwiftUI

private struct ActionCard: View {
    let region: Bool
    let action: () -> Void
    @State private var hovered = false
    var body: some View {
        Button(action:action) {
            HStack(spacing:14) {
                Image(systemName:region ? "viewfinder" : "macwindow")
                    .font(.system(size:28,weight:.medium)).frame(width:38)
                VStack(alignment:.leading,spacing:5) {
                    Text(region ? "框选区域" : "选取窗口").font(.system(size:19,weight:.semibold))
                    Text(region ? "拖出需要放大的范围" : "点按一个游戏窗口").font(.system(size:13)).opacity(0.83)
                }
                Spacer()
                Image(systemName:"arrow.up.right").font(.system(size:16,weight:.semibold))
            }.padding(.horizontal,22).frame(maxWidth:.infinity,minHeight:86).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(),in:.rect(cornerRadius:25))
        .scaleEffect(hovered ? 1.018 : 1)
        .animation(.easeOut(duration:0.14),value:hovered)
        .onHover { hovered = $0 }
    }
}

struct Dashboard: View {
    @ObservedObject var model: Controller
    var body: some View {
        ZStack {
            VStack(spacing:0) {
                HStack {
                    VStack(alignment:.leading,spacing:4) {
                        Text("LensPlay").font(.system(size:27,weight:.bold,design:.rounded)).tracking(-1.1)
                    }
                    Spacer()
                    Button(action:model.permission) {
                        HStack(spacing:7) {
                            Circle().fill(model.allowed ? .green : .orange).frame(width:8,height:8)
                            Text(model.allowed ? "屏幕录制已授权" : "授权屏幕录制")
                        }.font(.system(size:12,weight:.medium)).padding(.vertical,4).padding(.horizontal,5)
                    }.buttonStyle(.glass)
                }.padding(.top,42)
                Spacer()
                HStack(spacing:16) {
                    ActionCard(region:false) { model.begin(region:false) }
                    ActionCard(region:true) { model.begin(region:true) }
                }.disabled(model.busy)
                VStack(spacing:0) {
                    row("aspectratio","画面比例",model.scaling.hint) {
                        Picker("",selection:$model.scaling) {
                            ForEach(Scaling.allCases,id:\.self) { Text($0.title).tag($0) }
                        }.labelsHidden().pickerStyle(.segmented).frame(width:274)
                    }
                    Divider()
                    row("cursorarrow.motionlines","鼠标模式",model.pointer == .arrow && !model.canMap ? "需要辅助功能权限来映射点击和拖动" : model.pointer.hint) {
                        if model.pointer == .arrow && !model.canMap {
                            Button("授权辅助功能",action:model.mappingPermission).buttonStyle(.glass)
                        }
                        Picker("",selection:$model.pointer) {
                            ForEach(PointerMode.allCases,id:\.self) { Text($0.title).tag($0) }
                        }.labelsHidden().frame(width:140).controlSize(.large)
                    }
                    Divider()
                    row("keyboard","退出全屏","点按右侧按键，录制新的快捷键") {
                        if model.shortcut != .standard && !model.recording {
                            Button("恢复默认") { model.shortcut = .standard }.buttonStyle(.plain).font(.caption).opacity(0.8)
                        }
                        Button(action:model.toggleRecorder) {
                            Text(model.recording ? "等待按键…" : model.shortcut.display)
                                .font(.system(size:model.recording ? 13 : 16,weight:.medium,design:.rounded))
                                .tracking(1.8).frame(minWidth:88,minHeight:25)
                        }.buttonStyle(.glass)
                    }
                }.padding(.horizontal,22).padding(.vertical,3)
                    .background(.primary.opacity(0.038),in:.rect(cornerRadius:22))
                    .padding(.top,17)
                Text(model.note.isEmpty ? (model.allowed ? (model.pointer == .arrow && !model.canMap ? "使用单指针映射前请授权辅助功能。游戏原生模式无需此权限。" : "选择窗口或区域后立即全屏，按 \(model.shortcut.display) 返回。") : "请允许屏幕录制。画面只在本机显示，不会保存。") : model.note)
                    .font(.system(size:12)).foregroundStyle(model.note.isEmpty ? Color.primary.opacity(0.78) : Color.primary)
                    .multilineTextAlignment(.center).lineLimit(2).frame(height:46)
            }.padding(.horizontal,28).padding(.bottom,5)
        }.frame(width:700,height:470)
    }

    func row<Control: View>(_ symbol:String,_ title:String,_ hint:String,@ViewBuilder control:()->Control) -> some View {
        HStack(spacing:12) {
            Image(systemName:symbol).font(.system(size:19)).foregroundStyle(.primary.opacity(0.75)).frame(width:28)
            VStack(alignment:.leading,spacing:4) {
                Text(title).font(.system(size:15,weight:.medium))
                Text(hint).font(.system(size:12)).foregroundStyle(.primary.opacity(0.75)).fixedSize()
            }
            Spacer(minLength:4)
            control()
        }.frame(height:68)
    }
}
