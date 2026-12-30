//
//  BAXCTPCheckBox.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2020/1/9.
//  Copyright © 2020 BenArvin. All rights reserved.
//

import Cocoa

public class BAXCTPCheckBox: NSView {
    
    public enum State: Int {
        case Check = 0
        case Part = 1
        case Uncheck = 2
    }
    
    private lazy var _btn: NSButton = {
        let result: NSButton = NSButton.init(title: "", target: self, action: #selector(_onBtnSelected(_:)))
        result.bezelStyle = NSButton.BezelStyle.regularSquare
        result.imageScaling = NSImageScaling.scaleAxesIndependently
        result.imagePosition = NSControl.ImagePosition.imageOnly
        (result.cell as! NSButtonCell).isBordered = false
        result.wantsLayer = true
        // VSCode 的 checkbox 是近乎方正的小方块，不用大圆角
        result.layer!.cornerRadius = BAXCTheme.Metrics.buttonCornerRadius
        result.focusRingType = NSFocusRingType.none
        return result
    }()
    
    private var _state: State = State.Uncheck
    public var state: State {
        set {
            _state = newValue
            self.needsLayout = true
        }
        get {
            return _state
        }
    }
    
    private weak var _target: NSObject? = nil
    private var _action: Selector? = nil
    
    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        self.addSubview(self._btn)
    }
    
    public convenience init(target: NSObject?, action: Selector?) {
        self.init()
        self._target = target
        self._action = action
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }
    
    public override func layout() {
        super.layout()
        self._btn.frame = self.bounds
        switch self.state {
        case State.Check:
            self._btn.image = BAXCTheme.templateImage(named: "check-white")
            if #available(OSX 10.14, *) {
                self._btn.contentTintColor = BAXCTheme.accentText
            }
            self._applyBox(background: BAXCTheme.checkBoxOn, border: NSColor.clear)
            break
        case State.Part:
            self._btn.image = BAXCTheme.templateImage(named: "minus-white")
            if #available(OSX 10.14, *) {
                self._btn.contentTintColor = BAXCTheme.accentText
            }
            self._applyBox(background: BAXCTheme.checkBoxPart, border: NSColor.clear)
            break
        default:
            self._btn.image = nil
            // 未选中时用白底加描边，而不是一块灰色实心块
            self._applyBox(background: BAXCTheme.checkBoxOff, border: BAXCTheme.controlBorder)
            break
        }
    }
    
    private func _applyBox(background: NSColor, border: NSColor) {
        (self._btn.cell as! NSButtonCell).backgroundColor = background
        self._btn.layer?.backgroundColor = background.cgColor
        self._btn.layer?.borderColor = border.cgColor
        self._btn.layer?.borderWidth = border == NSColor.clear ? 0 : 1
    }
    
    public override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        self.needsLayout = true
    }
}

extension BAXCTPCheckBox {
    @objc private func _onBtnSelected(_ sender: NSButton?) {
        if self._target != nil && self._action != nil && self._target!.responds(to: self._action!) {
            self._target!.perform(self._action!, with: self)
        }
    }
}
