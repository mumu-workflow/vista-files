import SwiftUI
import QuickLook
struct Branch:View {
    let url:URL, title:String, symbol:String
    @ObservedObject var p:Pane
    @LocalState var expanded=false
    @LocalState var children=[Entry]()
    @LocalState var note=""
    var body:some View {
        VStack(alignment:.leading,spacing:1){
            HStack(spacing:6){
                Button{expanded.toggle();if expanded {
                    note="读取中…"
                    DispatchQueue.global().async {
                        let items=try? Entry.list(url).filter(\.dir)
                        DispatchQueue.main.async{children=items ?? [];note=items==nil ? "无法访问" : children.isEmpty ? "无子目录":""}
                    }
                }}label:{Image(systemName:expanded ? "chevron.down":"chevron.right").font(.system(size:10,weight:.semibold)).foregroundStyle(.secondary).frame(width:12,height:22)}.buttonStyle(.plain)
                Button{p.go(url)}label:{
                    HStack(spacing:8){
                        Image(systemName:symbol).foregroundStyle(Color.accentColor).frame(width:18)
                        Text(title).lineLimit(1);Spacer(minLength:0)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain)
            }.padding(5).background(p.path.path==url.path ? Color.accentColor.opacity(0.14):.clear,in:RoundedRectangle(cornerRadius:7))
            if expanded {
                if !note.isEmpty {Text(note).font(.caption).foregroundStyle(.secondary).padding(.leading,26)}
                ForEach(children){e in Branch(url:e.id,title:e.name,symbol:"folder",p:p).padding(.leading,13)}
            }
        }
    }
}
struct TabLabel:View {
    @ObservedObject var p:Pane
    var body:some View {Label(p.title,systemImage:p.archives ? "archivebox":"folder").lineLimit(1).help(p.archives ? "压缩包":p.path.path)}
}
struct ArchiveLink:View {
    @ObservedObject var p:Pane
    var body:some View {
        Button{p.go(Archives.url)}label:{
            HStack(spacing:8){
                Image(systemName:"archivebox").foregroundStyle(Color.accentColor).frame(width:18)
                Text("压缩包");Spacer()
            }.padding(.leading,23).frame(height:32).contentShape(Rectangle())
        }.buttonStyle(.plain).background(p.archives ? Color.accentColor.opacity(0.14):.clear,in:RoundedRectangle(cornerRadius:7))
        .help("查看下载、桌面和文稿中的压缩文件")
    }
}
struct MainView:View {
    @EnvironmentObject var d:Desk
    @LocalState var sidebar=true
    @LocalState var volumes=[URL]()
    let places=[("","个人目录","house"),("Desktop","桌面","desktopcomputer"),("Downloads","下载","arrow.down.circle"),("Documents","文稿","doc.text"),("Pictures","图片","photo"),("Music","音乐","music.note"),("Movies","影片","film")]
    func mounts(){volumes=fm.mountedVolumeURLs(includingResourceValuesForKeys:nil,options:[.skipHiddenVolumes]) ?? []}
    var side:some View {
        ScrollView{
            VStack(alignment:.leading,spacing:2){
                Text("常用位置").font(.caption.bold()).foregroundStyle(.secondary).padding(9)
                ForEach(places,id:\.0){a in Branch(url:a.0.isEmpty ? home:home.appendingPathComponent(a.0),title:a.1,symbol:a.2,p:d.current)}
                ArchiveLink(p:d.current)
                Text("设备与位置").font(.caption.bold()).foregroundStyle(.secondary).padding(9).padding(.top,14)
                Branch(url:URL(fileURLWithPath:"/Applications"),title:"应用程序",symbol:"square.grid.2x2",p:d.current)
                ForEach(volumes,id:\.self){u in Branch(url:u,title:fm.displayName(atPath:u.path),symbol:"externaldrive",p:d.current)}
            }.padding(10)
        }.frame(width:184).background(.thinMaterial).onAppear{mounts()}
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for:NSWorkspace.didMountNotification)){_ in mounts()}
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for:NSWorkspace.didUnmountNotification)){_ in mounts()}
    }
    var body:some View {
        HStack(spacing:0){
            if sidebar {side;Divider()}
            VStack(spacing:0){
                HStack{
                    ScrollView(.horizontal,showsIndicators:false){
                        HStack{
                            ForEach(Array(d.tabs.enumerated()),id:\.element.id){i,p in
                                HStack{
                                    Button{d.index=i;d.right=false}label:{TabLabel(p:p)}.buttonStyle(.plain)
                                    if d.tabs.count>1 {
                                        Button{d.tabs.remove(at:i);if i<=d.index {d.index=max(0,d.index-1)};d.save()}label:{Image(systemName:"xmark").font(.caption2)}.buttonStyle(.plain)
                                    }
                                }.padding(.horizontal,12).frame(height:29).background(i==d.index ? Color.accentColor.opacity(0.14):.clear,in:Capsule())
                            }
                        }
                    }
                    tool("plus","新建标签页"){d.add(d.current.path)}
                }.padding(.horizontal,12).frame(height:43)
                Divider()
                HSplitView{
                    Browser(p:d.tabs[d.index],right:false).id(d.tabs[d.index].id)
                    if let b=d.other {Browser(p:b,right:true)}
                }
            }
            if d.preview {Divider();Inspector(p:d.current)}
        }.frame(minWidth:d.other==nil ? 860:1160,minHeight:510)
        .quickLookPreview($d.quickItem)
        .toolbar{
            ToolbarItem(placement:.navigation){tool("sidebar.left","侧边栏"){sidebar.toggle()}}
            ToolbarItemGroup{
                if d.busy {ProgressView().controlSize(.small)}
                tool("arrow.uturn.backward","撤销文件操作"){d.undo()}.disabled(d.history.isEmpty || d.busy)
                tool("square.split.2x1"+(d.other==nil ? "":".fill"),"切换双栏"){d.split();if d.other != nil {d.preview=false}}
                tool("sidebar.right","切换预览"){d.preview.toggle()}
            }
        }
        .alert("文件操作提示",isPresented:Binding(get:{!d.message.isEmpty},set:{if !$0 {d.message=""}})){Button("好"){d.message=""}}message:{Text(d.message)}
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)){_ in d.refresh()}
    }
}
class Delegate:NSObject,NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification:Notification){
        NSApp.setActivationPolicy(.regular);NSApp.activate(ignoringOtherApps:true)
    }
}
@main struct Vista:App {
    @NSApplicationDelegateAdaptor(Delegate.self) var delegate
    @StateObject var d=Desk()
    var body:some Scene{
        Window("Vista",id:"main"){
            MainView().environmentObject(d).tint(Color(red:0.04,green:0.52,blue:0.62))
        }.defaultSize(width:1180,height:720).commands{
            CommandGroup(after:.newItem){
                Button("新建标签页"){d.add(d.current.path)}.keyboardShortcut("t")
                Button("新建文件夹"){d.name(true)}.keyboardShortcut("n",modifiers:[.command,.shift])
                Button("移到废纸篓"){
                    guard !(NSApp.keyWindow?.firstResponder is NSTextView) else{return}
                    d.trash(d.current.picked,in:d.current)
                }.keyboardShortcut(.delete,modifiers:.command)
                Button("刷新"){d.current.refresh()}.keyboardShortcut("r")
                Button("切换双栏"){d.split();if d.other != nil {d.preview=false}}.keyboardShortcut("2")
                Button("信息预览"){d.preview.toggle()}.keyboardShortcut("i")
            }
            CommandGroup(replacing:.pasteboard){
                Button("剪切"){edit(#selector(NSText.cut(_:))){d.clip(true)}}.keyboardShortcut("x")
                Button("复制"){edit(#selector(NSText.copy(_:))){d.clip(false)}}.keyboardShortcut("c")
                Button("粘贴"){edit(#selector(NSText.paste(_:))){d.paste()}}.keyboardShortcut("v")
                Button("移动到此处"){d.paste(true)}.keyboardShortcut("v",modifiers:[.option,.command])
                Button("全选"){edit(#selector(NSText.selectAll(_:))){d.current.picked=Set(d.current.visible.map(\.id))}}.keyboardShortcut("a")
            }
            CommandGroup(replacing:.undoRedo){
                Button("撤销"){if let v=NSApp.keyWindow?.firstResponder as? NSTextView {v.undoManager?.undo()}else{d.undo()}}.keyboardShortcut("z")
            }
        }
    }
    func edit(_ action:Selector,_ fallback:()->Void){
        if let v=NSApp.keyWindow?.firstResponder as? NSTextView {NSApp.sendAction(action,to:v,from:nil)}else{fallback()}
    }
}
