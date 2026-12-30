//
//  BAXCContentCell.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2019/12/30.
//  Copyright © 2019 BenArvin. All rights reserved.
//

import Cocoa

public class BAXCContentCell: BAXCTableViewCell {
    public static let identifier: String = "BAXCContentCell"
    public var text: String? {
        set {
            self._contentTextField.stringValue = newValue == nil ? "" : newValue!
        }
        get {
            return self._contentTextField.stringValue
        }
    }
    
    private lazy var _contentTextField: NSTextField = {
        let result: NSTextField = NSTextField.init()
        result.isEditable = false
        result.isBordered = false
        result.isSelectable = false
        result.backgroundColor = NSColor.clear
        // 路径、时间这类是辅助信息，用次级色，让名称列更突出
        result.textColor = BAXCTheme.secondaryText
        result.alignment = NSTextAlignment.left
        result.maximumNumberOfLines = 1
        // 路径按中间省略，头尾都是定位时最有用的部分
        result.lineBreakMode = NSLineBreakMode.byTruncatingMiddle
        result.font = BAXCTheme.bodyFont()
        return result
    }()
    
    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        self.wantsLayer = true
        self.layer!.backgroundColor = NSColor.clear.cgColor
        self.addSubview(self._contentTextField)
        
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }
    
    public override func prepareForReuse() {
        super.prepareForReuse()
        self.text = nil
    }
    
    public override func layout() {
        super.layout()
        let padding: CGFloat = BAXCTheme.Metrics.cellPadding
        self._contentTextField.frame = CGRect.init(x: padding, y: 0, width: max(self.bounds.width - padding * 2, 0), height: self.bounds.height)
    }
    
    public override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        self._contentTextField.textColor = BAXCTheme.secondaryText
    }
}
