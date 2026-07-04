//
//  BAXCArchivesTrashManager.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2020/1/1.
//  Copyright © 2020 BenArvin. All rights reserved.
//

import Foundation

public class BAXCArchivesTrashManager: BAXCTrashDataManager {
    public override class func datas() -> ([Any]?, Int) {
        let appPaths: [String]? = BAXCFileUtil.contentsOfDir(BAXCXcodeInfoManager.archivesPath())
        if appPaths == nil {
            return (nil, 0)
        }
        struct ArchiveItem {
            let innerPath: String
            let name: String
            let creationDate: String?
        }
        var pendingItems: [ArchiveItem] = []
        for pathItem in appPaths! {
            guard let innerPaths = BAXCFileUtil.contentsOfDir(pathItem) else {
                continue
            }
            for innerPathItem in innerPaths {
                let pathURL: URL = URL.init(fileURLWithPath: innerPathItem)
                let infoPlistPath = pathURL.appendingPathComponent("Info.plist").path
                let (isExisted, isDir) = BAXCFileUtil.isPathExisted(infoPlistPath)
                if !isExisted || isDir {
                    continue
                }
                guard let name = BAXCPlistAnalyzer.read(path: infoPlistPath, key: "Name") as? String else {
                    continue
                }
                let creationDate: String? = (BAXCPlistAnalyzer.read(path: infoPlistPath, key: "CreationDate") as? Date)?.mc_toSecStr()
                pendingItems.append(ArchiveItem(innerPath: innerPathItem, name: name, creationDate: creationDate))
            }
        }
        if pendingItems.isEmpty {
            return (nil, 0)
        }
        let count = pendingItems.count
        var rawResults = Array<(String, String?, String?, Int)?>(repeating: nil, count: count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: count) { index in
            let item = pendingItems[index]
            let sizeItem: Int = BAXCFileUtil.size(item.innerPath)
            let row: (String, String?, String?, Int) = (item.name, item.creationDate, item.innerPath, sizeItem)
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
