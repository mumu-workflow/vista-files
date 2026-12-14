import Cocoa
import PDFKit
@main struct Check {
    static func main()throws {
        let path=URL(fileURLWithPath:fm.currentDirectoryPath).appendingPathComponent("build/PreviewCheck")
        try fm.createDirectory(at:path.appendingPathComponent("Folder"),withIntermediateDirectories:true)
        let img=NSImage(size:NSSize(width:480,height:320))
        img.lockFocus()
        NSColor.systemTeal.setFill()
        NSRect(x:0,y:0,width:480,height:320).fill()
        ("Vista  •  123" as NSString).draw(at:NSPoint(x:88,y:130),withAttributes:[.font:NSFont.systemFont(ofSize:50),.foregroundColor:NSColor.white])
        img.unlockFocus()
        let image=path.appendingPathComponent("Image.png")
        try NSBitmapImageRep(data:img.tiffRepresentation!)!.representation(using:.png,properties:[:])!.write(to:image)
        let pdf=PDFDocument()
        pdf.insert(PDFPage(image:img)!,at:0)
        let document=path.appendingPathComponent("Document.pdf")
        precondition(pdf.write(to:document))
        let text=path.appendingPathComponent("Note.txt")
        try "Vista 文档预览示例".write(to:text,atomically:true,encoding:.utf8)
        guard case .document(let doc)=PreviewContent.read(document),doc.pageCount==1,
              case .image(let bitmap)=PreviewContent.read(image), bitmap.width>0,
              case .text(let str)=PreviewContent.read(text),str=="Vista 文档预览示例" else{fatalError()}
        print("PASS PNG, PDF, UTF-8 text")
    }
}
