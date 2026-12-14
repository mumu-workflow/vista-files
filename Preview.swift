import SwiftUI
import PDFKit
import ImageIO
import UniformTypeIdentifiers

private struct PDFPreview:NSViewRepresentable {
    let document:PDFDocument
    func makeNSView(context:Context)->PDFView {
        let v=PDFView()
        v.displayMode = .singlePageContinuous
        v.autoScales=true
        return v
    }
    func updateNSView(_ v:PDFView,context:Context){
        if v.document !== document {v.document=document;v.autoScales=true}
    }
}

enum PreviewContent {
    case loading, image(CGImage), document(PDFDocument), text(String), system
    static func read(_ url:URL)->Self {
        let type=(try? url.resourceValues(forKeys:[.contentTypeKey]))?.contentType ?? UTType(filenameExtension:url.pathExtension)
        if type?.conforms(to:.image)==true,
           let source=CGImageSourceCreateWithURL(url as CFURL,nil) {
            let options:[CFString:Any]=[kCGImageSourceCreateThumbnailFromImageAlways:true,
                kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:1024,
                kCGImageSourceShouldCacheImmediately:true]
            if let img=CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary) {return .image(img)}
        }
        if type?.conforms(to:.pdf)==true,let doc=PDFDocument(url:url),!doc.isLocked {return .document(doc)}
        if type?.conforms(to:.plainText)==true,let file=try? FileHandle(forReadingFrom:url){
            defer {try? file.close()}
            if let data=try? file.read(upToCount:65537), !data.contains(0) {
                return .text(String(decoding:data.prefix(65536),as:UTF8.self)+(data.count>65536 ? "\n… 仅显示开头部分":""))
            }
        }
        return .system
    }
}
struct FilePreview:View {
    let url:URL
    @LocalState private var content=PreviewContent.loading
    var body:some View {
        Group {
            switch content {
            case .loading: ProgressView().controlSize(.small)
            case .image(let img):
                Image(decorative:img,scale:1).resizable().scaledToFit().accessibilityLabel("图片预览")
            case .document(let pdf): PDFPreview(document:pdf)
            case .text(let str):
                ScrollView {Text(str).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading).padding(10)}
            case .system: Quick(url:url)
            }
        }.frame(maxWidth:.infinity,minHeight:140,maxHeight:370)
        .background(.background,in:RoundedRectangle(cornerRadius:9))
        .clipShape(RoundedRectangle(cornerRadius:9))
        .task(id:url){
            let result=await Task.detached(priority:.userInitiated){ PreviewContent.read(url) }.value
            if !Task.isCancelled {content=result}
        }
    }
}
