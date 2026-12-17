import SwiftUI

let fm = FileManager.default
let home = fm.homeDirectoryForCurrentUser
func sizeText(_ n:Int64) -> String { ByteCountFormatter.string(fromByteCount:n,countStyle:.file) }
struct Entry: Identifiable {
    let id:URL
    let dir:Bool
    let name:String
    let date:Date
    let size:Int64
    let kind:String
    init(_ u:URL) {
        id=u
        let r=try? u.resourceValues(forKeys: [.isDirectoryKey,.isPackageKey,.contentModificationDateKey,.fileSizeKey,.localizedTypeDescriptionKey])
        dir=r?.isDirectory == true && r?.isPackage != true
        name=u.lastPathComponent
        date=r?.contentModificationDate ?? .distantPast
        size=Int64(r?.fileSize ?? 0)
        kind=r?.localizedTypeDescription ?? "文件"
    }
    static func list(_ u:URL,_ hidden:Bool=false)throws->[Entry] {
        try fm.contentsOfDirectory(at:u,includingPropertiesForKeys:[.isDirectoryKey,.isPackageKey,.contentModificationDateKey,.fileSizeKey,.localizedTypeDescriptionKey],options:hidden ? [] : [.skipsHiddenFiles]).map(Entry.init).sorted {
            if $0.dir != $1.dir {return $0.dir}
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }
}
final class Pane: ObservableObject, Identifiable {
    let id=UUID()
    @Published var path:URL
    @Published var files=[Entry]()
    @Published var picked=Set<URL>()
    @Published var query=""
    @Published var hidden=false
    @Published var error=""
    @Published var loading=false
    @Published var order=[KeyPathComparator(\Entry.name,comparator:.localizedStandard)]
    var back=[URL](), next=[URL]()
    @Published var warning=""
    var scanTask:Progress?
    var ticket=UUID()
    var visible:[Entry] {
        let a=files.filter {query.isEmpty || $0.name.localizedStandardContains(query)}.sorted(using:order)
        return a.filter(\.dir)+a.filter{!$0.dir}
    }
    init(_ u:URL){path=u; refresh()}
    func go(_ u:URL,_ record:Bool=true){
        if record && path != u {back.append(path); next=[]}
        path=u; query=""; picked=[]; files=[]; refresh()
    }
    func refresh(){
        let u=path, h=hidden, token=UUID()
        ticket=token; loading=true; error=""; warning=""
        scanTask?.cancel()
        if archives {
            let task=Progress(totalUnitCount:1)
            scanTask=task
            DispatchQueue.global(qos:.userInitiated).async {
                let result=Archives.scan(Archives.roots,hidden:h,task:task)
                DispatchQueue.main.async {
                    guard self.ticket==token else{return}
                    self.loading=false; self.files=result.0; self.warning=result.1
                    self.picked.formIntersection(result.0.map(\.id))
                }
            }
            return
        }
        DispatchQueue.global(qos:.userInitiated).async {
            let result=Result {try Entry.list(u,h)}
            DispatchQueue.main.async {
                guard self.ticket==token else{return}
                self.loading=false
                switch result {
                case .success(let a): self.files=a; self.picked.formIntersection(a.map(\.id))
                case .failure(let e): self.files=[];self.picked=[]; self.error=e.localizedDescription
                }
            }
        }
    }
}
struct Problem: LocalizedError {
    let errorDescription:String?
    init(_ message:String){errorDescription=message}
}
struct Change {
    let from:URL, to:URL
    let copy:Bool
    func run()throws {
        guard !fm.fileExists(atPath:to.path) else {throw Problem("已存在「"+to.lastPathComponent+"」，未覆盖。")}
        let a=from.resolvingSymlinksInPath().standardizedFileURL.path
        let b=to.deletingLastPathComponent().resolvingSymlinksInPath().standardizedFileURL.path
        guard a != b && !b.hasPrefix(a == "/" ? "/" : a+"/") else {throw Problem("不能放入自身或子目录。")}
        if copy {try fm.copyItem(at:from,to:to)}
        else {try fm.moveItem(at:from,to:to)}
    }
}
struct Receipt {
    let change:Change
    let identity:NSNumber
    init(_ c:Change)throws{
        change=c
        guard let n=try fm.attributesOfItem(atPath:c.to.path)[.systemFileNumber] as? NSNumber else {throw Problem("无法记录撤销信息")}
        identity=n
    }
    func undo()throws {
        guard try fm.attributesOfItem(atPath:change.to.path)[.systemFileNumber] as? NSNumber == identity else {throw Problem("目标已经被替换，停止撤销。")}
        if change.copy {try fm.trashItem(at:change.to,resultingItemURL:nil)}
        else {try Change(from:change.to,to:change.from,copy:false).run()}
    }
}
final class Desk:ObservableObject {
    @Published var tabs:[Pane]
    @Published var index=0
    @Published var other:Pane?
    @Published var right=false
    @Published var preview=true
    @Published var quickItem:URL?
    @Published var message=""
    @Published var transferStatus=""
    @Published var busy=false
    @Published var history=[[Receipt]]()
    var cut=[URL]()
    var stamp = -1
    var current:Pane {right ? other ?? tabs[index] : tabs[index]}
    init(){
        let paths=UserDefaults.standard.stringArray(forKey:"tabs") ?? []
        tabs=paths.compactMap{path in
            if path==Archives.url.absoluteString {return Pane(Archives.url)}
            return fm.fileExists(atPath:path) ? Pane(URL(fileURLWithPath:path)):nil
        }
        if tabs.isEmpty {tabs=[Pane(home)]}
    }
    func save(){UserDefaults.standard.set(tabs.map{$0.archives ? Archives.url.absoluteString:$0.path.path},forKey:"tabs")}
    func add(_ url:URL){tabs.append(Pane(url));index=tabs.count-1;right=false;save()}
    func split(){right=false; other = other == nil ? Pane(current.path) : nil}
    func refresh(){(tabs + [other].compactMap{$0}).forEach{$0.refresh()}}
    func clip(_ move:Bool){
        let urls=Array(current.picked)
        guard !urls.isEmpty else{return}
        let pb=NSPasteboard.general
        pb.clearContents();pb.writeObjects(urls as [NSURL])
        cut=move ? urls : [];stamp=pb.changeCount;objectWillChange.send()
    }
    func paste(_ forceMove:Bool=false){
        let pb=NSPasteboard.general
        guard let urls=pb.readObjects(forClasses:[NSURL.self],options:[.urlReadingFileURLsOnly:true]) as? [URL] else{return}
        transfer(urls,current.path,forceMove || (stamp==pb.changeCount && !cut.isEmpty))
    }
    func transfer(_ urls:[URL],_ dest:URL,_ move:Bool){
        guard !busy, !urls.isEmpty else { return }
        busy = true
        transferStatus = ""
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome = Result { try TransferPlan(urls, to: dest, move: move).execute() }
            DispatchQueue.main.async {
                self.busy = false
                switch outcome {
                case .failure(let error):
                    self.message = "未执行任何项目。\n" + error.localizedDescription
                case .success(let result):
                    if result.completed > 0 {
                        if result.allUndoable { self.history.append(result.receipts) }
                        if move {
                            let moved = Set(result.receipts.map { $0.change.from })
                            self.cut.removeAll(where: moved.contains)
                        }
                    }
                    if !result.allUndoable { self.history.removeAll() }
                    let verb = move ? "移动" : "复制"
                    self.transferStatus = "已\(verb) \(result.completed) 项"
                    if let failure = result.failureMessage {
                        self.message = failure + (result.allUndoable ? "" : "\n部分已完成的项目无法记录撤销信息。")
                    } else if !result.allUndoable {
                        self.message = self.transferStatus + "。部分已完成的项目无法记录撤销信息。"
                    }
                    self.refresh()
                }
            }
        }
    }
    func perform(_ changes:[Change]){
        guard !busy && !changes.isEmpty else{return}
        busy=true
        DispatchQueue.global(qos:.userInitiated).async {
            var done=[Receipt](), failure=""
            do {for c in changes {try c.run();done.append(try Receipt(c))}}
            catch {failure=error.localizedDescription}
            DispatchQueue.main.async { [done,failure] in
                if !done.isEmpty {self.history.append(done);self.cut=[]}
                self.busy=false;self.refresh()
                if !failure.isEmpty {self.message="已完成 \(done.count) 项。"+failure}
            }
        }
    }
    func undo(){
        guard !busy, let batch=history.last else{return}
        let alert=NSAlert()
        alert.messageText="撤销最近的 \(batch.count) 项操作？"
        alert.informativeText=(batch.first?.change.copy == true ? "副本及其后续修改将移入废纸篓。\n":"将移回原位置。\n")+batch.prefix(5).map{$0.change.to.path}.joined(separator:"\n")
        alert.addButton(withTitle:"取消");alert.addButton(withTitle:"撤销")
        guard alert.runModal() == .alertSecondButtonReturn else{return}
        busy=true
        DispatchQueue.global().async{
            var left=batch, failure=""
            do{while let r=left.last {try r.undo();left.removeLast()}}catch{failure=error.localizedDescription}
            DispatchQueue.main.async{[left,failure] in
                self.history.removeLast();if !left.isEmpty {self.history.append(left)}
                self.busy=false;self.message=failure;self.refresh()
            }
        }
    }
    func name(_ new:Bool){
        let p=current, urls=p.picked.sorted{$0.path.localizedStandardCompare($1.path) == .orderedAscending}
        if new && p.archives {message="请先打开一个实际文件夹。";return}
        guard !busy && (new || !urls.isEmpty) else{return}
        let alert=NSAlert()
        alert.messageText=new ? "新建文件夹" : urls.count>1 ? "批量重命名 · 前缀 + 序号，保留扩展名" : "重命名"
        let field=NSTextField(frame:NSRect(x:0,y:0,width:320,height:26))
        field.stringValue=new ? "未命名文件夹" : urls.count>1 ? "文件" : urls[0].lastPathComponent
        alert.accessoryView=field;alert.window.initialFirstResponder=field
        alert.addButton(withTitle:"确定");alert.addButton(withTitle:"取消")
        guard alert.runModal() == .alertFirstButtonReturn else{return}
        let s=field.stringValue
        guard !["",".",".."].contains(s), !s.contains("/") else{message="名称无效";return}
        if new {
            do {try fm.createDirectory(at:p.path.appendingPathComponent(s),withIntermediateDirectories:false); refresh()}catch{message=error.localizedDescription}
        }else{
            perform(urls.enumerated().map{i,u in
                let ext=Entry(u).dir || u.pathExtension.isEmpty ? "" : "."+u.pathExtension
                let name=urls.count>1 ? s+String(format:"-%03d",i+1)+ext : s
                return Change(from:u,to:u.deletingLastPathComponent().appendingPathComponent(name),copy:false)
            }.filter{$0.from.path != $0.to.path})
        }
    }
}

typealias LocalState<T> = SwiftUI.State<T>

enum Archives {
    static let url = URL(string:"vista://archives")!
    static let roots = ["Downloads","Desktop","Documents"].map{home.appendingPathComponent($0)}
    static let formats:Set<String> = ["zip","rar","7z","tar","gz","bz2","xz","tgz","tbz","tbz2","txz","zst","lz","lzma","lz4","cab","sit","sitx","zipx","z","br","tzst"]
    static func scan(_ dirs:[URL], hidden:Bool, task:Progress) -> ([Entry],String) {
        var files=[Entry](), incomplete=false
        let options:FileManager.DirectoryEnumerationOptions = hidden ? [.skipsPackageDescendants] : [.skipsPackageDescendants,.skipsHiddenFiles]
        for root in dirs {
            guard let walker=fm.enumerator(at:root,includingPropertiesForKeys:[],options:options,errorHandler:{_,_ in incomplete=true;return true}) else {incomplete=true;continue}
            for case let u as URL in walker {
                if task.isCancelled {return ([],"")}
                guard formats.contains(u.pathExtension.lowercased()),
                      (try? u.resourceValues(forKeys:[.isRegularFileKey]).isRegularFile)==true else{continue}
                files.append(Entry(u))
            }
        }
        return (files,incomplete ? "部分目录无法读取，结果可能不完整":"")
    }
}
extension Pane {
    var archives:Bool {path==Archives.url}
    var title:String {archives ? "压缩包":path.lastPathComponent}
}
enum Trash {
    static func send(_ url:URL)throws -> URL? {
        guard url.isFileURL, url.standardizedFileURL.path != "/" else {throw Problem("无效文件路径")}
        var result:NSURL?
        try fm.trashItem(at:url,resultingItemURL:&result)
        return result as URL?
    }
}
extension Desk {
    func trash(_ ids:Set<URL>, in pane:Pane) {
        let urls=ids.sorted{$0.path < $1.path}
        guard !busy, !urls.isEmpty, ids.isSubset(of:Set(pane.visible.map(\.id))) else{return}
        let alert=NSAlert()
        alert.messageText="将选中的 \(urls.count) 项移到废纸篓？"
        alert.informativeText=urls.prefix(6).map(\.path).joined(separator:"\n") +
            (urls.count>6 ? "\n另有 \(urls.count-6) 项":"") + "\n\n可从系统废纸篓恢复。不支持废纸篓时会停止操作。"
        alert.addButton(withTitle:"取消")
        alert.addButton(withTitle:"移到废纸篓")
        guard alert.runModal() == .alertSecondButtonReturn else{return}
        busy=true
        DispatchQueue.global(qos:.userInitiated).async {
            var count=0, failure="", undoable=[Receipt]()
            for url in urls {
                do {
                    let target=try Trash.send(url)
                    count+=1
                    if let target,let receipt=try? Receipt(Change(from:url,to:target,copy:false)) {
                        undoable.append(receipt)
                    }
                }catch{
                    failure="已移到废纸篓 \(count) 项。操作停止于「\(url.lastPathComponent)」。\n"+error.localizedDescription
                    break
                }
            }
            DispatchQueue.main.async { [count,failure,undoable] in
                if count>0 {
                    self.cut=[]
                    pane.picked.subtract(urls.prefix(count))
                    if undoable.count==count {self.history.append(undoable)}
                    else {self.history.removeAll()}
                }
                self.busy=false
                self.message=failure
                self.refresh()
            }
        }
    }
}
