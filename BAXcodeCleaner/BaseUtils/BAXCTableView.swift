//
//  BAXCTableView.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2020/1/13.
//  Copyright © 2020 BenArvin. All rights reserved.
//

import Cocoa

public class BAXCTableView: NSTableView {
    private var _enableKeyEvent: Bool = true
    public var enableKeyEvent: Bool {
        set {
            self._enableKeyEvent = newValue
        }
        get {
            return self._enableKeyEvent
        }
    }
    
    override public func keyDown(with event: NSEvent) {
        if self._enableKeyEvent == true {
            super.keyDown(with: event)
        }
    }
    
    override public func keyUp(with event: NSEvent) {
        if self._enableKeyEvent == true {
            super.keyUp(with: event)
        }
    }
}

/// 表头单元格完全自绘。
/// 系统默认表头带渐变和立体描边，是很典型的 Mac 控件观感；
/// VSCode 的列表表头只是一条浅色底 + 小号次级文字，所以这里直接接管绘制。
public class BAXCTableHeaderCell: NSTableHeaderCell {
    public override func draw(withFrame cellFrame: NSRect, in controlView: NSView) {
        BAXCTheme.headerBackground.setFill()
        cellFrame.fill()
        // NSTableHeaderView 是翻转坐标系，maxY 侧才是视觉上的底部
        let separator = NSRect(x: cellFrame.minX, y: cellFrame.maxY - 1, width: cellFrame.width, height: 1)
        BAXCTheme.border.setFill()
        separator.fill()
        self.drawInterior(withFrame: cellFrame, in: controlView)
    }
    
    public override func drawInterior(withFrame cellFrame: NSRect, in controlView: NSView) {
        let text = self.stringValue as NSString
        if text.length == 0 {
            return
        }
        let attributes: [NSAttributedString.Key: Any] = [NSAttributedString.Key.font: BAXCTheme.headerFont(),
                                                         NSAttributedString.Key.foregroundColor: BAXCTheme.secondaryText]
        let textSize: NSSize = text.size(withAttributes: attributes)
        let padding: CGFloat = BAXCTheme.Metrics.cellPadding
        let rect = NSRect(x: cellFrame.minX + padding,
                          y: cellFrame.midY - textSize.height / 2,
                          width: max(cellFrame.width - padding * 2, 0),
                          height: textSize.height)
        text.draw(in: rect, withAttributes: attributes)
    }
}

/// 固定表头高度。
/// 系统默认表头高度随版本变化，而分组卡片的总高度是提前算好的，
/// 两边对不上就会把最后一行裁掉，所以这里把高度钉死。
public class BAXCTableHeaderView: NSTableHeaderView {
    public override var frame: NSRect {
        get {
            return super.frame
        }
        set {
            var newFrame = newValue
            newFrame.size.height = BAXCTheme.Metrics.headerHeight
            super.frame = newFrame
        }
    }
}

/// 自定义选中态。系统默认是饱和度很高的强调色块，和 VSCode 的淡蓝选中条差别明显。
public class BAXCTableRowView: NSTableRowView {
    public override func drawSelection(in dirtyRect: NSRect) {
        if self.selectionHighlightStyle == NSTableView.SelectionHighlightStyle.none {
            return
        }
        BAXCTheme.rowSelected.setFill()
        self.bounds.fill()
    }
}
