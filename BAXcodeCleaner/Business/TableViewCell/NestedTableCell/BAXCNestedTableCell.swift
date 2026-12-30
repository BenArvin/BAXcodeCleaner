//
//  BAXCNestedTableCell.swift
//  BAXcodeCleaner
//
//  Created by arvinnie on 2020/12/11.
//  Copyright © 2020 BenArvin. All rights reserved.
//

import Cocoa

/// 分组表格。
///
/// 这里的难点是「最后一列的 checkbox 必须常驻可见」：NSTableView 没有冻结列的能力，
/// 只要内容列被拖宽，整张表就会产生横向滚动，checkbox 会被推出可视区。
/// 所以把 checkbox 单独拆成一张贴着右边缘、位于横向滚动容器之外的表格，
/// 内容列的滚动不会影响到它。两张表共用同一个 data source，行高一致，因此行始终对齐；
/// 分组内部本身不做纵向滚动(高度就是全部行的高度)，所以不需要做滚动位置同步。
public class BAXCNestedTableCell: BAXCTableViewCell {
    public static let identifier: String = "BAXCNestedTableCell"
    
    /// checkbox 列宽，同时也是右侧固定区域的宽度。
    /// sub data source 的 defaultWidthFor(column:totalWidth:) 都按 `totalWidth - 30` 分配内容列，
    /// 保持一致才能让内容列初始状态刚好铺满、不产生多余的横向滚动。
    public static let checkBoxColumnWidth: CGFloat = 30
    
    /// 分组标题栏高度。原来是 70，配 24pt 粗体标题，整页只能放下两三个分组；
    /// VSCode 的分组标题是小号 semibold，36 已经够用。
    public static let topBarHeight: CGFloat = 36
    
    /// 表头高度，取自 `BAXCTableHeaderView` 钉死的值。
    /// 二者必须一致，否则 `totalHeight()` 算出来的高度和实际渲染对不上，最后一行会被裁掉。
    public static let headerHeight: CGFloat = BAXCTheme.Metrics.headerHeight
    
    /// 卡片底部留白，让相邻两个分组之间有呼吸感。
    public static let cardBottomSpacing: CGFloat = 12
    
    /// checkbox 边长。行内的 `BAXCCheckBoxCell` 用的也是这个值，
    /// 两者不一致的话左边缘就对不齐。
    public static let checkBoxSize: CGFloat = 16
    
    /// size 列（最后一个内容列）的默认宽度下限，保证 "1023.9MB" 这种长度能完整显示。
    public static let minDefaultSizeColumnWidth: CGFloat = 80
    
    public var dataSource: BAXCTableViewSubDataSource? = nil
    public var delegate: BAXCNestedTableCellDelegate?
    
    private lazy var _tableView: BAXCTableView = {
        let result: BAXCTableView = BAXCTableView.init()
        result.enableKeyEvent = false
        result.backgroundColor = BAXCTheme.nestedTableBackground
        result.delegate = self
        result.dataSource = self
        result.menu = self._tableViewMenu
        // 系统默认会在拖宽某一列时压缩最后一列，size 列会被挤到只剩最小宽度、内容显示不全。
        // 关掉之后列宽由 `_applyColumnWidths` 统一管理。
        result.columnAutoresizingStyle = .noColumnAutoresizing
        // VSCode 的列表只有一条极淡的横向分隔，没有竖向网格线
        result.gridStyleMask = [NSTableView.GridLineStyle.solidHorizontalGridLineMask]
        result.gridColor = BAXCTheme.gridLine
        result.intercellSpacing = NSSize.init(width: 0, height: 1)
        result.headerView = BAXCTableHeaderView.init()
        result.disallowAutoScroll = true
        if #available(OSX 11.0, *) {
            result.style = .fullWidth
        }
        return result
    }()
    
    private lazy var _tableViewMenu: NSMenu = {
        let result: NSMenu = NSMenu.init()
        result.addItem(NSMenuItem.init(title: "Copy", action: #selector(_onCopyMenuItemSelected), keyEquivalent: ""))
        result.addItem(NSMenuItem.init(title: "Show in Finder", action: #selector(_onShowInFinderMenuItemSelected), keyEquivalent: ""))
        return result
    }()
    
    /// 固定在右侧、不参与横向滚动的 checkbox 表格。
    private lazy var _checkBoxTableView: BAXCTableView = {
        let result: BAXCTableView = BAXCTableView.init()
        result.enableKeyEvent = false
        result.backgroundColor = BAXCTheme.nestedTableBackground
        result.delegate = self
        result.dataSource = self
        result.menu = self._tableViewMenu
        // VSCode 的列表只有一条极淡的横向分隔，没有竖向网格线
        result.gridStyleMask = [NSTableView.GridLineStyle.solidHorizontalGridLineMask]
        result.gridColor = BAXCTheme.gridLine
        result.intercellSpacing = NSSize.init(width: 0, height: 1)
        result.headerView = BAXCTableHeaderView.init()
        result.disallowAutoScroll = true
        if #available(OSX 11.0, *) {
            result.style = .fullWidth
        }
        return result
    }()
    
    private var _columnsSetted: Bool = false
    private var _columns: [NSTableColumn] = []
    private var _checkBoxColumns: [NSTableColumn] = []
    /// 当前列结构是按哪个 data source 建的，用于判断复用后是否需要重建。
    private weak var _columnsOwner: BAXCTableViewSubDataSource? = nil
    /// 两张表互相同步选中态时用于防止回环。
    private var _syncingSelection: Bool = false
    /// 代码正在设置列宽，用于和用户拖动列宽区分开。
    private var _applyingColumnWidths: Bool = false
    
    private lazy var _tableContainerView: BAScrollView = {
        let result: BAScrollView = BAScrollView.init()
        result.documentView = self._tableView
        result.hasVerticalScroller = false
        result.hasHorizontalScroller = true
        // 必须自动隐藏 + 悬浮样式：
        // 之前是常驻的传统滚动条，在卡片底部占掉 15pt，把最后一行硬生生裁掉一半。
        // 卡片高度是按「表头 + 行高」精确算出来的，容不下额外的滚动条轨道。
        result.autohidesScrollers = true
        result.scrollerStyle = NSScroller.Style.overlay
        result.enableXScroll = true
        result.enableYScroll = false
        // 卡片高度正好装下所有行，横向滑动时也不要带出纵向回弹
        result.verticalScrollElasticity = NSScrollView.Elasticity.none
        return result
    }()
    
    /// checkbox 表格的容器，两个方向都禁止滚动，滚轮事件直接透传给外层列表。
    private lazy var _checkBoxContainerView: BAScrollView = {
        let result: BAScrollView = BAScrollView.init()
        result.documentView = self._checkBoxTableView
        result.hasVerticalScroller = false
        result.hasHorizontalScroller = false
        result.autohidesScrollers = true
        result.enableXScroll = false
        result.enableYScroll = false
        // 卡片高度正好装下所有行，横向滑动时也不要带出纵向回弹
        result.verticalScrollElasticity = NSScrollView.Elasticity.none
        return result
    }()
    
    private lazy var _topBar: NSView = {
        let result: NSView = NSView.init()
        return result
    }()
    
    /// 卡片容器：白底 + 1px 描边 + 小圆角，把两张表格裹在一起，
    /// 视觉上才像 VSCode 的一个面板，而不是直接飘在页面背景上的裸表格。
    private lazy var _cardView: NSView = {
        let result: NSView = NSView.init()
        result.wantsLayer = true
        result.layer?.backgroundColor = BAXCTheme.cardBackground.cgColor
        result.layer?.borderColor = BAXCTheme.border.cgColor
        result.layer?.borderWidth = 1
        result.layer?.cornerRadius = BAXCTheme.Metrics.cornerRadius
        result.layer?.masksToBounds = true
        return result
    }()
    
    private lazy var _titleTextField: NSTextField = {
        let result: NSTextField = NSTextField.init()
        result.isEditable = false
        result.isBordered = false
        result.backgroundColor = NSColor.clear
        result.textColor = BAXCTheme.primaryText
        result.alignment = NSTextAlignment.left
        result.maximumNumberOfLines = 1
        result.lineBreakMode = NSLineBreakMode.byTruncatingTail
        result.font = BAXCTheme.sectionTitleFont()
        return result
    }()
    
    private lazy var _sizeTextField: NSTextField = {
        let result: NSTextField = NSTextField.init()
        result.isEditable = false
        result.isBordered = false
        result.backgroundColor = NSColor.clear
        result.textColor = BAXCTheme.secondaryText
        result.alignment = NSTextAlignment.left
        result.maximumNumberOfLines = 1
        result.lineBreakMode = NSLineBreakMode.byClipping
        result.font = BAXCTheme.captionFont()
        return result
    }()
    
    /// 说明按钮。用带圆圈的问号图标（SF Symbols），比裸的「?」更容易看出是答疑入口；
    /// 保持 ghost 样式，平时无底色、hover 才浮出浅灰底。
    private lazy var _tipsBtn: BAXCButton = {
        var icon: NSImage? = nil
        if #available(OSX 11.0, *) {
            icon = NSImage(systemSymbolName: "questionmark.circle", accessibilityDescription: "Help")
            icon = icon?.withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 14, weight: .regular))
        } else {
            icon = self._makeCircleHelpImage()
        }
        icon?.isTemplate = true
        let result: BAXCButton = BAXCButton(icon: icon, target: self, action: #selector(onTipsBtnSelected(_:)))
        result.toolTip = "Help"
        return result
    }()
    
    /// 10.15 没有 SF Symbols，自绘一个圆圈问号作为兜底。
    private func _makeCircleHelpImage() -> NSImage {
        let size: CGFloat = 16
        let image = NSImage(size: NSSize.init(width: size, height: size), flipped: true) { rect in
            let circle = NSBezierPath(ovalIn: rect.insetBy(dx: 1.2, dy: 1.2))
            circle.lineWidth = 1.3
            NSColor.black.setStroke()
            circle.stroke()
            let attrs: [NSAttributedString.Key: Any] = [NSAttributedString.Key.font: NSFont.systemFont(ofSize: 10, weight: .semibold),
                                                        NSAttributedString.Key.foregroundColor: NSColor.black]
            let text = "?" as NSString
            let ts = text.size(withAttributes: attrs)
            text.draw(in: NSRect.init(x: (size - ts.width) / 2, y: (size - ts.height) / 2, width: ts.width, height: ts.height), withAttributes: attrs)
            return true
        }
        return image
    }
    
    private lazy var _selAllCheckBox: BAXCTPCheckBox = {
        let result: BAXCTPCheckBox = BAXCTPCheckBox.init(target: self, action: #selector(_onSelAllCheckBoxSelected(_:)))
        result.state = BAXCTPCheckBox.State.Uncheck
        return result
    }()
    
    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        self.wantsLayer = true
        self.layer!.backgroundColor = NSColor.clear.cgColor
        self.addSubview(self._topBar)
        self._topBar.addSubview(self._titleTextField)
        self._topBar.addSubview(self._sizeTextField)
        self._topBar.addSubview(self._tipsBtn)
        self._topBar.addSubview(self._selAllCheckBox)
        self.addSubview(self._cardView)
        self._cardView.addSubview(self._tableContainerView)
        self._cardView.addSubview(self._checkBoxContainerView)
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }
    
    public override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        self._tableView.backgroundColor = BAXCTheme.nestedTableBackground
        self._checkBoxTableView.backgroundColor = BAXCTheme.nestedTableBackground
        self._titleTextField.textColor = BAXCTheme.primaryText
        self._sizeTextField.textColor = BAXCTheme.secondaryText
        self._cardView.layer?.backgroundColor = BAXCTheme.cardBackground.cgColor
        self._cardView.layer?.borderColor = BAXCTheme.border.cgColor
        self._tableView.gridColor = BAXCTheme.gridLine
        self._checkBoxTableView.gridColor = BAXCTheme.gridLine
    }
    
    public override func prepareForReuse() {
        super.prepareForReuse()
        self.dataSource = nil
        self._removeAllColumns()
    }
    
    private func _removeAllColumns() {
        self._columnsOwner = nil
        for item in self._columns {
            self._tableView.removeTableColumn(item)
        }
        self._columns.removeAll()
        for item in self._checkBoxColumns {
            self._checkBoxTableView.removeTableColumn(item)
        }
        self._checkBoxColumns.removeAll()
    }
    
    public override func layout() {
        super.layout()
        
        guard let dataSource = self.dataSource else {
            // cell 被复用后、重新绑定 data source 之前也会走到 layout，这里不能强解包。
            return
        }
        
        self._titleTextField.stringValue = dataSource.title()
        
        var newState = BAXCTPCheckBox.State.Part
        if dataSource.isAllChecked() == true {
            if dataSource.numberOfRows() == 0 {
                newState = BAXCTPCheckBox.State.Uncheck
            } else {
                newState = BAXCTPCheckBox.State.Check
            }
        } else if dataSource.isNoneChecked() == true {
            newState = BAXCTPCheckBox.State.Uncheck
        }
        self._selAllCheckBox.state = newState
        
        let (totalSize, selectedSize) = dataSource.size()
        self._updateSizeTextField(total: totalSize, selected: selectedSize)
        
        // 用控件自己的 sizeThatFits 而不是 attributedString 的 boundingRect：
        // 后者不含 NSTextField 的内部留白，算出来比实际需要窄几个点，
        // 结果每个分组标题都被截成了 "Derived D..." 这种样子。
        let titleStrSize: CGSize = self._titleTextField.sizeThatFits(NSSize.init(width: CGFloat.greatestFiniteMagnitude, height: 0))
        let sizeStrSize: CGSize = self._sizeTextField.sizeThatFits(NSSize.init(width: CGFloat.greatestFiniteMagnitude, height: 0))
        let topBarHeight: CGFloat = BAXCNestedTableCell.topBarHeight
        let bottomSpacing: CGFloat = BAXCNestedTableCell.cardBottomSpacing
        let checkBoxWidth: CGFloat = BAXCNestedTableCell.checkBoxColumnWidth
        let borderWidth: CGFloat = 1
        
        // 自下而上：卡片下方留白 -> 卡片 -> 标题栏
        let cardHeight: CGFloat = max(self.bounds.height - topBarHeight - bottomSpacing, 0)
        self._cardView.frame = CGRect.init(x: 0, y: bottomSpacing, width: self.bounds.width, height: cardHeight)
        self._topBar.frame = CGRect.init(x: 0, y: self._cardView.frame.maxY, width: self.bounds.width, height: topBarHeight)
        
        // 卡片有 1px 描边，内部两张表要让出来，否则表头会把描边盖掉。
        let innerWidth: CGFloat = max(self._cardView.frame.width - borderWidth * 2, 0)
        let innerHeight: CGFloat = max(cardHeight - borderWidth * 2, 0)
        let contentWidth: CGFloat = max(innerWidth - checkBoxWidth, 0)
        // 内容区让出右侧固定宽度，checkbox 区贴右边缘，二者互不重叠。
        self._tableContainerView.frame = CGRect.init(x: borderWidth, y: borderWidth, width: contentWidth, height: innerHeight)
        self._checkBoxContainerView.frame = CGRect.init(x: borderWidth + contentWidth, y: borderWidth, width: checkBoxWidth, height: innerHeight)
        
        // 标题栏内部整体垂直居中，标题 / 容量 / 说明按钮从左往右依次排开
        let titleWidth: CGFloat = min(ceil(titleStrSize.width) + 2, max(self.bounds.width - checkBoxWidth - 20, 0))
        let titleHeight: CGFloat = ceil(titleStrSize.height) + 2
        self._titleTextField.frame = CGRect.init(x: 0, y: floor((topBarHeight - titleHeight) / 2), width: titleWidth, height: titleHeight)
        let sizeHeight: CGFloat = ceil(sizeStrSize.height) + 2
        self._sizeTextField.frame = CGRect.init(x: self._titleTextField.frame.maxX + 8, y: floor((topBarHeight - sizeHeight) / 2), width: ceil(sizeStrSize.width) + 2, height: sizeHeight)
        self._tipsBtn.frame = CGRect.init(x: self._sizeTextField.frame.maxX + 5, y: floor((topBarHeight - 20) / 2), width: 20, height: 20)
        self._layoutSelAllCheckBox(topBarHeight: topBarHeight, checkBoxWidth: checkBoxWidth)
        
        let columnCount: Int = dataSource.numberOfColumns()
        // layout 会被反复调用，之前这里每次都无条件 addTableColumn，列被成倍叠加，
        // 表格实际宽度远超可视区，一打开就带着横向滚动条 —— 这正是 checkbox 被挤出视野的放大器。
        // 列结构只跟 data source 有关，已经建好就不要重建。
        if self._columnsOwner === dataSource && self._columns.count + self._checkBoxColumns.count == columnCount {
            self._applyColumnWidths()
            self._tableView.reloadData()
            self._checkBoxTableView.reloadData()
            return
        }
        self._removeAllColumns()
        self._columnsOwner = dataSource
        
        let checkBoxColumnIndex: Int = columnCount - 1
        for column in 0..<columnCount {
            let item: NSTableColumn = NSTableColumn.init(identifier: NSUserInterfaceItemIdentifier.init(String.init(format: "%d", column)))
            item.headerCell = BAXCTableHeaderCell.init()
            if column == checkBoxColumnIndex {
                // 固定列不允许拖动，宽度写死，标题留空。
                item.minWidth = checkBoxWidth
                item.maxWidth = checkBoxWidth
                item.width = checkBoxWidth
                item.resizingMask = []
                item.headerCell.title = " "
                dataSource.update(width: checkBoxWidth, for: column)
                self._checkBoxColumns.append(item)
                self._checkBoxTableView.addTableColumn(item)
                continue
            }
            item.minWidth = dataSource.minWidthFor(column: column)
            item.maxWidth = dataSource.maxWidthFor(column: column)
            item.headerCell.title = dataSource.titleFor(column: column)
            self._columns.append(item)
            self._tableView.addTableColumn(item)
        }
        self._applyColumnWidths()
        self._tableView.reloadData()
        self._checkBoxTableView.reloadData()
        // 列刚建好，这时才能问到真实的列矩形，重新摆一次全选框
        self._layoutSelAllCheckBox(topBarHeight: topBarHeight, checkBoxWidth: checkBoxWidth)
    }
}

extension BAXCNestedTableCell {
    /// 把分组标题栏右侧的全选框摆到和行内 checkbox 完全相同的竖线上。
    ///
    /// 不能按容器坐标自己算：NSTableView 的行 cell 并不是从 x=0 开始的，
    /// 它会自己留一点内缩，算出来会差几个点。所以直接问表格要第 0 行第 0 列的实际矩形。
    /// 列还没建好时先用容器居中兜底，建好后会再调用一次修正。
    private func _layoutSelAllCheckBox(topBarHeight: CGFloat, checkBoxWidth: CGFloat) {
        let size: CGFloat = BAXCNestedTableCell.checkBoxSize
        var originX: CGFloat = self._checkBoxContainerView.frame.minX + floor((checkBoxWidth - size) / 2)
        if self._checkBoxTableView.numberOfColumns > 0 && self._checkBoxTableView.numberOfRows > 0 {
            let columnRect: CGRect = self._checkBoxTableView.frameOfCell(atColumn: 0, row: 0)
            originX = self._checkBoxTableView.convert(columnRect, to: self).minX + floor((columnRect.width - size) / 2)
        }
        self._selAllCheckBox.frame = CGRect.init(x: originX, y: floor((topBarHeight - size) / 2), width: size, height: size)
    }
}

// MARK: - 内容列宽度
extension BAXCNestedTableCell {
    /// 设置内容列的宽度。
    ///
    /// 用户没拖过列宽时，按 data source 的默认比例铺满内容区，窗口缩放后重新计算；
    /// 拖过之后（`columnEverSetted`）使用保存下来的宽度，超出部分靠横向滚动查看。
    private func _applyColumnWidths() {
        guard let dataSource = self.dataSource, self._columns.isEmpty == false else {
            return
        }
        self._applyingColumnWidths = true
        defer {
            self._applyingColumnWidths = false
        }
        let count: Int = self._columns.count
        if dataSource.columnEverSetted == true {
            for index in 0..<count {
                self._columns[index].width = dataSource.widthFor(column: index)
            }
        } else {
            let available: CGFloat = self._availableColumnsWidth()
            var widths: [CGFloat] = (0..<count).map { dataSource.defaultWidthFor(column: $0, totalWidth: available + BAXCNestedTableCell.checkBoxColumnWidth) }
            widths[count - 1] = max(widths[count - 1], BAXCNestedTableCell.minDefaultSizeColumnWidth)
            // 差额由最宽的一列（path）吸收，正好铺满、不会凭空多出横向滚动条
            let widest: Int = widths.indices.max(by: { widths[$0] < widths[$1] }) ?? 0
            widths[widest] += available - widths.reduce(0, +)
            for index in 0..<count {
                self._columns[index].width = floor(max(widths[index], self._columns[index].minWidth))
            }
        }
        self._fillWithLastColumn()
    }
    
    /// 内容列总宽不足时，用最后一列补满右侧空白；足够时恢复它本来的宽度。
    private func _fillWithLastColumn() {
        guard let dataSource = self.dataSource, let last = self._columns.last else {
            return
        }
        let others: CGFloat = self._columns.dropLast().reduce(0) { $0 + $1.width }
        let natural: CGFloat = dataSource.columnEverSetted ? dataSource.widthFor(column: self._columns.count - 1) : last.width
        last.width = max(natural, floor(self._availableColumnsWidth() - others))
    }
    
    /// 内容区里真正能分给各列的宽度，要扣掉表格样式自带的左右内缩。
    private func _availableColumnsWidth() -> CGFloat {
        let columnsWidth: CGFloat = self._columns.reduce(0) { $0 + $1.width }
        let inset: CGFloat = max(ceil(self._tableView.rect(ofColumn: self._columns.count - 1).maxX - columnsWidth), 0)
        return max(self._tableContainerView.frame.width - inset, 0)
    }
    
    /// 用户拖动列宽。把宽度记到 data source 上，列表刷新重建 cell 后才不会丢。
    public func tableViewColumnDidResize(_ notification: Notification) {
        guard self._applyingColumnWidths == false,
              let dataSource = self.dataSource,
              notification.object as? NSTableView === self._tableView,
              let column = notification.userInfo?["NSTableColumn"] as? NSTableColumn,
              let resized = self._columns.firstIndex(of: column) else {
            return
        }
        // 拖动其他列时，自动补宽的最后一列也会补发一次通知，那不是用户设置的宽度，不能保存。
        let dragging: Int = self._tableView.headerView?.resizedColumn ?? -1
        if dragging >= 0 && dragging < self._tableView.numberOfColumns && self._tableView.tableColumns[dragging] !== column {
            return
        }
        if dataSource.columnEverSetted == false {
            for (index, item) in self._columns.enumerated() {
                dataSource.update(width: item.width, for: index)
            }
            dataSource.columnEverSetted = true
        }
        dataSource.update(width: column.width, for: resized)
        self._applyingColumnWidths = true
        self._fillWithLastColumn()
        self._applyingColumnWidths = false
        if resized == self._columns.count - 1 {
            // 最后一列拖得比剩余空间还窄时会被补回来，按实际显示的宽度保存
            dataSource.update(width: column.width, for: resized)
        }
    }
}

extension BAXCNestedTableCell {
    /// 不含任何数据行时分组占据的高度：标题栏 + 表头 + 卡片上下描边 + 卡片下方留白。
    /// 以前是写死的 `70 + 45`，和实际渲染并不对应；现在由各部分实际尺寸推导，
    /// 改动标题栏或表头高度时不用再回头调这里。
    public class func minHeight() -> CGFloat {
        return self.topBarHeight + self.headerHeight + 2 + self.cardBottomSpacing
    }
}

// MARK: - selector methods
extension BAXCNestedTableCell {
    @objc private func _onSelAllCheckBoxSelected(_ sender: NSButton?) {
        if self.delegate != nil {
            self.delegate!.onNestedCellCheckAllBoxSelected(cell: self)
        }
    }
    
    @objc public func onTipsBtnSelected(_ sender: NSButton?) {
        if self.delegate != nil {
            self.delegate!.onNestedCellTipsBtnSelected(cell: self)
        }
    }
    
    @objc private func _onCopyMenuItemSelected() {
        let row = self._clickedRow()
        if self.delegate != nil {
            self.delegate!.onNestedCellCopyMenuItemSelected(cell: self, innerRow: row)
        }
    }
    
    @objc private func _onShowInFinderMenuItemSelected() {
        let row = self._clickedRow()
        if self.delegate != nil {
            self.delegate!.onNestedCellShowInFinderMenuItemSelected(cell: self, innerRow: row)
        }
    }
    
    /// 两张表共用一份右键菜单，只有被点中的那张表会给出有效行号。
    private func _clickedRow() -> Int {
        if self._tableView.clickedRow >= 0 {
            return self._tableView.clickedRow
        }
        return self._checkBoxTableView.clickedRow
    }
}

extension BAXCNestedTableCell: NSTableViewDelegate {
    public func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        if self.dataSource == nil {
            return 0
        } else {
            return self.dataSource!.height(for: row)
        }
    }
    
    public func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool {
        return true
    }
    
    public func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        return BAXCTableRowView.init()
    }
    
    /// 鼠标按下（以及按住拖动）时触发。`selectionDidChange` 要等松开鼠标才来，
    /// 只监听它的话，另一张表的高亮会慢半拍。
    public func tableViewSelectionIsChanging(_ notification: Notification) {
        self._syncSelection(notification)
    }
    
    public func tableViewSelectionDidChange(_ notification: Notification) {
        self._syncSelection(notification)
    }
    
    /// 拆成两张表后选中态是各自独立的，这里互相同步一下，
    /// 否则点一行只有左半边高亮、右侧 checkbox 区看起来像是断开的。
    private func _syncSelection(_ notification: Notification) {
        if self._syncingSelection == true {
            return
        }
        guard let source = notification.object as? NSTableView else {
            return
        }
        let target: NSTableView = (source === self._tableView) ? self._checkBoxTableView : self._tableView
        self._syncingSelection = true
        target.selectRowIndexes(source.selectedRowIndexes, byExtendingSelection: false)
        self._syncingSelection = false
    }
}

extension BAXCNestedTableCell: NSTableViewDataSource {
    public func numberOfRows(in tableView: NSTableView) -> Int {
        if self.dataSource == nil {
            return 0
        } else {
            return self.dataSource!.numberOfRows()
        }
    }
    
    public func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let dataSource = self.dataSource, let tableColumn = tableColumn else {
            return nil
        }
        if row < 0 || row >= dataSource.numberOfRows() {
            return nil
        }
        let columnID: String = tableColumn.identifier.rawValue
        let column: Int = Int(columnID) ?? 0
        var cell: NSTableCellView? = tableView.makeView(withIdentifier: NSUserInterfaceItemIdentifier.init(columnID), owner: self) as? NSTableCellView
        if cell == nil {
            cell = dataSource.cell(for: row, column: column, delegate: self)
        }
        guard let resultCell = cell else {
            return nil
        }
        dataSource.setContent(for: resultCell, row: row, column: column)
        return resultCell
    }
}

extension BAXCNestedTableCell: BAXCCheckBoxCellDelegate {
    public func onCheckBoxSelected(cell: BAXCCheckBoxCell) -> BAXCTPCheckBox.State {
        // checkbox cell 现在挂在固定列表格上，行号必须从那张表取。
        let row = self._checkBoxTableView.row(for: cell)
        if self.delegate != nil {
            return self.delegate!.onNestedCellCheckBoxSelected(cell: self, innerRow: row)
        } else {
            return cell.state
        }
    }
}

extension BAXCNestedTableCell {
    private func _updateSizeTextField(total: Int, selected: Int) {
        if total == 0 && selected == 0 {
            self._sizeTextField.stringValue = ""
        } else if selected == 0 {
            self._sizeTextField.stringValue = String.init(format: "total: %@", String.init(fromSize: total))
        } else {
            self._sizeTextField.stringValue = String.init(format: "total: %@ / selected: %@", String.init(fromSize: total), String.init(fromSize: selected))
        }
    }
}
