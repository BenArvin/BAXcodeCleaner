//
//  BAXCDeviceSupportTrashManager.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2020/1/1.
//  Copyright © 2020 BenArvin. All rights reserved.
//

import Foundation

public class BAXCDeviceSupportTrashManager: BAXCTrashDataManager {
    public override class func datas() -> ([Any]?, Int) {
        let appPaths: [String]? = BAXCFileUtil.contentsOfDir(BAXCXcodeInfoManager.deviceSupportPath())
        if appPaths == nil {
            return (nil, 0)
        }
        let paths = appPaths!
        let count = paths.count
        var rawResults = Array<(String, String?, Int)?>(repeating: nil, count: count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: count) { index in
            let pathItem = paths[index]
            let name: String? = BAXCFileUtil.splitAbnormalPath(pathItem)
            let sizeItem: Int = BAXCFileUtil.size(pathItem)
            if sizeItem <= 0 {
                return
            }
            let row = (pathItem, name, sizeItem)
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
    
    public override class func simplyClean() {
        let appPaths: [String]? = BAXCFileUtil.contentsOfDir(BAXCXcodeInfoManager.deviceSupportPath())
        if appPaths == nil {
            return
        }
        for pathItem in appPaths! {
            self.clean(pathItem)
        }
    }
}
