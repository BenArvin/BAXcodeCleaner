//
//  BAScrollView.swift
//  BAXcodeCleaner
//
//  Created by arvinnie on 2020/12/11.
//  Copyright © 2020 BenArvin. All rights reserved.
//

import Cocoa

class BAScrollView: NSScrollView {
    public var enableXScroll: Bool = true
    public var enableYScroll: Bool = true
    
    /// 固定使用悬浮滚动条。
    /// 用户接了鼠标或在系统设置里选了「始终显示滚动条」时，系统会把样式改回常驻，
    /// 只在外部赋值一次不够；常驻滚动条会占掉底部 17pt，把分组的最后一行盖住。
    override var scrollerStyle: NSScroller.Style {
        get {
            return NSScroller.Style.overlay
        }
        set {
            super.scrollerStyle = NSScroller.Style.overlay
        }
    }
    
    override func scrollWheel(with event: NSEvent) {
        if self.enableXScroll == false && event.deltaX != 0 {
            self.nextResponder?.scrollWheel(with: event)
        } else if self.enableYScroll == false && event.deltaY != 0 {
            self.nextResponder?.scrollWheel(with: event)
        } else {
            super.scrollWheel(with: event)
        }
    }
}
