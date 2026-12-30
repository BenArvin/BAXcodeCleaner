//
//  BAXCTableViewCell.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2020/1/1.
//  Copyright © 2020 BenArvin. All rights reserved.
//

import Cocoa

public class BAXCTableViewCell: NSTableCellView {
    public var index: Int = 0
    
    public override func layout() {
        super.layout()
    }
    
    /// 单行文本在 cell 内垂直居中的 frame。
    /// NSTextField 总是从顶部开始绘制文字，把它撑满整个行高文字就会贴顶，
    /// 所以高度只取文字实际需要的高度，再整体居中。
    func centeredFrame(for textField: NSTextField) -> CGRect {
        let padding: CGFloat = BAXCTheme.Metrics.cellPadding
        let height: CGFloat = min(ceil(textField.intrinsicContentSize.height), self.bounds.height)
        return CGRect.init(x: padding, y: floor((self.bounds.height - height) / 2), width: max(self.bounds.width - padding * 2, 0), height: height)
    }
}
