//
//  BAXCTheme.swift
//  BAXcodeCleaner
//
//  Created by BenArvin. All rights reserved.
//

import Cocoa

// MARK: - 主题中心
/// 集中管理整个 App 的语义化颜色、字体与度量。
///
/// 配色取自 VSCode 的 Light Modern / Dark Modern 主题，而不是 macOS 系统语义色：
/// 系统语义色在不同版本上观感差异大，而这里要的是「一眼认出是 VSCode 风格」的稳定外观。
/// App 默认强制浅色(见 `applyDefaultAppearance`)，深色色板保留以便将来放开跟随系统。
public class BAXCTheme {
    
    // MARK: 外观
    
    /// 强制浅色外观。VSCode 风格在浅色下对比关系最清晰，也是本 App 的默认形态。
    public class func applyDefaultAppearance() {
        if #available(OSX 10.14, *) {
            NSApp.appearance = NSAppearance(named: NSAppearance.Name.aqua)
        }
    }
    
    // MARK: 语义颜色
    
    /// 窗口/页面主背景色（对应 VSCode 的侧边栏底色）
    public static var windowBackground: NSColor {
        return self._pick(light: 0xF8F8F8, dark: 0x181818)
    }
    
    /// 卡片/内容区背景色（对应 VSCode 的编辑器底色）
    public static var cardBackground: NSColor {
        return self._pick(light: 0xFFFFFF, dark: 0x1F1F1F)
    }
    
    /// 分隔线与卡片描边
    public static var border: NSColor {
        return self._pick(light: 0xE5E5E5, dark: 0x2B2B2B)
    }
    
    /// 表格内部网格线，比 border 更淡，避免密集行里显得脏
    public static var gridLine: NSColor {
        return self._pick(light: 0xF0F0F0, dark: 0x262626)
    }
    
    /// 主文字颜色
    public static var primaryText: NSColor {
        return self._pick(light: 0x3B3B3B, dark: 0xCCCCCC)
    }
    
    /// 次级文字颜色（提示、副标题、表头等）
    public static var secondaryText: NSColor {
        return self._pick(light: 0x6F6F6F, dark: 0x9D9D9D)
    }
    
    /// 嵌套表格内部背景色
    public static var nestedTableBackground: NSColor {
        return self.cardBackground
    }
    
    /// 表头背景色
    public static var headerBackground: NSColor {
        return self._pick(light: 0xF3F3F3, dark: 0x1F1F1F)
    }
    
    /// 表格行选中背景（无焦点态，对应 list.inactiveSelectionBackground）
    public static var rowSelected: NSColor {
        return self._pick(light: 0xE4E6F1, dark: 0x04395E)
    }
    
    /// 强调色，用于主按钮与选中态（对应 button.background）
    public static var accent: NSColor {
        return self._pick(light: 0x0078D4, dark: 0x0078D4)
    }
    
    /// 强调色悬停态
    public static var accentHover: NSColor {
        return self._pick(light: 0x026EC1, dark: 0x026EC1)
    }
    
    /// 强调色上的文字
    public static var accentText: NSColor {
        return NSColor.white
    }
    
    /// 次级按钮背景
    public static var secondaryButtonBackground: NSColor {
        return self._pick(light: 0xFFFFFF, dark: 0x313131)
    }
    
    /// 次级按钮悬停背景
    public static var secondaryButtonHover: NSColor {
        return self._pick(light: 0xF0F0F0, dark: 0x3C3C3C)
    }
    
    /// 控件描边（按钮、输入框、checkbox）
    public static var controlBorder: NSColor {
        return self._pick(light: 0xCECECE, dark: 0x3C3C3C)
    }
    
    /// 危险操作色（删除确认等）
    public static var danger: NSColor {
        return self._pick(light: 0xA1260D, dark: 0xF48771)
    }
    
    /// 蒙层/弹窗半透明底色（HUD、AutoDismissAlert、ProgressIndicator）
    public static var hudBackground: NSColor {
        if self._isDarkMode() {
            return NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.55)
        }
        return NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.82)
    }
    
    /// 蒙层文字颜色（HUD 内容）
    public static var hudText: NSColor {
        return self.primaryText
    }
    
    /// CheckBox 选中状态背景色
    public static var checkBoxOn: NSColor {
        return self.accent
    }
    
    /// CheckBox 部分选中状态背景色
    public static var checkBoxPart: NSColor {
        return self.accent
    }
    
    /// CheckBox 未选中状态背景色。
    /// VSCode 的 checkbox 未选中时是白底加描边，而不是一块灰色实心块。
    public static var checkBoxOff: NSColor {
        return self._pick(light: 0xFFFFFF, dark: 0x313131)
    }
    
    // MARK: 字体
    
    /// 页面大标题
    public static func titleFont() -> NSFont {
        return NSFont.systemFont(ofSize: 22, weight: NSFont.Weight.semibold)
    }
    
    /// 分组标题
    public static func sectionTitleFont() -> NSFont {
        return NSFont.systemFont(ofSize: 15, weight: NSFont.Weight.semibold)
    }
    
    /// 表格正文、按钮等默认字号。
    /// VSCode 界面字号偏小，原来 18pt 的正文在 20pt 行高里会被压扁。
    public static func bodyFont() -> NSFont {
        return NSFont.systemFont(ofSize: 13, weight: NSFont.Weight.regular)
    }
    
    /// 次级说明文字
    public static func captionFont() -> NSFont {
        return NSFont.systemFont(ofSize: 12, weight: NSFont.Weight.regular)
    }
    
    /// 表头文字
    public static func headerFont() -> NSFont {
        return NSFont.systemFont(ofSize: 11, weight: NSFont.Weight.medium)
    }
    
    /// 路径、尺寸这类需要对齐阅读的内容使用等宽字体，和 VSCode 的编辑区观感一致
    public static func monoFont() -> NSFont {
        if #available(OSX 10.15, *) {
            return NSFont.monospacedSystemFont(ofSize: 12, weight: NSFont.Weight.regular)
        }
        return NSFont.userFixedPitchFont(ofSize: 12) ?? NSFont.systemFont(ofSize: 12)
    }
    
    // MARK: 度量
    
    public struct Metrics {
        /// 卡片与控件统一圆角。VSCode 几乎不用大圆角，2~4px 就够。
        public static let cornerRadius: CGFloat = 4
        public static let buttonCornerRadius: CGFloat = 2
        /// 表格行高
        public static let rowHeight: CGFloat = 24
        /// 表头高度。系统默认值随版本变化，这里钉死，便于提前推算表格总高度。
        public static let headerHeight: CGFloat = 24
        /// 单元格左右内边距
        public static let cellPadding: CGFloat = 8
        /// 页面边距
        public static let pageMargin: CGFloat = 16
    }
    
    // MARK: 图标着色
    
    /// 加载一个图像并将其作为模板图（用于自动跟随当前文字色着色）
    public static func templateImage(named name: String) -> NSImage? {
        let image = NSImage(named: NSImage.Name(name))
        image?.isTemplate = true
        return image
    }
    
    // MARK: 私有工具
    
    private static func _pick(light: Int, dark: Int) -> NSColor {
        return self._isDarkMode() ? NSColor(hex: dark) : NSColor(hex: light)
    }
    
    private static func _isDarkMode() -> Bool {
        if #available(OSX 10.14, *) {
            let appearance = NSApp?.effectiveAppearance ?? NSAppearance.current
            let matched = appearance?.bestMatch(from: [.aqua, .darkAqua])
            return matched == .darkAqua
        }
        return false
    }
}

// MARK: - 颜色构造
extension NSColor {
    /// 以 0xRRGGBB 形式构造颜色，统一走 sRGB，避免 calibrated 色空间带来的偏色。
    public convenience init(hex: Int, alpha: CGFloat = 1.0) {
        let red = CGFloat((hex >> 16) & 0xFF) / 255.0
        let green = CGFloat((hex >> 8) & 0xFF) / 255.0
        let blue = CGFloat(hex & 0xFF) / 255.0
        self.init(srgbRed: red, green: green, blue: blue, alpha: alpha)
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
