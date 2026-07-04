//
//  BAXCXcodeAppTrashManager.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2019/12/30.
//  Copyright © 2019 BenArvin. All rights reserved.
//

import Foundation

public class BAXCXcodeAppTrashManager: BAXCTrashDataManager {
    public override class func datas() -> ([Any]?, Int) {
        let appPaths: [String]? = BAXCFileUtil.contentsOfDir(BAXCXcodeInfoManager.applicationPath())
        if appPaths == nil {
            return (nil, 0)
        }
        let paths = appPaths!
        let count = paths.count
        var rawResults = Array<(String, String?, Int)?>(repeating: nil, count: count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: count) { index in
            let pathItem = paths[index]
            let infoPlistPath: String? = BAXCXcodeInfoManager.appPlistPath(pathItem)
            let bundleID: String? = BAXCPlistAnalyzer.read(path: infoPlistPath, key: "CFBundleIdentifier") as? String
            if bundleID == nil || bundleID! != BAXCXcodeInfoManagerConstants.bundleID {
                return
            }
            let version: String? = BAXCPlistAnalyzer.read(path: infoPlistPath, key: "CFBundleShortVersionString") as? String
            let sizeItem: Int = BAXCFileUtil.size(pathItem)
            if sizeItem <= 0 {
                return
            }
            let row = (pathItem, version, sizeItem)
            lock.lock()
            rawResults[index] = row
            lock.unlock()
        }
        var fullSize: Int = 0
        var result: [(String, String?, Int)]? = nil
        for item in rawResults {
            guard let row = item else { continue }
            fullSize += row.2
            if result == nil { result = [] }
            result!.append(row)
        }
        return (result, fullSize)
    }
}
