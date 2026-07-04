//
//  BAXCEmbeddedAppDeltasTrashManager.swift
//  BAXcodeCleaner
//
//  Created by arvinnie on 2020/12/11.
//  Copyright © 2020 BenArvin. All rights reserved.
//

import Foundation

public class BAXCEmbeddedAppDeltasTrashManager: BAXCTrashDataManager {
    public override class func datas() -> ([Any]?, Int) {
        let privateFolderURL = URL.init(fileURLWithPath: BAXCXcodeInfoManager.sysPrivatePath()).appendingPathComponent("var/folders")
        let folders = BAXCFileUtil.search(.plain("EmbeddedAppDeltas"), in: privateFolderURL.path)
        if folders.count == 0 {
            return (nil, 0)
        }
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale.current
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        var leafPaths: [String] = []
        for folderItem in folders {
            guard let firstInners = BAXCFileUtil.contentsOfDir(folderItem) else {
                continue
            }
            for firstInnerItem in firstInners {
                guard let secondInners = BAXCFileUtil.contentsOfDir(firstInnerItem) else {
                    continue
                }
                leafPaths.append(contentsOf: secondInners)
            }
        }
        if leafPaths.isEmpty {
            return (nil, 0)
        }
        let count = leafPaths.count
        var rawResults = Array<(String, String?, String?, Int)?>(repeating: nil, count: count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: count) { index in
            let secondInnerItem = leafPaths[index]
            let sizeTmp = BAXCFileUtil.size(secondInnerItem)
            if sizeTmp <= 0 {
                return
            }
            var realFileName: String? = nil
            var lastModifyDateStr: String? = nil
            if let fileItems = BAXCFileUtil.contentsOfDir(secondInnerItem) {
                for fileItem in fileItems {
                    let fileItemURl = URL.init(fileURLWithPath: fileItem)
                    let fileItemName = fileItemURl.lastPathComponent
                    if !(fileItemName as NSString).hasSuffix(".app") {
                        continue
                    }
                    realFileName = fileItemName.replacingOccurrences(of: ".app", with: "")
                    if let atts = try? fileItemURl.resourceValues(forKeys: [.contentModificationDateKey]),
                       let lastModifyDate = atts.contentModificationDate {
                        lastModifyDateStr = dateFormatter.string(from: lastModifyDate)
                    } else {
                        lastModifyDateStr = "⚠️"
                    }
                    break
                }
            }
            let row: (String, String?, String?, Int) = (secondInnerItem,
                                                         realFileName ?? "⚠️",
                                                         lastModifyDateStr ?? "⚠️",
                                                         sizeTmp)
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
