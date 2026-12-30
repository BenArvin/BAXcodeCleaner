//
//  BACrashLogAnalyzer.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2020/1/15.
//  Copyright © 2020 BenArvin. All rights reserved.
//

import Foundation

public class BACrashLogAnalyzer {
    /// 系统崩溃报告的扩展名。
    /// 老系统是 `.crash`，macOS 12 之后换成了 `.ips`，两种都要认。
    private static let _logExtensions: [String] = ["ips", "crash", "panic"]

    public class func searchCrashLogs() -> [(String, String, Date)]? {
        let bundleName: String? = self._getBundleName()
        if bundleName == nil {
            BAXCLogger.warn("Read CFBundleName failed, can not locate crash logs.")
            return nil
        }
        
        var logFolderPath: String = String.init(format: "%@/Library/Logs/DiagnosticReports", NSHomeDirectory())
        logFolderPath = logFolderPath.replacingOccurrences(of: "//", with: "/")
        
        var isDirectory = ObjCBool.init(false)
        let existed: Bool = FileManager.default.fileExists(atPath: logFolderPath, isDirectory: &isDirectory)
        if existed == false || isDirectory.boolValue == false {
            BAXCLogger.info("DiagnosticReports folder not found: \(logFolderPath)")
            return nil
        }
        
        var items:[String]
        do {
            try items = FileManager.default.contentsOfDirectory(atPath: logFolderPath)
        } catch {
            BAXCFileUtil.logFileError("List DiagnosticReports failed", path: logFolderPath, error: error)
            return nil
        }
        
        var result: [(String, String, Date)] = []
        for item: String in items {
            if item == BAXCFileUtil.dsStoreDirName {
                continue
            }
            if !item.hasPrefix(bundleName!) {
                continue
            }
            let (_, _, ext) = BAXCFileUtil.splitPath(item)
            if ext == nil || !self._logExtensions.contains(ext!.lowercased()) {
                continue
            }
            let fullPath = String.init(format: "%@/%@", logFolderPath, item)
            result.append((fullPath, item, self._timestamp(of: item, bundleName: bundleName!, fullPath: fullPath)))
        }
        BAXCLogger.info("Crash logs found: \(result.count).")
        return result
    }
    
    private class func _getBundleName() -> String? {
        let infoDic = Bundle.main.infoDictionary
        if infoDic == nil {
            return nil
        }
        let bundleName: String? = infoDic!["CFBundleName"] as? String ?? nil
        return bundleName
    }
    
    /// 从文件名里解析崩溃时间。
    ///
    /// 命名在不同系统版本上并不统一，常见的有：
    /// - `App_2020-01-15-123456_MacBook-Pro.crash`
    /// - `App-2026-12-30-110354.ips`
    /// 解析失败时退回文件修改时间，绝不能像以前那样对 `DateFormatter.date(from:)` 直接强解包，
    /// 否则只要目录里出现一个不认识的命名，打开 Bug Report 窗口就会崩。
    private class func _timestamp(of fileName: String, bundleName: String, fullPath: String) -> Date {
        var left: String = String(fileName.dropFirst(bundleName.count))
        if let dotRange = left.range(of: ".", options: String.CompareOptions.backwards) {
            left = String(left[left.startIndex..<dotRange.lowerBound])
        }
        while left.hasPrefix("-") || left.hasPrefix("_") {
            left = String(left.dropFirst())
        }
        // `2020-01-15-123456` 固定 17 个字符，后面可能还跟着机器名
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd-HHmmss"
        var candidates: [String] = []
        if left.count >= 17 {
            candidates.append(String(left.prefix(17)))
        }
        candidates.append(contentsOf: left.split(separator: "_").map { String($0) })
        for candidate in candidates {
            if let date = dateFormatter.date(from: candidate) {
                return date
            }
        }
        BAXCLogger.debug("Parse crash log timestamp failed, fallback to modified date: \(fileName)")
        if let attrs = try? FileManager.default.attributesOfItem(atPath: fullPath),
           let modified = attrs[FileAttributeKey.modificationDate] as? Date {
            return modified
        }
        return Date.init(timeIntervalSince1970: 0)
    }
}
