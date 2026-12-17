import Darwin
import Foundation

/// Validate the full selection before starting I/O, then stop at the first execution error.
struct TransferPlan {
    private struct Identity: Hashable {
        let device: dev_t, inode: ino_t, type: mode_t
        init(_ info: stat) {
            device = info.st_dev
            inode = info.st_ino
            type = info.st_mode & S_IFMT
        }
    }

    private let destination: URL
    private let destinationIdentity: Identity
    private let sources: [Identity]
    let changes: [Change]
    let move: Bool

    init(_ urls: [URL], to destination: URL, move: Bool) throws {
        guard !urls.isEmpty else { throw Problem("没有选中文件或文件夹。") }
        guard destination.isFileURL else { throw Problem("请选择实际文件夹作为目标。") }
        guard let info = try Self.identity(at: destination, follow: true), info.type == S_IFDIR
        else { throw Problem("目标文件夹不存在，或不是文件夹。") }
        let destinationAncestors = try Self.ancestors(of: destination)
        let volume = try? destination.resourceValues(forKeys: [.volumeSupportsCaseSensitiveNamesKey])
        let caseSensitive = volume?.volumeSupportsCaseSensitiveNames == true
        // If the volume does not report a policy, err on the side of withholding ambiguous names.
        var seen = Set<String>(), changes = [Change](), sources = [Identity]()
        for url in urls.sorted(by: { $0.path < $1.path }) {
            let name = url.lastPathComponent
            guard url.isFileURL, !name.isEmpty, !["/", ".", ".."].contains(name), !name.contains("/")
            else { throw Problem("选中项目不是有效的本地文件或文件夹。") }
            guard let source = try Self.identity(at: url, follow: false) else {
                throw Problem("找不到源项目 \(Self.label(url))。")
            }
            guard [S_IFREG, S_IFDIR, S_IFLNK].contains(source.type) else {
                throw Problem("不支持传输此类型的项目：\(Self.label(url))。")
            }
            if source.type == S_IFDIR && destinationAncestors.contains(source) {
                throw Problem("不能将 \(Self.label(url)) 放进自身或子目录。")
            }
            guard seen.insert(Self.nameKey(name, caseSensitive: caseSensitive)).inserted else {
                throw Problem("选中项目的目标名称重复：\(Self.label(url))。")
            }
            let target = destination.appendingPathComponent(name)
            try Self.requireVacant(target)
            changes.append(Change(from: url, to: target, copy: !move))
            sources.append(source)
        }

        // Moving both a folder and an item inside it would invalidate one of the source paths.
        if move, sources.contains(where: { $0.type == S_IFDIR }) {
            let directories = Set(sources.filter { $0.type == S_IFDIR })
            var parents = [URL: Set<Identity>]()
            for change in changes {
                let parent = change.from.deletingLastPathComponent()
                let ancestors = try parents[parent] ?? Self.ancestors(of: parent)
                parents[parent] = ancestors
                if !directories.isDisjoint(with: ancestors) {
                    throw Problem("不能同时移动文件夹以及其中的项目 \(Self.label(change.from))。")
                }
            }
        }
        self.destination = destination
        self.destinationIdentity = info
        self.changes = changes
        self.sources = sources
        self.move = move
    }

    func execute() -> TransferResult {
        var completed = 0, receipts = [Receipt]()
        for (index, change) in changes.enumerated() {
            // External changes can occur after the preflight. Recheck each top-level item.
            do {
                guard try Self.identity(at: destination, follow: true) == destinationIdentity else {
                    throw Problem("目标文件夹已变化，已停止操作。")
                }
                guard try Self.identity(at: change.from, follow: false) == sources[index] else {
                    throw Problem("源项目已变化或不再存在。")
                }
                try Self.requireVacant(change.to)
            } catch {
                return TransferResult(completed: completed, receipts: receipts,
                                      failed: change, remaining: Array(changes.dropFirst(index + 1)),
                                      reason: error.localizedDescription, mayHaveChanged: false)
            }
            do {
                // Foundation also refuses an existing destination; don't unlink or replace it.
                if move { try fm.moveItem(at: change.from, to: change.to) }
                else { try fm.copyItem(at: change.from, to: change.to) }
            } catch {
                return TransferResult(completed: completed, receipts: receipts,
                                      failed: change, remaining: Array(changes.dropFirst(index + 1)),
                                      reason: error.localizedDescription, mayHaveChanged: true)
            }
            completed += 1
            // Count a finished operation even if recording its undo information fails.
            if let receipt = try? Receipt(change) { receipts.append(receipt) }
        }
        return TransferResult(completed: completed, receipts: receipts, failed: nil, remaining: [],
                              reason: "", mayHaveChanged: false)
    }

    private static func identity(at url: URL, follow: Bool) throws -> Identity? {
        var info = stat()
        let result = follow ? stat(url.path, &info) : lstat(url.path, &info)
        if result == 0 { return Identity(info) }
        let code = errno
        if code == ENOENT { return nil }
        let detail = NSError(domain: NSPOSIXErrorDomain, code: Int(code)).localizedDescription
        throw Problem("无法检查 \(label(url))：\(detail)")
    }

    private static func ancestors(of directory: URL) throws -> Set<Identity> {
        guard let raw = realpath(directory.path, nil) else {
            throw Problem("无法确认文件夹位置：\(label(directory))。")
        }
        defer { free(raw) }
        var current = URL(fileURLWithPath: String(cString: raw), isDirectory: true)
        var result = Set<Identity>()
        while true {
            guard let info = try identity(at: current, follow: true) else {
                throw Problem("文件夹已不在原位置：\(label(current))。")
            }
            result.insert(info)
            if current.path == "/" { return result }
            current.deleteLastPathComponent()
        }
    }

    private static func requireVacant(_ target: URL) throws {
        // lstat counts even a broken symbolic link as an existing directory entry.
        guard try identity(at: target, follow: false) == nil else {
            throw Problem("目标中已存在 \(label(target))，未覆盖。")
        }
    }

    static func nameKey(_ name: String, caseSensitive: Bool) -> String {
        let normalized = name.precomposedStringWithCanonicalMapping
        return caseSensitive ? normalized : normalized.folding(options: .caseInsensitive, locale: Locale(identifier: "en_US_POSIX"))
    }

    static func label(_ url: URL) -> String {
        "「" + url.lastPathComponent.replacingOccurrences(of: "\\p{C}|[\\u2028\\u2029]", with: " ", options: .regularExpression) + "」"
    }
}

struct TransferResult {
    let completed: Int
    let receipts: [Receipt]
    let failed: Change?
    let remaining: [Change]
    let reason: String
    /// If the OS transfer itself threw, it may already have made a partial change to this item.
    let mayHaveChanged: Bool

    var allUndoable: Bool { completed == receipts.count }

    var failureMessage: String? {
        guard let failed else { return nil }
        let pending = remaining.prefix(4).map { TransferPlan.label($0.from) }.joined(separator: "、")
        let more = remaining.count > 4 ? " 等" : ""
        let remainder = pending.isEmpty ? "" : "（\(pending)\(more)）"
        let note = mayHaveChanged ? "\n请检查此项的源文件及目标位置，系统可能已完成部分操作。" : ""
        return "已完成 \(completed) 项。\n失败：\(TransferPlan.label(failed.from))。\(reason)\n后续 \(remaining.count) 项未执行\(remainder)。\(note)"
    }
}
