//
//  BAXCTrashDataManager.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2020/1/14.
//  Copyright © 2020 BenArvin. All rights reserved.
//

import Foundation

public class BAXCTrashDataManager {
    public class func datas() -> ([Any]?, Int) {
        return (nil, 0)
    }
    
    public class func clean(_ path: String?) {
        if path == nil || path!.isEmpty {
            BAXCLogger.warn("Clean skipped: empty path, manager: \(self).")
            return
        }
        // 删除是不可逆操作，逐条记录，出问题时能复原用户到底删了什么。
        BAXCLogger.info("Removing: \(path!)")
        BAXCFileUtil.recycle(path!)
    }
    
    public class func simplyClean() {
    }
}
