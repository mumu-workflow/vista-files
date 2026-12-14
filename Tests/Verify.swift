import Foundation
@main struct Verify {
    static func main()throws{
        let root=URL(fileURLWithPath:fm.currentDirectoryPath).appendingPathComponent("build/test-"+UUID().uuidString)
        try fm.createDirectory(at:root,withIntermediateDirectories:true)
        defer{try? fm.removeItem(at:root)}
        let a=root.appendingPathComponent("原件.txt"), b=root.appendingPathComponent("副本.txt"), c=root.appendingPathComponent("移动.txt")
        let data=Data("Vista 中文样本".utf8)
        try data.write(to:a)
        let copy=Change(from:a,to:b,copy:true)
        try copy.run()
        let bytes=try Data(contentsOf:b)
        precondition(data==bytes)
        do{try copy.run();fatalError()}catch is Problem{}
        let change=Change(from:b,to:c,copy:false)
        try change.run()
        let r=try Receipt(change)
        precondition(!fm.fileExists(atPath:b.path))
        try r.undo()
        let restored=try Data(contentsOf:b)
        precondition(restored==data && !fm.fileExists(atPath:c.path))
        do{try Change(from:root,to:root.appendingPathComponent("递归"),copy:true).run();fatalError()}catch is Problem{}
        let list=try Entry.list(root)
        precondition(list.count==2)
        let pane=Pane(root)
        pane.files=list;pane.query="原件"
        precondition(pane.visible.map(\.id)==[a])
        let nested=root.appendingPathComponent("子目录.zip")
        try fm.createDirectory(at:nested,withIntermediateDirectories:false)
        let zip=nested.appendingPathComponent("Vista-test-"+UUID().uuidString+".ZIP")
        let rar=root.appendingPathComponent("演示.rar")
        let tar=root.appendingPathComponent("演示.tar.gz")
        for url in [zip,rar,tar,root.appendingPathComponent(".hidden.7z")] {try data.write(to:url)}
        let scan=Archives.scan([root],hidden:false,task:Progress(totalUnitCount:1))
        precondition(scan.1.isEmpty && Set(scan.0.map(\.id))==[zip,rar,tar])
        precondition(Archives.scan([root],hidden:true,task:Progress(totalUnitCount:1)).0.count==4)
        print("PASS archive discovery, nested paths, uppercase, hidden, ignore directories")
        if CommandLine.arguments.contains("--trash") {
            guard let dest=try Trash.send(zip) else{throw Problem("系统未返回废纸篓路径")}
            precondition(!fm.fileExists(atPath:zip.path))
            print("trash destination",dest.deletingLastPathComponent().lastPathComponent)
            let undo=try Receipt(Change(from:zip,to:dest,copy:false))
            try undo.undo()
            let check=try Data(contentsOf:zip)
            precondition(check==data && !fm.fileExists(atPath:dest.path))
            print("PASS trash and restore, content matches")
        }
        print("PASS copy, collision, move, undo move, recursion guard, listing, filter")
    }
}
