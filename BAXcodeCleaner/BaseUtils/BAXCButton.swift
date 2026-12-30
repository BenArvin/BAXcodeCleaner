//
//  BAXCButton.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2026/12/30.
//  Copyright © 2026 BenArvin. All rights reserved.
//

import Cocoa

/// VSCode 风格的扁平按钮。
///
/// 系统 `NSButton` 的 bezel 样式(圆角胶囊、渐变、阴影)是整套界面里「Mac 味」最重的部分，
/// 和 VSCode 的方正扁平按钮差别最大，所以这里关掉 bezel 自己用 layer 画背景，
/// 并自行处理 hover / pressed / disabled 三种状态。
public class BAXCButton: NSButton {
    
    public enum Style {
        /// 主操作：实心强调色 + 白字
        case primary
        /// 次要操作：浅底 + 描边
        case secondary
        /// 纯图标/文字，无常驻背景，hover 时才出现浅底
        case ghost
    }
    
    public var style: Style = Style.secondary {
        didSet {
            self._refreshAppearance()
        }
    }
    
    private var _text: String = ""
    private var _hovering: Bool = false
    private var _pressed: Bool = false
    private var _trackingArea: NSTrackingArea? = nil
    
    public convenience init(text: String, style: Style, target: AnyObject?, action: Selector?) {
        self.init(frame: NSRect.zero)
        self.style = style
        self.target = target
        self.action = action
        self.setText(text)
    }
    
    public convenience init(icon: NSImage?, target: AnyObject?, action: Selector?) {
        self.init(frame: NSRect.zero)
        self.style = Style.ghost
        self.target = target
        self.action = action
        self.image = icon
        self.imageScaling = NSImageScaling.scaleProportionallyDown
        self.imagePosition = NSControl.ImagePosition.imageOnly
        self._refreshAppearance()
    }
    
    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        self._commonInit()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        self._commonInit()
    }
    
    private func _commonInit() {
        self.isBordered = false
        self.bezelStyle = NSButton.BezelStyle.regularSquare
        self.wantsLayer = true
        self.layer?.cornerRadius = BAXCTheme.Metrics.buttonCornerRadius
        self.layer?.borderWidth = 1
        self.focusRingType = NSFocusRingType.none
        self._refreshAppearance()
    }
    
    public func setText(_ text: String) {
        self._text = text
        self._refreshAppearance()
    }
    
    public override var isEnabled: Bool {
        didSet {
            self._refreshAppearance()
        }
    }
    
    // MARK: 状态跟踪
    
    public override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if self._trackingArea != nil {
            self.removeTrackingArea(self._trackingArea!)
        }
        let area = NSTrackingArea(rect: self.bounds,
                                  options: [NSTrackingArea.Options.mouseEnteredAndExited,
                                            NSTrackingArea.Options.activeInActiveApp],
                                  owner: self,
                                  userInfo: nil)
        self.addTrackingArea(area)
        self._trackingArea = area
    }
    
    public override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        self._hovering = true
        self._refreshAppearance()
    }
    
    public override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        self._hovering = false
        self._refreshAppearance()
    }
    
    public override func highlight(_ flag: Bool) {
        super.highlight(flag)
        self._pressed = flag
        self._refreshAppearance()
    }
    
    public override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        self._refreshAppearance()
    }
    
    public override func layout() {
        super.layout()
        self.layer?.cornerRadius = BAXCTheme.Metrics.buttonCornerRadius
    }
    
    // MARK: 外观刷新
    
    private func _refreshAppearance() {
        self.wantsLayer = true
        let (background, borderColor, textColor) = self._colors()
        self.layer?.backgroundColor = background.cgColor
        self.layer?.borderColor = borderColor.cgColor
        self.layer?.borderWidth = borderColor == NSColor.clear ? 0 : 1
        self.alphaValue = self.isEnabled ? 1.0 : 0.45
        if #available(OSX 10.14, *) {
            self.contentTintColor = textColor
        }
        if self._text.isEmpty == false {
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = NSTextAlignment.center
            self.attributedTitle = NSAttributedString(string: self._text,
                                                      attributes: [NSAttributedString.Key.foregroundColor: textColor,
                                                                   NSAttributedString.Key.font: BAXCTheme.bodyFont(),
                                                                   NSAttributedString.Key.paragraphStyle: paragraph])
        }
    }
    
    /// 返回 (背景色, 描边色, 文字色)
    private func _colors() -> (NSColor, NSColor, NSColor) {
        switch self.style {
        case Style.primary:
            let background: NSColor = self._pressed ? BAXCTheme.accentHover
                : (self._hovering ? BAXCTheme.accentHover : BAXCTheme.accent)
            return (background, NSColor.clear, BAXCTheme.accentText)
        case Style.secondary:
            let background: NSColor = (self._pressed || self._hovering) ? BAXCTheme.secondaryButtonHover
                : BAXCTheme.secondaryButtonBackground
            return (background, BAXCTheme.controlBorder, BAXCTheme.primaryText)
        case Style.ghost:
            if self._pressed || self._hovering {
                return (BAXCTheme.secondaryButtonHover, NSColor.clear, BAXCTheme.primaryText)
            }
            return (NSColor.clear, NSColor.clear, BAXCTheme.secondaryText)
        }
    }
}
