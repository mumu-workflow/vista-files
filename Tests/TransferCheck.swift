import Foundation

@main struct TransferCheck {
    static func main() throws {
        let root = fm.temporaryDirectory.appendingPathComponent("Vista-transfer-" + UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        func folder(_ path: String) throws -> URL {
            let dir = root.appendingPathComponent(path, isDirectory: true)
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            return dir
        }
        func file(_ base: URL, _ name: String, _ text: String = "source") throws -> URL {
            let url = base.appendingPathComponent(name)
            try Data(text.utf8).write(to: url)
            return url
        }
        func contents(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }
        func expectRejection(_ fragment: String, _ action: () throws -> TransferPlan) {
            do { _ = try action(); fatalError("Expected rejection: " + fragment) }
            catch { precondition(error.localizedDescription.contains(fragment), error.localizedDescription) }
        }

        let left = try folder("left"), right = try folder("right")
        let a = try file(left, "a.txt", "alpha"), b = try file(left, "b.txt", "beta")
        let tree = try folder("left/sub"), branch = try folder("left/sub/inside")
        _ = try file(branch, ".hidden", "nested")
        let c = try file(try folder("second"), "c.txt", "gamma")

        let results = try TransferPlan([b, tree, a], to: right, move: false).execute()
        precondition(results.completed == 3 && results.allUndoable && results.failureMessage == nil)
        let copied = try contents(right.appendingPathComponent("a.txt"))
        let nested = try contents(right.appendingPathComponent("sub/inside/.hidden"))
        precondition(copied == "alpha" && nested == "nested" && fm.fileExists(atPath: a.path))
        let moving = try folder("moving")
        let moved = try TransferPlan([a, b], to: moving, move: true).execute()
        precondition(moved.completed == 2 && moved.allUndoable && !fm.fileExists(atPath: a.path))
        try moved.receipts.reversed().forEach { try $0.undo() }
        precondition(fm.fileExists(atPath: a.path) && fm.fileExists(atPath: b.path))

        let conflict = try folder("conflict")
        let existing = try file(conflict, "b.txt", "keep")
        for move in [false, true] {
            expectRejection("已存在") { try TransferPlan([a, b], to: conflict, move: move) }
            let kept = try contents(existing)
            precondition(kept == "keep" && fm.fileExists(atPath: a.path)
                         && !fm.fileExists(atPath: conflict.appendingPathComponent("a.txt").path))
        }
        expectRejection("找不到源项目") {
            try TransferPlan([a, left.appendingPathComponent("z-missing")], to: conflict, move: true)
        }
        expectRejection("不是文件夹") { try TransferPlan([a], to: existing, move: false) }
        expectRejection("实际文件夹") { try TransferPlan([a], to: URL(string: "vista://archives")!, move: false) }
        expectRejection("已存在") { try TransferPlan([a], to: left, move: true) }
        expectRejection("自身") { try TransferPlan([tree], to: tree, move: false) }
        expectRejection("子目录") { try TransferPlan([tree], to: branch, move: true) }
        let alias = root.appendingPathComponent("alias-to-branch")
        try fm.createSymbolicLink(at: alias, withDestinationURL: branch)
        expectRejection("子目录") { try TransferPlan([tree], to: alias, move: false) }
        expectRejection("其中的项目") {
            try TransferPlan([tree, branch.appendingPathComponent(".hidden")], to: conflict, move: true)
        }
        let same = try file(try folder("second"), "a.txt")
        expectRejection("名称重复") { try TransferPlan([a, same], to: conflict, move: false) }
        let caseName = try file(try folder("third"), "a.TXT")
        precondition(TransferPlan.nameKey("a.TXT", caseSensitive: true) != TransferPlan.nameKey("a.txt", caseSensitive: true))
        precondition(TransferPlan.nameKey("a.TXT", caseSensitive: false) == TransferPlan.nameKey("a.txt", caseSensitive: false))
        precondition(TransferPlan.nameKey("É", caseSensitive: false) == TransferPlan.nameKey("e\u{301}", caseSensitive: false))
        let volume = try conflict.resourceValues(forKeys: [.volumeSupportsCaseSensitiveNamesKey])
        if volume.volumeSupportsCaseSensitiveNames == true {
            let plan = try TransferPlan([a, caseName], to: conflict, move: false)
            precondition(plan.execute().completed == 2)
        } else {
            expectRejection("名称重复") { try TransferPlan([a, caseName], to: conflict, move: false) }
            precondition(!fm.fileExists(atPath: conflict.appendingPathComponent("a.txt").path))
        }

        let links = try folder("links")
        let dangling = links.appendingPathComponent("b.txt")
        try fm.createSymbolicLink(at: dangling, withDestinationURL: root.appendingPathComponent("missing"))
        expectRejection("已存在") { try TransferPlan([a, b], to: links, move: false) }
        let destOfLink = try fm.destinationOfSymbolicLink(atPath: dangling.path)
        precondition(destOfLink.hasSuffix("/missing") && !fm.fileExists(atPath: links.appendingPathComponent("a.txt").path))
        let linkCopies = try folder("copies-of-links")
        let copiedLink = try TransferPlan([dangling], to: linkCopies, move: false).execute()
        let copiedLinkTarget = try fm.destinationOfSymbolicLink(atPath: linkCopies.appendingPathComponent("b.txt").path)
        precondition(copiedLink.completed == 1 && copiedLinkTarget == destOfLink)

        let partialDir = try folder("partial")
        let cForPartial = try file(left, "c.txt", "gamma")
        let partialPlan = try TransferPlan([cForPartial, b, a], to: partialDir, move: true)
        let late = try file(partialDir, "b.txt", "late arrival")
        let partial = partialPlan.execute()
        precondition(partial.completed == 1 && partial.allUndoable && partial.failed?.from == b)
        precondition(partial.remaining.map(\.from) == [cForPartial] && !partial.mayHaveChanged)
        precondition(partial.failureMessage?.contains("后续 1 项未执行") == true)
        let unchangedLate = try contents(late)
        precondition(unchangedLate == "late arrival" && !fm.fileExists(atPath: a.path)
                     && fm.fileExists(atPath: b.path) && fm.fileExists(atPath: cForPartial.path))
        try partial.receipts[0].undo()
        precondition(fm.fileExists(atPath: a.path))

        let replacedSource = try file(left, "replace.txt")
        let replacedPlan = try TransferPlan([replacedSource], to: partialDir, move: false)
        try fm.moveItem(at: replacedSource, to: left.appendingPathComponent("old-replace.txt"))
        _ = try file(left, "replace.txt", "new inode")
        let rejectedSource = replacedPlan.execute()
        precondition(rejectedSource.completed == 0 && rejectedSource.failed?.from == replacedSource
                     && !fm.fileExists(atPath: partialDir.appendingPathComponent("replace.txt").path))

        let replacedDest = try folder("original-target")
        let destinationPlan = try TransferPlan([c], to: replacedDest, move: false)
        try fm.moveItem(at: replacedDest, to: root.appendingPathComponent("relocated-target"))
        _ = try folder("original-target")
        let rejectedDestination = destinationPlan.execute()
        precondition(rejectedDestination.completed == 0 && rejectedDestination.failed?.from == c)

        // A permissions error below a source root is observable only once the copy starts.
        let unreadable = try folder("left/block/nested")
        _ = try file(unreadable, "private-sample")
        let target = try folder("disk-failure")
        try fm.setAttributes([.posixPermissions: 0], ofItemAtPath: unreadable.path)
        defer { try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: unreadable.path) }
        let blockedRead: Bool
        do { _ = try fm.contentsOfDirectory(atPath: unreadable.path); blockedRead = false }
        catch { blockedRead = true }
        if blockedRead {
            let block = unreadable.deletingLastPathComponent()
            let actualError = try TransferPlan([a, block, cForPartial], to: target, move: false).execute()
            precondition(actualError.completed == 1 && actualError.failed?.from == block
                         && actualError.remaining.map(\.from) == [cForPartial] && actualError.mayHaveChanged)
            precondition(actualError.failureMessage?.contains("可能已完成部分操作") == true)
            precondition(!fm.fileExists(atPath: target.appendingPathComponent("c.txt").path))
            print("PASS real copy error after first item, current item unconfirmed and remaining item untouched")
        } else {
            print("SKIP actual permissions failure: test account can read mode 000")
        }

        print("PASS batch copy/move, nested and hidden data, undo and scoped no-overwrite")
        print("PASS atomic preflight: missing paths, type, duplicate names/case, recursion, dangling links")
        print("PASS partial outcome and late destination/source changes")
    }
}
