//
//  BAXCPlistAnalyzer.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2019/12/30.
//  Copyright © 2019 BenArvin. All rights reserved.
//

import Foundation

public class BAXCPlistAnalyzer {
    public class func read(path: String?, key: String?) -> Any? {
        if path == nil || path!.isEmpty || key == nil || key!.isEmpty {
            return nil
        }
        let dic: NSDictionary? = NSDictionary(contentsOfFile: path!)
        if dic == nil {
            // 扫描时大量目录本来就没有对应 plist，属于预期情况，只记 debug。
            BAXCLogger.debug("Read plist failed, path: \(path!)")
            return nil
        }
        return dic!.value(forKey: key!)
    }
}
