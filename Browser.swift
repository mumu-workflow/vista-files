import SwiftUI
import Quartz
import QuickLook

struct Quick: NSViewRepresentable {
    let url:URL
    func makeNSView(context:Context)->QLPreviewView {QLPreviewView(frame:.zero,style:.normal)!}
    func updateNSView(_ v:QLPreviewView,context:Context){if (v.previewItem as? NSURL) != url as NSURL { v.previewItem=url as NSURL }}
}
struct Inspector:View {
    @ObservedObject var p:Pane
    @LocalState var total=""
    @EnvironmentObject var desk:Desk
    var body:some View {
        VStack(alignment:.leading,spacing:14){
            Label("信息预览",systemImage:"sidebar.right").font(.headline).foregroundStyle(.secondary)
            if p.picked.count==1,let e=p.files.first(where:{p.picked.contains($0.id)}){
                if e.dir {Image(systemName:"folder.fill").font(.system(size:76)).foregroundStyle(.blue.gradient).frame(maxWidth:.infinity,minHeight:150)}
                else {
                    FilePreview(url:e.id).id(e.id)
                    Button {desk.quickItem=e.id} label:{
                        Label("快速查看  空格键",systemImage:"arrow.up.left.and.arrow.down.right")
                    }
                }
                Text(e.name).lineLimit(2).font(.title3.bold()).textSelection(.enabled)
                Divider()
                LabeledContent("类型",value:e.kind)
                if !e.dir {LabeledContent("大小",value:sizeText(e.size))}
                else if total.isEmpty {
                    Button("计算文件夹大小"){
                        total="计算中…"
                        let path=e.id
                        DispatchQueue.global().async{
                            var n:Int64=0, partial=false
                            if let it=fm.enumerator(at:path,includingPropertiesForKeys:[.fileSizeKey,.isRegularFileKey],errorHandler:{_,_ in partial=true;return true}){
                                for case let u as URL in it {
                                    if let r=try? u.resourceValues(forKeys:[.fileSizeKey,.isRegularFileKey]) {if r.isRegularFile==true {n+=Int64(r.fileSize ?? 0)}}else{partial=true}
                                }
                            }else{partial=true}
                            let result=(partial ? "部分 · ":"")+sizeText(n)
                            DispatchQueue.main.async{if p.picked==[path]{total=result}}
                        }
                    }
                } else {LabeledContent("大小",value:total)}
                LabeledContent("修改",value:e.date.formatted(date:.numeric,time:.shortened))
                Divider()
                Text(e.id.path).lineLimit(3).truncationMode(.middle).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                Button("在访达中显示"){NSWorkspace.shared.activateFileViewerSelecting([e.id])}
            } else {
                Spacer()
                VStack(spacing:10){
                    Image(systemName:"doc.text.magnifyingglass").font(.largeTitle)
                    Text(p.picked.isEmpty ? "选择文件以预览":"已选 \(p.picked.count) 项")
                }.foregroundStyle(.secondary).frame(maxWidth:.infinity)
            }
            Spacer()
        }.padding(18).frame(width:300).background(.thinMaterial).onChange(of:p.picked){total=""}
    }
}
func tool(_ icon:String,_ title:String,_ action:@escaping ()->Void)->some View {
    Button(action:action){Image(systemName:icon).frame(width:23,height:24)}.buttonStyle(.borderless).help(title).accessibilityLabel(title)
}
struct Browser:View {
    @ObservedObject var p:Pane
    @EnvironmentObject var d:Desk
    let right:Bool
    @LocalState var address=""
    @LocalState var editing=false
    @FocusState var focused:Bool
    @LocalState var target=false
    var active:Bool {d.right==right}
    func open(){
        for u in p.picked {
            if Entry(u).dir {p.go(u);return}
            NSWorkspace.shared.open(u)
        }
    }
    var body:some View {
        VStack(spacing:0){
            HStack(spacing:4){
                tool("chevron.left","后退"){if let u=p.back.popLast(){p.next.append(p.path);p.go(u,false)}}.disabled(p.back.isEmpty)
                tool("chevron.right","前进"){if let u=p.next.popLast(){p.back.append(p.path);p.go(u,false)}}.disabled(p.next.isEmpty)
                tool("arrow.up","上一级"){p.go(p.path.deletingLastPathComponent())}.disabled(p.archives)
                if p.archives {
                    Label("压缩包",systemImage:"archivebox").font(.headline)
                    Spacer()
                } else if editing {
                    TextField("输入路径",text:$address).focused($focused).onSubmit{
                        let path=(address as NSString).expandingTildeInPath
                        let u=URL(fileURLWithPath:path,relativeTo:p.path).standardizedFileURL
                        var isDir:ObjCBool=false
                        if fm.fileExists(atPath:u.path,isDirectory:&isDir) && isDir.boolValue {p.go(u);editing=false}
                        else {d.message="找不到目录或无访问权限"}
                    }.onExitCommand{editing=false}
                }else{
                    Button{address=p.path.path;editing=true;DispatchQueue.main.async{focused=true}}label:{
                        HStack{Image(systemName:"folder.fill").foregroundStyle(Color.accentColor);Text(p.path.path).lineLimit(1).truncationMode(.head);Spacer()}
                            .padding(7).background(.quaternary.opacity(0.6),in:RoundedRectangle(cornerRadius:8))
                    }.buttonStyle(.plain).help("编辑路径")
                }
                tool("arrow.clockwise","刷新"){p.refresh()}
            }.padding(9)
            HStack{
                Image(systemName:"magnifyingglass").foregroundStyle(.secondary)
                TextField("筛选当前目录",text:$p.query).textFieldStyle(.plain)
                if !p.query.isEmpty {tool("xmark.circle.fill","清除"){p.query=""}}
                Spacer()
                tool(p.hidden ? "eye":"eye.slash","显示或隐藏隐藏文件"){p.hidden.toggle();p.refresh()}
                if !p.archives {tool("folder.badge.plus","新建文件夹"){d.right=right;d.name(true)}}
                tool("trash","移到废纸篓 ⌘⌫"){d.right=right;d.trash(p.picked,in:p)}.disabled(p.picked.isEmpty || d.busy)
            }.padding(.horizontal,16).padding(.bottom,8)
            Divider()
            if p.archives {
                Text(p.warning.isEmpty ? (p.loading ? "正在查找压缩包…":"下载、桌面和文稿 · 含子文件夹"):p.warning)
                    .font(.caption).foregroundStyle(.secondary).padding(6)
            }
            grid
            Divider()
            HStack{
                if p.loading {ProgressView().controlSize(.small)}
                Text("\(p.visible.count) 项")
                if !p.picked.isEmpty {Text("已选 \(p.picked.count) 项").foregroundStyle(Color.accentColor)}
                if active && !d.transferStatus.isEmpty {
                    Text(d.transferStatus).lineLimit(1).help(d.transferStatus)
                }
                Spacer()
                if let dest=right ? d.tabs[d.index] : d.other {
                    let copy = p.picked.count > 1 ? "批量复制" : "复制"
                    let move = p.picked.count > 1 ? "批量移动" : "移动"
                    Button(right ? "← \(copy)" : "\(copy) →"){d.transfer(Array(p.picked),dest.path,false)}
                        .disabled(p.picked.isEmpty || d.busy || dest.archives)
                    Button(right ? "← \(move)" : "\(move) →"){d.transfer(Array(p.picked),dest.path,true)}
                        .disabled(p.picked.isEmpty || d.busy || dest.archives)
                }else if !p.archives, let n=try? p.path.resourceValues(forKeys:[.volumeAvailableCapacityKey]).volumeAvailableCapacity {Text("可用 "+sizeText(Int64(n)))}
            }.font(.callout).foregroundStyle(.secondary).padding(.horizontal,14).frame(height:36)
        }.frame(minWidth:330)
        .overlay{if target || (active && d.other != nil){RoundedRectangle(cornerRadius:8).strokeBorder(Color.accentColor.opacity(0.65),lineWidth:2).allowsHitTesting(false)}}
        .simultaneousGesture(TapGesture().onEnded{d.right=right})
        .onChange(of:p.picked){if !p.picked.isEmpty {d.right=right}}
        .onChange(of:p.path){editing=false;d.save()}
        .onChange(of:p.query){p.picked=[]}
        .dropDestination(for:URL.self){urls,_ in
            guard !p.archives, urls.allSatisfy(\.isFileURL), !d.busy else{return false}
            d.transfer(urls,p.path,false);return true
        }isTargeted:{target=$0}
    }
    var grid:some View {
        Table(of:Entry.self,selection:$p.picked,sortOrder:$p.order){
            TableColumn("名称",value:\.name,comparator:.localizedStandard){ e in
                HStack(spacing:8){
                    Image(nsImage:NSWorkspace.shared.icon(forFile:e.id.path)).resizable().frame(width:23,height:23)
                    VStack(alignment:.leading,spacing:2){
                        Text(e.name).lineLimit(1).truncationMode(.middle)
                        if p.archives {Text(e.id.deletingLastPathComponent().path).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head)}
                    }.help(e.id.path)
                }.padding(.vertical,4).opacity(d.cut.contains(e.id) && d.stamp==NSPasteboard.general.changeCount ? 0.45:1).allowsHitTesting(false)
            }.width(min:130,ideal:320)
            TableColumn("大小",value:\.size){e in Text(e.dir ? "—":sizeText(e.size)).foregroundStyle(.secondary)}.width(76)
            TableColumn("修改时间",value:\.date){e in Text(e.date.formatted(date:.numeric,time:.shortened)).foregroundStyle(.secondary)}.width(142)
        } rows: {
            ForEach(p.visible){entry in TableRow(entry).draggable(entry.id)}
        }
        .alternatingRowBackgrounds(.disabled)
        .onKeyPress(.space){
            guard p.picked.count==1,let url=p.picked.first else{return .ignored}
            d.right=right
            d.quickItem=url
            return .handled
        }
        .contextMenu(forSelectionType:URL.self){ids in
            if !ids.isEmpty {
                Button("打开"){p.picked=ids;open()}
                if let u=ids.first,ids.count==1 {Button("快速查看"){d.quickItem=u}}
                if let u=ids.first,ids.count==1,Entry(u).dir {Button("在新标签页打开"){d.add(u)}}
                Divider()
                Button("复制"){d.right=right;p.picked=ids;d.clip(false)}
                Button("剪切"){d.right=right;p.picked=ids;d.clip(true)}
                Button("复制路径"){let b=NSPasteboard.general;b.clearContents();b.setString(ids.map(\.path).joined(separator:"\n"),forType:.string)}
                Button(ids.count>1 ? "批量重命名":"重命名"){d.right=right;p.picked=ids;d.name(false)}
                Button("在访达中显示"){NSWorkspace.shared.activateFileViewerSelecting(Array(ids))}
                Divider()
                Button("移到废纸篓"){d.right=right;d.trash(ids,in:p)}.disabled(d.busy)
            }
            if !p.archives {
                Button("粘贴到当前目录"){d.right=right;d.paste()}
                Button("新建文件夹"){d.right=right;d.name(true)}
            }
        }primaryAction:{ids in p.picked=ids;open()}
        .overlay{
            if !p.error.isEmpty {Text(p.error).padding()}
            else if !p.loading && p.visible.isEmpty {Text(p.query.isEmpty ? (p.archives ? "未找到压缩包":"空文件夹"):"没有匹配项").foregroundStyle(.secondary).allowsHitTesting(false)}
        }
    }
}
