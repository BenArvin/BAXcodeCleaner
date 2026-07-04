//
//  BAXCTheme.swift
//  BAXcodeCleaner
//
//  Created by BenArvin. All rights reserved.
//

import Cocoa

// MARK: - 主题中心
/// 集中管理整个 App 的语义化颜色与图标着色，自动跟随系统外观（浅色/深色）。
public class BAXCTheme {
    
    // MARK: 语义颜色
    
    /// 窗口/页面主背景色
    public static var windowBackground: NSColor {
        return NSColor.windowBackgroundColor
    }
    
    /// 主文字颜色
    public static var primaryText: NSColor {
        return NSColor.labelColor
    }
    
    /// 次级文字颜色（提示、副标题等）
    public static var secondaryText: NSColor {
        return NSColor.secondaryLabelColor
    }
    
    /// 嵌套表格内部背景色
    public static var nestedTableBackground: NSColor {
        return NSColor.controlBackgroundColor
    }
    
    /// 蒙层/弹窗半透明底色（HUD、AutoDismissAlert、ProgressIndicator）
    public static var hudBackground: NSColor {
        let isDark = BAXCTheme._isDarkMode()
        if isDark {
            return NSColor(calibratedRed: 0, green: 0, blue: 0, alpha: 0.5)
        } else {
            return NSColor(calibratedWhite: 1.0, alpha: 0.6)
        }
    }
    
    /// 蒙层文字颜色（HUD 内容）
    public static var hudText: NSColor {
        return NSColor.labelColor
    }
    
    /// CheckBox 选中状态背景色
    public static var checkBoxOn: NSColor {
        return NSColor.controlAccentColor
    }
    
    /// CheckBox 部分选中状态背景色
    public static var checkBoxPart: NSColor {
        return NSColor.controlAccentColor.withAlphaComponent(0.85)
    }
    
    /// CheckBox 未选中状态背景色
    public static var checkBoxOff: NSColor {
        let isDark = BAXCTheme._isDarkMode()
        if isDark {
            return NSColor(calibratedRed: 0.373, green: 0.376, blue: 0.38, alpha: 1)
        } else {
            return NSColor(calibratedRed: 0.78, green: 0.78, blue: 0.80, alpha: 1)
        }
    }
    
    // MARK: 图标着色
    
    /// 加载一个图像并将其作为模板图（用于自动跟随当前文字色着色）
    public static func templateImage(named name: String) -> NSImage? {
        let image = NSImage(named: NSImage.Name(name))
        image?.isTemplate = true
        return image
    }
    
    // MARK: 私有工具
    
    private static func _isDarkMode() -> Bool {
        if #available(OSX 10.14, *) {
            let appearance = NSApp.effectiveAppearance
            let matched = appearance.bestMatch(from: [.aqua, .darkAqua])
            return matched == .darkAqua
        }
        return false
    }
}

// MARK: - NSView 主题刷新
extension NSView {
    /// 把当前 layer 的 backgroundColor 同步为某个 NSColor 的 cgColor，自动跟随外观切换。
    public func ba_applyLayerBackground(_ colorProvider: @escaping () -> NSColor) {
        self.wantsLayer = true
        self.layer?.backgroundColor = colorProvider().cgColor
    }
}
