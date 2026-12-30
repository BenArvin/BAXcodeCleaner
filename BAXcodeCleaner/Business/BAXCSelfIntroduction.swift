//
//  BAXCSelfIntroductionManager.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2019/12/31.
//  Copyright © 2019 BenArvin. All rights reserved.
//

import Cocoa

private class BAXCSelfIntroductionVC: NSViewController, NSTextViewDelegate {
    private lazy var _titleTextField: NSTextField = {
        let result: NSTextField = NSTextField.init()
        result.isEditable = false
        result.isBordered = false
        result.backgroundColor = NSColor.clear
        result.textColor = BAXCTheme.primaryText
        result.alignment = NSTextAlignment.center
        result.maximumNumberOfLines = 0
        result.lineBreakMode = NSLineBreakMode.byWordWrapping
        result.font = BAXCTheme.titleFont()
        result.stringValue = BAXCDefines.Repo.Name
        return result
    }()
    
    private lazy var _versionTextField: NSTextField = {
        let result: NSTextField = NSTextField.init()
        result.isEditable = false
        result.isBordered = false
        result.backgroundColor = NSColor.clear
        result.textColor = BAXCTheme.secondaryText
        result.alignment = NSTextAlignment.center
        result.maximumNumberOfLines = 0
        result.lineBreakMode = NSLineBreakMode.byWordWrapping
        result.font = BAXCTheme.captionFont()
        result.stringValue = String.init(format: "%@(%@)", Bundle.main.mc_releaseVersion(), Bundle.main.mc_buildVersion())
        return result
    }()
    
    private lazy var _introTextView: NSTextView = {
        let result: NSTextView = NSTextView.init()
        result.isEditable = false
        result.isSelectable = true
        result.backgroundColor = NSColor.clear
        result.alignment = NSTextAlignment.center
        let attrStr: NSMutableAttributedString = NSMutableAttributedString.init()
        attrStr.append(NSAttributedString.init(string: "GitHub: ", attributes: [NSAttributedString.Key.foregroundColor: BAXCTheme.primaryText, NSAttributedString.Key.font: BAXCTheme.bodyFont()]))
        attrStr.append(NSAttributedString.init(string: BAXCDefines.Repo.Address, attributes: [NSAttributedString.Key.link : BAXCDefines.Repo.Address, NSAttributedString.Key.font: BAXCTheme.bodyFont()]))
        result.textStorage?.setAttributedString(attrStr)
        return result
    }()
    
    private lazy var _licenseTextView: NSTextView = {
        let result: NSTextView = NSTextView.init()
        result.isEditable = false
        result.isSelectable = true
        result.backgroundColor = NSColor.clear
        result.alignment = NSTextAlignment.center
        let attrStr: NSMutableAttributedString = NSMutableAttributedString.init()
        attrStr.append(NSAttributedString.init(string: "License: ", attributes: [NSAttributedString.Key.foregroundColor: BAXCTheme.primaryText, NSAttributedString.Key.font: BAXCTheme.bodyFont()]))
        attrStr.append(NSAttributedString.init(string: "GNU GPL", attributes: [NSAttributedString.Key.link : BAXCDefines.Repo.License, NSAttributedString.Key.font: BAXCTheme.bodyFont()]))
        result.textStorage?.setAttributedString(attrStr)
        return result
    }()
    
    override func loadView() {
        let darkView = BADarkView()
        self.view = darkView
        self.view.wantsLayer = true
        self.view.layer!.backgroundColor = BAXCTheme.windowBackground.cgColor
        darkView.onAppearanceChanged = { [weak self] in
            guard let strongSelf = self else { return }
            strongSelf.view.layer?.backgroundColor = BAXCTheme.windowBackground.cgColor
            strongSelf._titleTextField.textColor = BAXCTheme.primaryText
            strongSelf._versionTextField.textColor = BAXCTheme.secondaryText
            strongSelf._refreshAttributedTextOnAppearanceChange()
        }
    }
    
    override func viewWillAppear() {
        super.viewWillAppear()
        if self._titleTextField.superview != self.view {
            self.view.addSubview(self._titleTextField)
            self.view.addSubview(self._versionTextField)
            self.view.addSubview(self._introTextView)
            self.view.addSubview(self._licenseTextView)
        }
    }
    
    override func viewDidAppear() {
        super.viewDidAppear()
    }
    
    override func viewWillLayout() {
        super.viewWillLayout()
        let margin: CGFloat = BAXCTheme.Metrics.pageMargin
        let contentWidth: CGFloat = max(self.view.bounds.width - margin * 2, 0)
        // 两个 TextView 的高度按内容实测。仓库地址在窄窗口里会折成两行，
        // 之前写死 20pt 全靠 NSTextView 不裁剪才碰巧显示出来，换个字号就会丢行。
        var cursorY: CGFloat = self.view.bounds.height - margin - 28
        self._titleTextField.frame = CGRect.init(x: margin, y: cursorY, width: contentWidth, height: 28)
        cursorY = cursorY - 20
        self._versionTextField.frame = CGRect.init(x: margin, y: cursorY, width: contentWidth, height: 18)
        let introHeight: CGFloat = ceil(self._introTextView.attributedString().mc_sizeThatFits(maxWidth: contentWidth, maxHeight: CGFloat.greatestFiniteMagnitude).height) + 4
        cursorY = cursorY - 12 - introHeight
        self._introTextView.frame = CGRect.init(x: margin, y: cursorY, width: contentWidth, height: introHeight)
        let licenseHeight: CGFloat = ceil(self._licenseTextView.attributedString().mc_sizeThatFits(maxWidth: contentWidth, maxHeight: CGFloat.greatestFiniteMagnitude).height) + 4
        cursorY = cursorY - 8 - licenseHeight
        self._licenseTextView.frame = CGRect.init(x: margin, y: cursorY, width: contentWidth, height: licenseHeight)
    }
    
    fileprivate func _refreshAttributedTextOnAppearanceChange() {
        let introAttr: NSMutableAttributedString = NSMutableAttributedString.init()
        introAttr.append(NSAttributedString.init(string: "GitHub: ", attributes: [NSAttributedString.Key.foregroundColor: BAXCTheme.primaryText, NSAttributedString.Key.font: BAXCTheme.bodyFont()]))
        introAttr.append(NSAttributedString.init(string: BAXCDefines.Repo.Address, attributes: [NSAttributedString.Key.link : BAXCDefines.Repo.Address, NSAttributedString.Key.font: BAXCTheme.bodyFont()]))
        self._introTextView.textStorage?.setAttributedString(introAttr)
        
        let licenseAttr: NSMutableAttributedString = NSMutableAttributedString.init()
        licenseAttr.append(NSAttributedString.init(string: "License: ", attributes: [NSAttributedString.Key.foregroundColor: BAXCTheme.primaryText, NSAttributedString.Key.font: BAXCTheme.bodyFont()]))
        licenseAttr.append(NSAttributedString.init(string: "GNU GPL", attributes: [NSAttributedString.Key.link : BAXCDefines.Repo.License, NSAttributedString.Key.font: BAXCTheme.bodyFont()]))
        self._licenseTextView.textStorage?.setAttributedString(licenseAttr)
    }
}

public class BAXCSelfIntroduction: NSObject{

    private var _displaying: Bool = false
    private var _rootVC: BAXCSelfIntroductionVC?
    private var _window: NSWindow?
    private var _rootWC: NSWindowController?
    
    private static let shared: BAXCSelfIntroduction = {
        let instance = BAXCSelfIntroduction()
        return instance
    }()
    
    public class func show() {
        self.shared._show()
    }
}

extension BAXCSelfIntroduction: NSWindowDelegate {
    public func windowWillClose(_ notification: Notification) {
        NSApplication.shared.stopModal()
        self._rootVC = nil
        self._window = nil
        self._rootWC = nil
        self._displaying = false
    }
}

// MARK: - private methods
extension BAXCSelfIntroduction {
    private func _show() {
        if self._displaying == true {
            return
        }
        self._displaying = true
        if self._rootVC == nil {
            self._rootVC = BAXCSelfIntroductionVC()
        }
        
        let width: CGFloat = 300
        let height: CGFloat = floor(width * 0.618)
        if self._window == nil {
            self._window = NSWindow.init(contentViewController: self._rootVC!)
        }
        self._window!.setFrame(NSRect.init(x: floor((NSScreen.main!.frame.width - width) / 2),
                                           y: floor((NSScreen.main!.frame.height - height) / 2),
                                           width: width,
                                           height: height),
                               display: true)
        self._window!.styleMask = [NSWindow.StyleMask.closable, NSWindow.StyleMask.titled]
        self._window!.backingType = NSWindow.BackingStoreType.buffered
        self._window!.title = "About"
        self._window!.delegate = self
        
        if self._rootWC == nil {
            self._rootWC = NSWindowController.init(window: self._window!)
        }
        self._rootWC!.showWindow(self)
        NSApplication.shared.runModal(for: self._window!)
    }
}
