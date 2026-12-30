//
//  BAXCLogger.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2026/12/30.
//  Copyright © 2026 BenArvin. All rights reserved.
//

import Foundation

public enum BAXCLogLevel: Int {
    case debug = 0
    case info  = 1
    case warn  = 2
    case error = 3

    fileprivate var tag: String {
        switch self {
        case .debug: return "D"
        case .info:  return "I"
        case .warn:  return "W"
        case .error: return "E"
        }
    }
}

/// 业务日志，按「一次启动 = 一个会话文件」切分。
///
/// 选择会话维度而不是按天维度的原因：本工具是短生命周期的桌面小工具，
/// 一次 bug 反馈真正需要的上下文就是「出问题那一次运行」。按会话切分后，
/// 导出的文件名自带归属信息，不需要在按天合并的大文件里再去对时间段。
///
/// 容量控制采用四层策略，每层解决一个不同的失控场景：
/// 1. 单文件上限(`_maxFileSize`)：防止某次运行里的死循环把一个文件写爆；
/// 2. 会话分片数(`_maxSliceCount`)：限制单次运行的总占用；
/// 3. 会话数量(`_maxSessionCount`)：日常使用下只保留最近若干次运行；
/// 4. 总容量 + 保留天数(`_maxTotalSize` / `_maxKeepDays`)：兜底，防止长期使用后目录膨胀。
public class BAXCLogger {
    // MARK: - 容量控制参数

    /// 单个日志文件上限，超过后滚动一次。
    private static let _maxFileSize: Int = 1 * 1024 * 1024

    /// 每个会话最多保留的滚动分片数(不含当前正在写的文件)。
    /// 即单次运行最多占用 `_maxFileSize * (1 + _maxSliceCount)`。
    private static let _maxSliceCount: Int = 1

    /// 最多保留的会话数(含当前会话)。
    private static let _maxSessionCount: Int = 10

    /// 日志目录总容量上限，超出时从最旧的会话开始删。
    private static let _maxTotalSize: Int = 20 * 1024 * 1024

    /// 日志保留天数。
    private static let _maxKeepDays: Int = 7

    /// 低于该等级的日志只打到 Xcode 控制台，不落盘。
    /// 扫描类代码里大量「目录无权限/不存在」属于预期情况，用 debug 记录即可，
    /// 否则一次扫描就能往文件里刷几万行无效内容。
    private static let _minPersistLevel: BAXCLogLevel = .info

    // MARK: - 内部状态(仅允许在 _queue 上访问)

    private static let _queue: DispatchQueue = DispatchQueue(label: "com.benarvin.BAXcodeCleaner.logger", qos: .utility)

    private static let _lineDateFormatter: DateFormatter = {
        let result = DateFormatter()
        result.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        return result
    }()

    private static let _fileNameDateFormatter: DateFormatter = {
        let result = DateFormatter()
        result.dateFormat = "yyyyMMdd-HHmmss"
        return result
    }()

    private static var _sessionBaseName: String? = nil
    private static var _handle: FileHandle? = nil
    private static var _currentSize: Int = 0
    /// 写文件本身出错时不能再写日志(会递归)，用这个标记直接降级为静默。
    private static var _broken: Bool = false
}

// MARK: - public methods
extension BAXCLogger {
    /// 建立本次会话的日志文件、写入启动横幅并做历史清理，需要在 App 启动最早期调用一次。
    ///
    /// 横幅由这里写而不是让调用方再调一次 `info`：两者都走同一条串行队列，
    /// 但历史清理会先于外部调用入队，结果就是清理记录排在启动行前面，日志读起来是乱的。
    public class func start() {
        self._queue.async {
            self._openSession()
            self._append(self._assemble(.info, self._sessionBanner(), Date(), #fileID, #line, #function))
            self._housekeep()
        }
    }
    
    private class func _sessionBanner() -> String {
        return String(format: "===== %@ launching, version: %@(%@), macOS: %@, pid: %d =====",
                      self._appName(),
                      Bundle.main.mc_releaseVersion(),
                      Bundle.main.mc_buildVersion(),
                      ProcessInfo.processInfo.operatingSystemVersionString,
                      ProcessInfo.processInfo.processIdentifier)
    }

    /// 捕获未被处理的 NSException，补齐系统 crash report 之外的业务上下文。
    ///
    /// 这里刻意不注册 signal handler：signal 上下文只能调用 async-signal-safe 的函数，
    /// 而写文件/取符号栈都不满足，强行处理反而容易把一次普通崩溃变成二次崩溃，
    /// 并且 SIGSEGV/SIGABRT 这类崩溃系统本来就会生成完整的 crash report，
    /// `BABugReporterVC` 已经能把它们列出来，没有重复造轮子的必要。
    public class func installExceptionHandler() {
        NSSetUncaughtExceptionHandler { exception in
            let stack: String = exception.callStackSymbols.joined(separator: "\n")
            let reason: String = exception.reason ?? "nil"
            BAXCLogger.errorSync("Uncaught exception: \(exception.name.rawValue), reason: \(reason)\nCall stack:\n\(stack)")
        }
    }

    public class func debug(_ message: @autoclosure () -> String, file: String = #fileID, line: Int = #line, function: String = #function) {
        // debug 永不落盘，release 包里直接退化成空实现，避免无谓的字符串拼接开销。
        #if DEBUG
        self._emit(.debug, message(), file, line, function)
        #endif
    }

    public class func info(_ message: @autoclosure () -> String, file: String = #fileID, line: Int = #line, function: String = #function) {
        self._emit(.info, message(), file, line, function)
    }

    public class func warn(_ message: @autoclosure () -> String, file: String = #fileID, line: Int = #line, function: String = #function) {
        self._emit(.warn, message(), file, line, function)
    }

    public class func error(_ message: @autoclosure () -> String, file: String = #fileID, line: Int = #line, function: String = #function) {
        self._emit(.error, message(), file, line, function)
    }

    /// 同步写入，仅用于进程即将结束的场景(未捕获异常)，普通业务不要用。
    public class func errorSync(_ message: String, file: String = #fileID, line: Int = #line, function: String = #function) {
        let text: String = self._assemble(.error, message, Date(), file, line, function)
        self._queue.sync {
            self._append(text)
        }
    }

    public class func flush() {
        self._queue.sync {
            self._handle?.synchronizeFile()
        }
    }

    public class func logDirPath() -> String {
        let logsRoot: String = String(format: "%@/Library/Logs", NSHomeDirectory())
        return BAXCFileUtil.assemblePath(logsRoot, self._appName()) ?? logsRoot
    }

    /// 已落盘的业务日志，按时间倒序。返回 (路径, 文件名, 修改时间)。
    public class func logFiles() -> [(String, String, Date)] {
        self.flush()
        let dirPath: String = self.logDirPath()
        guard let items = BAXCFileUtil.contentsOfDir(dirPath) else {
            return []
        }
        var result: [(String, String, Date)] = []
        for itemPath in items {
            if !itemPath.hasSuffix(".log") {
                continue
            }
            let name: String = BAXCFileUtil.splitAbnormalPath(itemPath) ?? itemPath
            result.append((itemPath, name, self._modifiedDate(itemPath)))
        }
        result.sort { (arg0, arg1) -> Bool in
            return arg0.2.compare(arg1.2) == ComparisonResult.orderedDescending
        }
        return result
    }
}

// MARK: - private methods: 组装与输出
extension BAXCLogger {
    private class func _emit(_ level: BAXCLogLevel, _ message: String, _ file: String, _ line: Int, _ function: String) {
        let date = Date()
        let needPersist: Bool = level.rawValue >= self._minPersistLevel.rawValue
        #if !DEBUG
        if needPersist == false {
            return
        }
        #endif
        self._queue.async {
            let text: String = self._assemble(level, message, date, file, line, function)
            #if DEBUG
            print(text)
            #endif
            if needPersist == true {
                self._append(text)
            }
        }
    }

    private class func _assemble(_ level: BAXCLogLevel, _ message: String, _ date: Date, _ file: String, _ line: Int, _ function: String) -> String {
        let fileName: String = (file as NSString).lastPathComponent
        return String(format: "%@ [%@] [%@:%d %@] %@",
                      self._lineDateFormatter.string(from: date),
                      level.tag,
                      fileName,
                      line,
                      function,
                      message)
    }
}

// MARK: - private methods: 文件读写
extension BAXCLogger {
    private class func _openSession() {
        if self._sessionBaseName != nil {
            return
        }
        let dirPath: String = self.logDirPath()
        let (existed, isDir) = BAXCFileUtil.isPathExisted(dirPath)
        if existed == false || isDir == false {
            do {
                try FileManager.default.createDirectory(atPath: dirPath, withIntermediateDirectories: true, attributes: nil)
            } catch {
                self._broken = true
                return
            }
        }
        self._sessionBaseName = String(format: "%@-%d", self._fileNameDateFormatter.string(from: Date()), ProcessInfo.processInfo.processIdentifier)
        _ = self._prepareHandle()
    }

    private class func _currentFilePath() -> String? {
        guard let baseName = self._sessionBaseName else {
            return nil
        }
        return BAXCFileUtil.assemblePath(self.logDirPath(), baseName.appending(".log"))
    }

    private class func _prepareHandle() -> FileHandle? {
        if self._broken == true {
            return nil
        }
        if self._handle != nil {
            return self._handle
        }
        guard let filePath = self._currentFilePath() else {
            return nil
        }
        let (existed, _) = BAXCFileUtil.isPathExisted(filePath)
        if existed == false {
            if FileManager.default.createFile(atPath: filePath, contents: nil, attributes: nil) == false {
                self._broken = true
                return nil
            }
        }
        guard let handle = FileHandle(forWritingAtPath: filePath) else {
            self._broken = true
            return nil
        }
        self._currentSize = Int(handle.seekToEndOfFile())
        self._handle = handle
        return handle
    }

    private class func _append(_ text: String) {
        if self._broken == true {
            return
        }
        if self._sessionBaseName == nil {
            self._openSession()
        }
        guard let data = text.appending("\n").data(using: String.Encoding.utf8) else {
            return
        }
        if self._currentSize > 0 && self._currentSize + data.count > self._maxFileSize {
            self._rotate()
        }
        guard let handle = self._prepareHandle() else {
            return
        }
        handle.write(data)
        self._currentSize = self._currentSize + data.count
    }

    /// 把当前文件改名成分片，然后重新开一个空文件继续写。
    /// 这样当前文件里永远是最新的内容，排查时不需要关心分片顺序。
    private class func _rotate() {
        guard let baseName = self._sessionBaseName, let currentPath = self._currentFilePath() else {
            return
        }
        self._handle?.synchronizeFile()
        self._handle?.closeFile()
        self._handle = nil
        self._currentSize = 0

        let dirPath: String = self.logDirPath()
        // 先把最老的分片挪走再整体后移，保证编号连续。
        var index: Int = self._maxSliceCount
        while index >= 1 {
            let targetPath: String? = BAXCFileUtil.assemblePath(dirPath, String(format: "%@.%d.log", baseName, index))
            guard let target = targetPath else {
                index = index - 1
                continue
            }
            if index == self._maxSliceCount {
                try? FileManager.default.removeItem(atPath: target)
            } else {
                let nextPath: String? = BAXCFileUtil.assemblePath(dirPath, String(format: "%@.%d.log", baseName, index + 1))
                if nextPath != nil {
                    try? FileManager.default.moveItem(atPath: target, toPath: nextPath!)
                }
            }
            index = index - 1
        }
        if self._maxSliceCount >= 1 {
            let firstSlicePath: String? = BAXCFileUtil.assemblePath(dirPath, String(format: "%@.1.log", baseName))
            if firstSlicePath != nil {
                try? FileManager.default.moveItem(atPath: currentPath, toPath: firstSlicePath!)
            }
        } else {
            try? FileManager.default.removeItem(atPath: currentPath)
        }
    }

    private class func _modifiedDate(_ path: String) -> Date {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: path) else {
            return Date(timeIntervalSince1970: 0)
        }
        return (attrs[FileAttributeKey.modificationDate] as? Date) ?? Date(timeIntervalSince1970: 0)
    }

    private class func _appName() -> String {
        let name: String? = Bundle.main.infoDictionary?["CFBundleName"] as? String
        if name != nil && !name!.isEmpty {
            return name!
        }
        return "BAXcodeCleaner"
    }
}

// MARK: - private methods: 历史清理
extension BAXCLogger {
    /// 会话文件名形如 `20261230-153012-1234.log` / `20261230-153012-1234.1.log`，
    /// 去掉扩展名与分片编号后即为会话标识，同时它也是可按字典序排序的时间戳。
    private class func _sessionKey(of fileName: String) -> String {
        var result: String = fileName
        if result.hasSuffix(".log") {
            result = String(result.dropLast(4))
        }
        let parts: [Substring] = result.split(separator: ".")
        if parts.count > 1, Int(parts[parts.count - 1]) != nil {
            result = parts.dropLast().joined(separator: ".")
        }
        return result
    }

    private class func _housekeep() {
        let dirPath: String = self.logDirPath()
        guard let items = BAXCFileUtil.contentsOfDir(dirPath) else {
            return
        }
        let currentKey: String? = self._sessionBaseName

        var sessions: [String: [(String, Int, Date)]] = [:]
        for itemPath in items {
            if !itemPath.hasSuffix(".log") {
                continue
            }
            guard let fileName = BAXCFileUtil.splitAbnormalPath(itemPath) else {
                continue
            }
            let key: String = self._sessionKey(of: fileName)
            let size: Int = (try? FileManager.default.attributesOfItem(atPath: itemPath))
                .flatMap { ($0[FileAttributeKey.size] as? NSNumber)?.intValue } ?? 0
            var group: [(String, Int, Date)] = sessions[key] ?? []
            group.append((itemPath, size, self._modifiedDate(itemPath)))
            sessions[key] = group
        }
        // 旧 -> 新
        var keys: [String] = Array(sessions.keys)
        keys.sort { $0 < $1 }

        var removedKeys: Set<String> = []

        // 策略 3: 会话数量
        if keys.count > self._maxSessionCount {
            let overflow: Int = keys.count - self._maxSessionCount
            for index in 0..<overflow {
                removedKeys.insert(keys[index])
            }
        }

        // 策略 4-1: 保留天数
        let deadline: Date = Date(timeIntervalSinceNow: -Double(self._maxKeepDays) * 24 * 60 * 60)
        for key in keys {
            guard let group = sessions[key] else { continue }
            let newest: Date = group.map { $0.2 }.max() ?? Date(timeIntervalSince1970: 0)
            if newest < deadline {
                removedKeys.insert(key)
            }
        }

        // 策略 4-2: 总容量，从最旧的会话开始删到达标为止
        var totalSize: Int = 0
        for key in keys {
            if removedKeys.contains(key) { continue }
            totalSize = totalSize + (sessions[key] ?? []).reduce(0) { $0 + $1.1 }
        }
        if totalSize > self._maxTotalSize {
            for key in keys {
                if totalSize <= self._maxTotalSize { break }
                if removedKeys.contains(key) { continue }
                if key == currentKey { continue }
                removedKeys.insert(key)
                totalSize = totalSize - (sessions[key] ?? []).reduce(0) { $0 + $1.1 }
            }
        }

        var removedFileCount: Int = 0
        for key in removedKeys {
            // 当前会话永远不删，否则刚写的日志会在启动瞬间消失。
            if key == currentKey { continue }
            for (filePath, _, _) in sessions[key] ?? [] {
                do {
                    try FileManager.default.removeItem(atPath: filePath)
                    removedFileCount = removedFileCount + 1
                } catch {
                    // 清理失败不影响主流程，也不能在这里递归写日志。
                }
            }
        }
        if removedFileCount > 0 {
            self._append(self._assemble(.info,
                                        "Log housekeeping done, removed \(removedFileCount) file(s) from \(removedKeys.count) session(s).",
                                        Date(), #fileID, #line, #function))
        }
    }
}
