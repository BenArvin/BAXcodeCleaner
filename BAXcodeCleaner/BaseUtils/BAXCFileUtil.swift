//
//  BAXCFileUtil.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2019/12/28.
//  Copyright © 2019 BenArvin. All rights reserved.
//

import Cocoa

public enum BAXCFileError: Error {
    public enum RemoveFailedReason {
        case unknown(path: String?)
        case invalidPath(path: String?)
    }
    case RemoveFailed(reason: RemoveFailedReason)
}

extension BAXCFileError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .RemoveFailed(let reason):
            switch reason {
            case .unknown(let path):
                return "Remove path failed, unknown reason, path: ".appending(path!)
            case .invalidPath(let path):
                return "Remove path failed, invalid path: ".appending(path == nil ? "null" : path!)
            }
        }
    }
}

public class BAXCFileUtil {
    public static let dsStoreDirName = ".DS_Store"
}

extension BAXCFileUtil {
    public class func isPathExisted(_ path: String) -> (Bool, Bool) {
        if path.isEmpty {
            return (false, false)
        }
        var isDirectory = ObjCBool.init(false)
        let existed: Bool = FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
        return (existed, isDirectory.boolValue)
    }

    public class func remove(_ path: String) throws {
        if path.isEmpty {
            throw BAXCFileError.RemoveFailed(reason: BAXCFileError.RemoveFailedReason.invalidPath(path: path))
        }
        let (existed, _) = self.isPathExisted(path)
        if existed == false {
            return
        }
        do {
            try FileManager.default.removeItem(atPath: path)
        } catch {
            throw error
        }
    }
    
    public class func recycle(_ path: String) {
        if path.isEmpty {
            return
        }
        let (existed, _) = self.isPathExisted(path)
        if existed == false {
            return
        }
        do {
            try FileManager.default.removeItem(atPath: path)
        } catch {
            // 删除失败直接影响清理结果，必须留痕。
            BAXCLogger.error("Remove failed, path: \(path), error: \(error.localizedDescription)")
        }
    }
    
    public class func recycleContents(_ path: String) {
        if path.isEmpty {
            return
        }
        let innerPaths: [String]? = self.contentsOfDir(path)
        if innerPaths == nil {
            return
        }
        for innerPathItem in innerPaths! {
            BAXCFileUtil.recycle(innerPathItem)
        }
    }
    
    public class func contentsOfDir(_ path: String) -> [String]? {
        let (existed, isDir) = self.isPathExisted(path)
        if existed == false || isDir == false {
            return nil
        }
        var items:[String]
        do {
            try items = FileManager.default.contentsOfDirectory(atPath: path)
        } catch {
            self.logFileError("List directory failed", path: path, error: error)
            return nil
        }
        var result:[String] = []
        for item: String in items {
            if item == dsStoreDirName {
                continue
            }
            let itemPath = self.assemblePath(path, item)
            if itemPath != nil && !itemPath!.isEmpty {
                result.append(itemPath!)
            }
        }
        return result
    }
    
    public enum SearchTarget {
        case plain(_ value: String)
        case regexp(_ value: String)
    }
    
    public class func search(_ target: SearchTarget, in dir: String, skipLink: Bool = true) -> [String] {
        var useRegexp = false
        var plainName: String? = nil
        var regexp: NSRegularExpression? = nil
        switch target {
        case .plain(let value):
            plainName = value
        case .regexp(let value):
            useRegexp = true
            do {
                regexp = try NSRegularExpression.init(pattern: value)
            } catch {
                BAXCLogger.error("Invalid search regexp: \(value), error: \(error.localizedDescription)")
                return []
            }
        }
        let (existed, isDir) = self.isPathExisted(dir)
        if !existed || !isDir {
            return []
        }
        let dirURL = URL.init(fileURLWithPath: dir)
        var result: [String] = []
        self._search(in: dirURL, useRegexp: useRegexp, plainName: plainName, regexp: regexp, skipLink: skipLink, result: &result)
        return result
    }
    
    private class func _search(in dirURL: URL, useRegexp: Bool, plainName: String?, regexp: NSRegularExpression?, skipLink: Bool = true, result: inout [String]) {
        do {
            let items = try FileManager.default.contentsOfDirectory(atPath: dirURL.path)
            for itemName: String in items {
                if itemName == dsStoreDirName {
                    continue
                }
                let itemURL = dirURL.appendingPathComponent(itemName)
                if useRegexp {
                    guard let regexp = regexp else {
                        continue
                    }
                    let checkResult: [NSTextCheckingResult] = regexp.matches(in: itemName, options: NSRegularExpression.MatchingOptions.reportCompletion, range: NSRange.init(location: 0, length: itemName.count))
                    if checkResult.count > 0 {
                        result.append(itemURL.path)
                    }
                } else {
                    if itemName == plainName {
                        result.append(itemURL.path)
                    }
                }
                var isDir = ObjCBool.init(false)
                let existed: Bool = FileManager.default.fileExists(atPath: itemURL.path, isDirectory: &isDir)
                if !existed || !isDir.boolValue {
                    continue
                }
                let atts = try itemURL.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileResourceTypeKey])
                if skipLink && atts.fileResourceType == .symbolicLink {
                    continue
                }
                self._search(in: itemURL, useRegexp: useRegexp, plainName: plainName, regexp: regexp, skipLink: skipLink, result: &result)
            }
        } catch {
            self.logFileError("Search in directory failed", path: dirURL.path, error: error)
            return
        }
    }

    /// 文件系统错误分级：
    /// 扫描过程会大量撞上「无权限 / 刚被别的进程删掉」的目录，这是预期内的，
    /// 用 debug 记录即可(不落盘)；其余未知错误才升级到 warn，保证日志文件里都是有效信息。
    public class func logFileError(_ action: String, path: String, error: Error) {
        let nsError = error as NSError
        var expected: Bool = false
        if nsError.domain == NSCocoaErrorDomain {
            expected = nsError.code == NSFileReadNoPermissionError
                || nsError.code == NSFileReadNoSuchFileError
                || nsError.code == NSFileNoSuchFileError
        } else if nsError.domain == NSPOSIXErrorDomain {
            expected = nsError.code == Int(EACCES) || nsError.code == Int(ENOENT) || nsError.code == Int(EPERM)
        }
        if expected == true {
            BAXCLogger.debug("\(action)(expected), path: \(path), error: \(nsError.code)")
        } else {
            BAXCLogger.warn("\(action), path: \(path), error: \(nsError.domain)(\(nsError.code)) \(error.localizedDescription)")
        }
    }
}

extension BAXCFileUtil {
    public class func assemblePath(_ firstPart: String?, _ secondPart: String?) -> String? {
        if firstPart == nil {
            return secondPart
        }
        if secondPart == nil {
            return firstPart
        }
        return NSURL(fileURLWithPath: firstPart!).appendingPathComponent(secondPart!)!.path
    }
    
    public class func splitPath(_ path: String?) -> (String?, String?, String?) {
        if path == nil || path!.isEmpty {
            return (nil, nil, nil)
        }
        let pathUrl: NSURL = NSURL(fileURLWithPath: path!)
        let fullName: String? = pathUrl.lastPathComponent
        let ext: String? = pathUrl.pathExtension
        var realName: String? = fullName
        if fullName != nil && !fullName!.isEmpty && ext != nil && !ext!.isEmpty {
            realName = fullName!.mc_sub(from: 0, to: fullName!.count - ext!.count - 1)
        }
        return (fullName, realName, ext)
    }
    
    public class func splitAbnormalPath(_ path: String?) -> String? {
        if path == nil || path!.isEmpty {
            return nil
        }
        let tmpStr: NSString = path! as NSString
        let range: NSRange = tmpStr.range(of: "/", options: String.CompareOptions.backwards, range: NSRange.init(location: 0, length: tmpStr.length), locale: nil)
        if range.location == NSNotFound {
            return nil
        }
        let name: String? = path!.mc_sub(from: range.location + 1, to: tmpStr.length)
        return name
    }
    
    public class func splitFileName(_ name: String?) -> (String?, String?) {
        if name == nil || name!.isEmpty {
            return (nil, nil)
        }
        let tmpStr: NSString = name! as NSString
        let range: NSRange = tmpStr.range(of: ".", options: String.CompareOptions.backwards, range: NSRange.init(location: 0, length: tmpStr.length), locale: nil)
        if range.location == NSNotFound {
            return (name, nil)
        }
        let realName: String? = name!.mc_sub(from: 0, to: range.location)
        let ext: String? = name!.mc_sub(from: range.location + 1, to: name!.count)
        return (realName, ext)
    }
}

extension BAXCFileUtil {
    /// Get size(Byte)
    /// - Parameter path: String
    public class func size(_ path: String?) -> Int {
        guard let path = path, !path.isEmpty else {
            return 0
        }
        let pathURL = URL.init(fileURLWithPath: path)
        let resourceKeys: [URLResourceKey] = [.totalFileAllocatedSizeKey,
                                              .fileAllocatedSizeKey,
                                              .isRegularFileKey,
                                              .isSymbolicLinkKey,
                                              .isDirectoryKey]
        let keySet = Set(resourceKeys)
        guard let rootValues = try? pathURL.resourceValues(forKeys: keySet) else {
            return 0
        }
        if rootValues.isDirectory != true || rootValues.isSymbolicLink == true {
            return rootValues.totalFileAllocatedSize ?? rootValues.fileAllocatedSize ?? 0
        }
        var total: Int = rootValues.totalFileAllocatedSize ?? rootValues.fileAllocatedSize ?? 0
        guard let enumerator = FileManager.default.enumerator(
            at: pathURL,
            includingPropertiesForKeys: resourceKeys,
            options: [],
            errorHandler: { _, _ in return true }
        ) else {
            return total
        }
        for case let fileURL as URL in enumerator {
            guard let v = try? fileURL.resourceValues(forKeys: keySet) else {
                continue
            }
            if v.isSymbolicLink == true {
                continue
            }
            total += v.totalFileAllocatedSize ?? v.fileAllocatedSize ?? 0
        }
        return total
    }
}
