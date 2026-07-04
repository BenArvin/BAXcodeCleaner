//
//  BAXCIBSupportManager.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2020/1/1.
//  Copyright © 2020 BenArvin. All rights reserved.
//

import Foundation

fileprivate class BAXCSimulatorHelper {
    fileprivate class func _getLastPart(_ str: String?) -> String? {
        if str == nil {
            return nil
        }
        let tmpStr: NSString = str! as NSString
        let range: NSRange = tmpStr.range(of: ".", options: String.CompareOptions.backwards, range: NSRange.init(location: 0, length: tmpStr.length), locale: nil)
        if range.location == NSNotFound {
            return str
        }
        return str!.mc_sub(from: range.location + 1, to: tmpStr.length)
    }
    
    fileprivate class func _getLastSecondPart(_ str: String?) -> String? {
        if str == nil {
            return nil
        }
        let tmpStr: NSString = str! as NSString
        let range: NSRange = tmpStr.range(of: ".", options: String.CompareOptions.backwards, range: NSRange.init(location: 0, length: tmpStr.length), locale: nil)
        if range.location == NSNotFound {
            return str
        }
        let range2: NSRange = tmpStr.range(of: ".", options: String.CompareOptions.backwards, range: NSRange.init(location: 0, length: range.location), locale: nil)
        if range2.location == NSNotFound {
            return str
        }
        return str!.mc_sub(from: range2.location + 1, to: range.location)
    }
    
    fileprivate class func _buildDataPath(_ path: String?) -> String? {
        if path == nil {
            return nil
        }
        return BAXCFileUtil.assemblePath(path!, "data")
    }
    
    fileprivate class func _buildDeadCachePath(_ path: String?) -> String? {
        if path == nil {
            return nil
        }
        return BAXCFileUtil.assemblePath(path!, "data/Library/Caches/com.apple.containermanagerd/Dead")
    }
}

public class BAXCSimulatorDeviceTrashManager: BAXCTrashDataManager {
    public override class func datas() -> ([Any]?, Int) {
        let appPaths: [String]? = BAXCFileUtil.contentsOfDir(BAXCXcodeInfoManager.simulatorDevicesPath())
        if appPaths == nil {
            return (nil, 0)
        }
        let paths = appPaths!
        let count = paths.count
        var perDeviceRows = Array<[(Int, String, String?, String?, String?, Int)]?>(repeating: nil, count: count)
        var perDeviceSize = Array<Int>(repeating: 0, count: count)
        DispatchQueue.concurrentPerform(iterations: count) { index in
            let pathItem = paths[index]
            let name: String? = BAXCFileUtil.splitAbnormalPath(pathItem)
            let devicePlistPath: String? = BAXCFileUtil.assemblePath(pathItem, "device.plist")
            let deviceType: String? = BAXCPlistAnalyzer.read(path: devicePlistPath, key: "deviceType") as? String
            let runtime: String? = BAXCPlistAnalyzer.read(path: devicePlistPath, key: "runtime") as? String
            let dataPath = BAXCSimulatorHelper._buildDataPath(pathItem)
            var sizeItem: Int = 0
            if dataPath != nil {
                sizeItem = BAXCFileUtil.size(dataPath)
            }
            if sizeItem <= 0 {
                return
            }
            var rows: [(Int, String, String?, String?, String?, Int)] = []
            rows.append((0, pathItem, name, BAXCSimulatorHelper._getLastPart(deviceType), BAXCSimulatorHelper._getLastPart(runtime), sizeItem))
            let deadCachePath = BAXCSimulatorHelper._buildDeadCachePath(pathItem)
            let deadCacheSize = BAXCFileUtil.size(deadCachePath)
            if deadCachePath != nil && deadCacheSize > 0 {
                rows.append((1, deadCachePath!, "DeadCaches", "", "", deadCacheSize))
                rows.append((1, dataPath!, "Others", "", "", sizeItem - deadCacheSize))
            }
            perDeviceRows[index] = rows
            perDeviceSize[index] = sizeItem
        }
        var fullSize: Int = 0
        var result: [(Int, String, String?, String?, String?, Int)]? = nil
        for index in 0..<count {
            guard let rows = perDeviceRows[index] else { continue }
            fullSize += perDeviceSize[index]
            if result == nil { result = [] }
            result!.append(contentsOf: rows)
        }
        return (result, fullSize)
    }
    
    public override class func clean(_ path: String?) {
        if path == nil || path!.isEmpty {
            return
        }
        let udid: String? = BAXCFileUtil.splitAbnormalPath(path!)
        if udid != nil && !udid!.isEmpty {
            BAXCShell.run("/usr/bin/xcrun", arguments: ["simctl", "delete", udid!])
        }
        let (existed, _) = BAXCFileUtil.isPathExisted(path!)
        if existed {
            BAXCFileUtil.recycle(path!)
        }
    }

    public class func cleanUnavailable() {
        BAXCShell.run("/usr/bin/xcrun", arguments: ["simctl", "delete", "unavailable"])
    }
}

public class BAXCSimulatorCacheTrashManager: BAXCTrashDataManager {
    public override class func datas() -> ([Any]?, Int) {
        let innerPaths: [String]? = BAXCFileUtil.contentsOfDir(BAXCXcodeInfoManager.simulatorCachesDyldPath())
        if innerPaths == nil {
            return (nil, 0)
        }
        var dyldPaths: [String] = []
        for innerPathItem in innerPaths! {
            guard let inners = BAXCFileUtil.contentsOfDir(innerPathItem) else {
                continue
            }
            dyldPaths.append(contentsOf: inners)
        }
        if dyldPaths.isEmpty {
            return (nil, 0)
        }
        let count = dyldPaths.count
        var rawResults = Array<(String, String?, String?, Int)?>(repeating: nil, count: count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: count) { index in
            let dyldPathItem = dyldPaths[index]
            let name: String? = BAXCFileUtil.splitAbnormalPath(dyldPathItem)
            let sizeItem: Int = BAXCFileUtil.size(dyldPathItem)
            if sizeItem <= 0 {
                return
            }
            let row: (String, String?, String?, Int) = (dyldPathItem, name, BAXCSimulatorHelper._getLastSecondPart(name), sizeItem)
            lock.lock()
            rawResults[index] = row
            lock.unlock()
        }
        var fullSize: Int = 0
        var result: [(String, String?, String?, Int)]? = nil
        for item in rawResults {
            guard let row = item else { continue }
            fullSize += row.3
            if result == nil { result = [] }
            result!.append(row)
        }
        return (result, fullSize)
    }
}
