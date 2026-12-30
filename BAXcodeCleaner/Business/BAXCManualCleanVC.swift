//
//  BAXCManualCleanVC.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2019/12/25.
//  Copyright © 2019 BenArvin. All rights reserved.
//

import Cocoa

class BAXCManualCleanVC: BAViewController {
    private lazy var _tableView: BAXCTableView = {
        let result: BAXCTableView = BAXCTableView.init()
        result.enableKeyEvent = false
        result.delegate = self
        result.dataSource = self
        result.headerView = nil
        result.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        result.backgroundColor = NSColor.clear
        // 分组之间的留白由卡片自己的 cardBottomSpacing 负责，表格不要再加一层
        result.intercellSpacing = NSSize.init(width: 0, height: 0)
        if #available(OSX 11.0, *) {
            // 默认的 .automatic 会让行左右各内缩 16pt，卡片因此比顶部工具栏窄 32pt，
            // 全选框和分组里的 checkbox 列就对不上了。
            result.style = .fullWidth
        }
        return result
    }()
    
    private lazy var _tableViewColumn0: NSTableColumn = {
        let result: NSTableColumn = NSTableColumn.init(identifier: NSUserInterfaceItemIdentifier.init("0"))
        result.title = " "
        result.minWidth = 50
        return result
    }()
    
    private lazy var _tableContainerView: NSScrollView = {
        let result: NSScrollView = NSScrollView.init()
        result.documentView = self._tableView
        result.drawsBackground = false
        result.hasVerticalScroller = false
        result.hasHorizontalScroller = false
        result.autohidesScrollers = true
        return result
    }()
    
    private lazy var _topBar: NSView = {
        let result: NSView = NSView.init()
        return result
    }()
    
    /// 工具栏与内容之间的分隔线。VSCode 的面板之间都是一条 1px 实线，
    /// 没有它的话工具栏和表格会糊成一片。
    private lazy var _topSeparator: NSView = {
        let result: NSView = NSView.init()
        result.wantsLayer = true
        result.layer?.backgroundColor = BAXCTheme.border.cgColor
        return result
    }()
    
    /// 底部操作区上方的分隔线
    private lazy var _bottomSeparator: NSView = {
        let result: NSView = NSView.init()
        result.wantsLayer = true
        result.layer?.backgroundColor = BAXCTheme.border.cgColor
        return result
    }()
    
    private lazy var _refreshBtn: BAXCButton = {
        let result: BAXCButton = BAXCButton.init(icon: BAXCTheme.templateImage(named: "refresh-white"), target: self, action: #selector(_onRefreshBtnSelected(_:)))
        result.toolTip = "Scan again"
        return result
    }()
    
    private lazy var _selAllCheckBox: BAXCTPCheckBox = {
        let result: BAXCTPCheckBox = BAXCTPCheckBox.init(target: self, action: #selector(_onSelAllCheckBoxSelected(_:)))
        result.state = BAXCTPCheckBox.State.Uncheck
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
        result.lineBreakMode = NSLineBreakMode.byTruncatingTail
        result.font = BAXCTheme.bodyFont()
        return result
    }()
    
    private lazy var _cleanBtn: BAXCButton = {
        let result: BAXCButton = BAXCButton.init(text: "Clean", style: BAXCButton.Style.primary, target: self, action: #selector(_onCleanBtnSelected(_:)))
        return result
    }()
    
    /// 所有分组都没有内容时的占位提示，避免只剩一片空白让人以为是卡住了。
    private lazy var _emptyTipsTextField: NSTextField = {
        let result: NSTextField = NSTextField.init()
        result.isEditable = false
        result.isBordered = false
        result.isSelectable = false
        result.backgroundColor = NSColor.clear
        result.textColor = BAXCTheme.secondaryText
        result.alignment = NSTextAlignment.center
        result.maximumNumberOfLines = 0
        result.lineBreakMode = NSLineBreakMode.byWordWrapping
        result.font = BAXCTheme.bodyFont()
        result.stringValue = "Nothing to clean. 🎉"
        result.isHidden = true
        return result
    }()
    
    private var _scanFinished: Bool = false
    
    private lazy var _loadingView: BAXCProgressIndicator = {
        let result: BAXCProgressIndicator = BAXCProgressIndicator.init()
        result.hide()
        return result
    }()
    
    private lazy var _dataSource: BAXCTableViewDataSource = {
        let result: BAXCTableViewDataSource = BAXCTableViewDataSource()
        result.delegate = self
        return result
    }()
    
    override func viewDidLoad() {
        super.viewDidLoad()
    }
    
    public override func onEffectiveAppearanceChanged() {
        super.onEffectiveAppearanceChanged()
        self._sizeTextField.textColor = BAXCTheme.secondaryText
        self._emptyTipsTextField.textColor = BAXCTheme.secondaryText
        self._topSeparator.layer?.backgroundColor = BAXCTheme.border.cgColor
        self._bottomSeparator.layer?.backgroundColor = BAXCTheme.border.cgColor
    }
    
    override func viewWillAppear() {
        super.viewWillAppear()
        if self._tableContainerView.superview != self.view {
            self.view.addSubview(self._topBar)
            self._topBar.addSubview(self._refreshBtn)
            self._topBar.addSubview(self._selAllCheckBox)
            self._topBar.addSubview(self._sizeTextField)
            self.view.addSubview(self._topSeparator)
            self.view.addSubview(self._bottomSeparator)
            self.view.addSubview(self._tableContainerView)
            self.view.addSubview(self._emptyTipsTextField)
            self.view.addSubview(self._cleanBtn)
            self.view.addSubview(self._loadingView)
            
            self._tableView.addTableColumn(self._tableViewColumn0)
            
            self._refresh()
        }
    }
    
    override func viewDidAppear() {
        super.viewDidAppear()
    }
    
    override func viewWillLayout() {
        super.viewWillLayout()
        self._setElementsFrame()
        self._tableView.reloadData()
    }
}

extension BAXCManualCleanVC: NSTableViewDelegate {
    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        return self._dataSource.dataSourceForkind(row)?.totalHeight() ?? 0
    }
    
    func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool {
        return false
    }
}

extension BAXCManualCleanVC: NSTableViewDataSource {
    func numberOfRows(in tableView: NSTableView) -> Int {
        return self._dataSource.numberOfKinds()
    }
    
    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        // 行号与可见分组列表之间可能有一帧的落差，取不到就不给 cell，避免下游强解包崩溃。
        guard let subDS = self._dataSource.dataSourceForkind(row) else {
            return nil
        }
        let columnID: String = tableColumn!.identifier.rawValue
        var cell: NSTableCellView? = tableView.makeView(withIdentifier: NSUserInterfaceItemIdentifier.init(columnID), owner: self) as? NSTableCellView
        if cell == nil {
            let cellTmp: BAXCNestedTableCell = BAXCNestedTableCell.init()
            cellTmp.identifier = NSUserInterfaceItemIdentifier.init(BAXCNestedTableCell.identifier)
            cell = cellTmp
        }
        let cellTmp: BAXCNestedTableCell = cell as! BAXCNestedTableCell
        cellTmp.dataSource = subDS
        cellTmp.delegate = subDS
        return cell
    }
}

extension BAXCManualCleanVC: BAXCTableViewDataSourceProtocol {
    func onTipsBtnSelected(cell: NSTableCellView) {
        let row = self._tableView.row(for: cell)
        guard let subDS = self._dataSource.dataSourceForkind(row) else {
            return
        }
        let title = subDS.title()
        let content = subDS.description()
        DispatchQueue.main.async{
            let alert: NSAlert = NSAlert.init()
            alert.alertStyle = NSAlert.Style.informational
            alert.messageText = title
            alert.informativeText = content
            alert.addButton(withTitle: "OK")
            alert.runModal()
        }
    }
    
    func onSectionCheckBtnSelected(cell: NSTableCellView) {
        let row = self._tableView.row(for: cell)
        DispatchQueue.global().async{[weak self] in
            guard let strongSelf = self else {
                return
            }
            strongSelf._dataSource.onCheckEventForSection(row)
        }
    }
    
    func onDatasChanged() {
        var newState = BAXCTPCheckBox.State.Part
        if self._dataSource.isAllChecked() == true {
            newState = BAXCTPCheckBox.State.Check
        } else if self._dataSource.isNoneChecked() == true {
            newState = BAXCTPCheckBox.State.Uncheck
        }
        let (totalSize, selectedSize) = self._dataSource.size()
        let isEmpty: Bool = self._dataSource.numberOfKinds() == 0
        DispatchQueue.main.async{[weak self] in
            guard let strongSelf = self else {
                return
            }
            strongSelf._tableView.reloadData()
            strongSelf._selAllCheckBox.state = newState
            strongSelf._updateSizeTextField(total: totalSize, selected: selectedSize)
            strongSelf._emptyTipsTextField.isHidden = !(strongSelf._scanFinished && isEmpty)
        }
    }

    func onRowCheckBtnSelected(cell: NSTableCellView, innerRow: Int) -> BAXCTPCheckBox.State {
        let row = self._tableView.row(for: cell)
        return self._dataSource.onCheckEventForRow(row: row, innerRow: innerRow)
    }

    func onFoldBtnSelected(cell: NSTableCellView) {
    }
    
    func onCopyMenuItemSelected(cell: NSTableCellView, innerRow: Int) {
        let row = self._tableView.row(for: cell)
        guard let subDS = self._dataSource.dataSourceForkind(row) else {
            return
        }
        let content: String? = subDS.contentForCopy(at: innerRow)
        if content == nil {
            return
        }
        DispatchQueue.main.async{
            NSPasteboard.general.clearContents()
            NSPasteboard.general.writeObjects([content! as NSString])
        }
    }
    
    func onShowInFinderMenuItemSelected(cell: NSTableCellView, innerRow: Int) {
        let row = self._tableView.row(for: cell)
        guard let subDS = self._dataSource.dataSourceForkind(row) else {
            return
        }
        let path: String? = subDS.pathForOpen(at: innerRow)
        if path == nil {
            return
        }
        DispatchQueue.main.async{
            NSWorkspace.shared.selectFile(path!, inFileViewerRootedAtPath: "")
        }
    }
}

// MARK: - UI setting
extension BAXCManualCleanVC {
    private func _setElementsFrame() {
        self._loadingView.frame = self.view.bounds
        
        let bounds: CGRect = self.view.bounds
        let margin: CGFloat = BAXCTheme.Metrics.pageMargin
        let barHeight: CGFloat = 36
        let controlHeight: CGFloat = 26
        let checkBoxSize: CGFloat = BAXCNestedTableCell.checkBoxSize
        // 分组卡片的 checkbox 列贴在表格区右边缘，顶部的全选框要和它对齐
        let checkBoxColumnWidth: CGFloat = BAXCNestedTableCell.checkBoxColumnWidth
        
        // 底部操作区：Clean 右对齐，和系统对话框的主按钮位置一致
        let cleanBtnWidth: CGFloat = 96
        let cleanBtnHeight: CGFloat = 28
        let bottomBarHeight: CGFloat = barHeight + 8
        self._cleanBtn.frame = CGRect.init(x: bounds.width - margin - cleanBtnWidth,
                                           y: floor((bottomBarHeight - cleanBtnHeight) / 2),
                                           width: cleanBtnWidth,
                                           height: cleanBtnHeight)
        self._bottomSeparator.frame = CGRect.init(x: 0, y: bottomBarHeight, width: bounds.width, height: 1)
        self._topSeparator.frame = CGRect.init(x: 0, y: bounds.height - barHeight, width: bounds.width, height: 1)
        
        // 中间内容区。分组卡片自己带描边，这里不再额外留左右内缩以外的东西。
        let tableY: CGFloat = self._bottomSeparator.frame.maxY + margin
        self._tableContainerView.frame = CGRect.init(x: margin,
                                                      y: tableY,
                                                      width: max(bounds.width - margin * 2, 0),
                                                      height: max(self._topSeparator.frame.minY - margin - tableY, 0))
        self._emptyTipsTextField.frame = CGRect.init(x: self._tableContainerView.frame.minX,
                                                     y: self._tableContainerView.frame.midY - 10,
                                                     width: self._tableContainerView.frame.width,
                                                     height: 20)
        // 必须先定好容器宽度再让列自适应
        self._tableView.sizeLastColumnToFit()
        
        // 顶部工具栏：刷新 + 容量汇总 +（右侧）全选。
        // 固定按表格容器定位，不要去取第 0 行的矩形：那个矩形左右各有 6pt 内缩，
        // 而且只有列表有内容时才取得到，窗口缩放前后会得到两种结果，全选框就和分组里的 checkbox 错开了。
        let topBarX: CGFloat = self._tableContainerView.frame.minX
        let topBarWidth: CGFloat = self._tableContainerView.frame.width
        self._topBar.frame = CGRect.init(x: topBarX, y: self._topSeparator.frame.minY, width: topBarWidth, height: barHeight)
        self._refreshBtn.frame = CGRect.init(x: 0, y: floor((barHeight - controlHeight) / 2), width: controlHeight, height: controlHeight)
        // 和分组卡片里的 checkbox 列对齐：扣掉卡片的 1px 描边和 checkbox 列宽，再在列内居中
        self._selAllCheckBox.frame = CGRect.init(x: topBarWidth - 1 - checkBoxColumnWidth + floor((checkBoxColumnWidth - checkBoxSize) / 2),
                                                 y: floor((barHeight - checkBoxSize) / 2),
                                                 width: checkBoxSize,
                                                 height: checkBoxSize)
        self._sizeTextField.frame = CGRect.init(x: self._refreshBtn.frame.maxX + 8,
                                                y: floor((barHeight - 18) / 2),
                                                width: max(self._selAllCheckBox.frame.minX - self._refreshBtn.frame.maxX - 16, 0),
                                                height: 18)
    }
}

// MARK: - selector methods
extension BAXCManualCleanVC {
    @objc private func _onSelAllCheckBoxSelected(_ sender: NSButton?) {
        DispatchQueue.global().async{[weak self] in
            guard let strongSelf = self else {
                return
            }
            if strongSelf._dataSource.isAllChecked() {
                strongSelf._dataSource.uncheckAll()
            } else {
                strongSelf._dataSource.checkAll()
            }
        }
    }
    
    @objc private func _onCleanBtnSelected(_ sender: NSButton?) {
        DispatchQueue.global().async{[weak self] in
            guard let strongSelf = self else {
                return
            }
            if strongSelf._dataSource.isNoneChecked() == true {
                return
            }
            let (_, selectedSize) = strongSelf._dataSource.size()
            DispatchQueue.main.async{[weak strongSelf] in
                guard let strongSelf2 = strongSelf else {
                    return
                }
                let alert: NSAlert = NSAlert.init()
                alert.alertStyle = NSAlert.Style.critical
                alert.messageText = "Are you sure you want to clean these files?"
                alert.informativeText = "⚠️ The selected files will be permanently deleted and cannot be recovered. Please make sure you really want to remove them before continuing."
                alert.addButton(withTitle: "Clean")
                alert.addButton(withTitle: "Cancel")
                let res: NSApplication.ModalResponse = alert.runModal()
                if res != NSApplication.ModalResponse.alertFirstButtonReturn {
                    return
                }
                strongSelf2._loadingView.message = "Cleaning..."
                strongSelf2._loadingView.show()
                DispatchQueue.global().asyncAfter(deadline: DispatchTime.now() + 2) { [weak strongSelf2] in
                    guard let strongSelf3 = strongSelf2 else {
                        return
                    }
                    strongSelf3._dataSource.clean { [weak strongSelf3] (successed, errorMsg) in
                        guard let strongSelf4 = strongSelf3 else {
                            return
                        }
                        if successed == false {
                            DispatchQueue.main.async{ [weak strongSelf4] in
                                guard let strongSelf5 = strongSelf4 else {
                                    return
                                }
                                strongSelf5._loadingView.hide()
                                let alert: NSAlert = NSAlert.init()
                                alert.alertStyle = NSAlert.Style.critical
                                alert.messageText = "Clean failed."
                                alert.informativeText = errorMsg == nil ? "Unknown error." : errorMsg!
                                alert.addButton(withTitle: "OK")
                                alert.runModal()
                            }
                            return
                        }
                        DispatchQueue.main.async{[weak strongSelf4] in
                            guard let strongSelf5 = strongSelf4 else {
                                return
                            }
                            strongSelf5._showCleanSuccessAlert(selectedSize)
                        }
                    }
                }
            }
        }
    }
    
    @objc private func _onRefreshBtnSelected(_ sender: NSButton?) {
        self._refresh()
    }
}

// MARK - menuItem methods
extension BAXCManualCleanVC {
    @objc public override func onMenuCleanItemSelected(_ sender: NSButton?) {
        self._onCleanBtnSelected(sender)
    }
    
    @objc public override func onMenuRefreshItemSelected(_ sender: NSButton?) {
        self._onRefreshBtnSelected(sender)
    }
}

// MARK - private methods
extension BAXCManualCleanVC {
    /// 页面上除 loading 以外的内容。空状态提示有自己的显示条件，不在这里控制。
    private func _setContentHidden(_ hidden: Bool) {
        for item in [self._topBar, self._topSeparator, self._tableContainerView, self._bottomSeparator, self._cleanBtn] as [NSView] {
            item.isHidden = hidden
        }
    }
    
    private func _refresh() {
        // 还没有内容时（首次进入，或上次什么都没扫到）页面留白，只显示 loading；
        // 已经有内容时保留在半透明遮罩下面。
        let hasContent: Bool = self._dataSource.numberOfKinds() > 0
        self._scanFinished = false
        self._setContentHidden(hasContent == false)
        self._loadingView.isMaskHidden = hasContent == false
        self._loadingView.show()
        self._loadingView.message = "Searching..."
        self._emptyTipsTextField.isHidden = true
        DispatchQueue.global().async{[weak self] in
            guard let strongSelf = self else {
                return
            }
            strongSelf._dataSource.refresh {[weak strongSelf] in
                guard let strongSelf2 = strongSelf else {
                    return
                }
                DispatchQueue.main.async{[weak strongSelf2] in
                    guard let strongSelf3 = strongSelf2 else {
                        return
                    }
                    strongSelf3._scanFinished = true
                    strongSelf3._setContentHidden(false)
                    strongSelf3._emptyTipsTextField.isHidden = strongSelf3._dataSource.numberOfKinds() > 0
                    strongSelf3._loadingView.hide()
                    strongSelf3._loadingView.isMaskHidden = false
                }
            }
        }
    }
    
    private func _updateSizeTextField(total: Int, selected: Int) {
        if total == 0 && selected == 0 {
            self._sizeTextField.stringValue = ""
        } else if selected == 0 {
            self._sizeTextField.stringValue = String.init(format: "total: %@", String.init(fromSize: total))
        } else {
            self._sizeTextField.stringValue = String.init(format: "total: %@ / selected: %@", String.init(fromSize: total), String.init(fromSize: selected))
        }
    }
    
    private func _showCleanSuccessAlert(_ cleanedSize: Int) {
        DispatchQueue.main.async{[weak self] in
            guard let strongSelf = self else {
                return
            }
            let alert: NSAlert = NSAlert.init()
            alert.alertStyle = NSAlert.Style.critical
            alert.messageText = "Clean finished!"
            alert.addButton(withTitle: "Done 👍")
            // 部分类型(如并行测试模拟器)不统计体积，此时不展示具体数值
            if cleanedSize > 0 {
                alert.informativeText = String.init(format: "%@ cleaned successfully. 🎉", String.init(fromSize: cleanedSize))
            } else {
                alert.informativeText = "Selected items cleaned successfully. 🎉"
            }
            alert.addButton(withTitle: "Scan again")
            let res: NSApplication.ModalResponse = alert.runModal()
            if res == NSApplication.ModalResponse.alertFirstButtonReturn {
                strongSelf.navigationController?.popViewControllerAnimated(true, completion: nil)
            } else if res == NSApplication.ModalResponse.alertSecondButtonReturn {
                DispatchQueue.main.async{[weak strongSelf] in
                    guard let strongSelf2 = strongSelf else {
                        return
                    }
                    strongSelf2._refresh()
                }
            }
        }
    }
}
