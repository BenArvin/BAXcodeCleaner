//
//  BAXCTableViewDataSource.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2019/12/31.
//  Copyright © 2019 BenArvin. All rights reserved.
//

import Cocoa

public protocol BAXCTableViewDataSourceProtocol: AnyObject {
    func onDatasChanged()
    func onRowCheckBtnSelected(cell: NSTableCellView, innerRow: Int) -> BAXCTPCheckBox.State
    func onSectionCheckBtnSelected(cell: NSTableCellView)
    func onFoldBtnSelected(cell: NSTableCellView)
    func onTipsBtnSelected(cell: NSTableCellView)
    func onCopyMenuItemSelected(cell: NSTableCellView, innerRow: Int)
    func onShowInFinderMenuItemSelected(cell: NSTableCellView, innerRow: Int)
}

public class BAXCTableViewDataSource {
    
    public enum SelectState: Int {
        case None = 0
        case Part = 1
        case All = 2
    }
    
    public var delegate: BAXCTableViewDataSourceProtocol?
    
    private lazy var _subDS: [BAXCTableViewSubDataSource] = {
        let result: [BAXCTableViewSubDataSource] = [BAXCDerivedDataSubDataSource(),
                                                    BAXCArchivesSubDataSource(),
                                                    BAXCDeviceSupportSubDataSource(),
                                                    BAXCSimulatorDeviceSubDataSource(),
                                                    BAXCSimulatorCacheSubDataSource(),
                                                    BAXCEmbeddedAppDeltasSubDataSource(),
                                                    BAXCApplicationsSubDataSource()]
        for subDSItem in result {
            subDSItem.onRowCheckBtnSelected = self._onSubDSRowCheckBtnSelected
            subDSItem.onSectionCheckBtnSelected = self._onSubDSSectionCheckBtnSelected
            subDSItem.onFoldBtnSelected = self._onSubDSFoldBtnSelected
            subDSItem.onTipsBtnSelected = self._onSubDStipsBtnSelected
            subDSItem.onCopyMenuItemSelected = self._onSubDSCopyMenuItemSelected
            subDSItem.onShowInFinderMenuItemSelected = self._onSubDSShowInFinderMenuItemSelected
        }
        return result
    }()
    
    /// 只包含「当前有内容」的 sub data source，外层 tableview 的行号直接映射到这里。
    /// 由后台扫描线程写、主线程读，用锁保护。
    private var _visibleSubDS: [BAXCTableViewSubDataSource] = []
    private let _visibleLock: NSLock = NSLock()
    
    init() {
    }
}

// MARK: - public methods
extension BAXCTableViewDataSource {
    public func numberOfKinds() -> Int {
        self._visibleLock.lock()
        defer {
            self._visibleLock.unlock()
        }
        return self._visibleSubDS.count
    }
    
    public func height(for kind: Int) -> CGFloat {
        return 20
    }
    
    public func createKindCell(for kind: Int) -> NSTableCellView {
        let result: BAXCNestedTableCell = BAXCNestedTableCell.init()
        result.identifier = NSUserInterfaceItemIdentifier.init(BAXCNestedTableCell.identifier)
        return result
    }
    
    /// 行号可能滞后于后台刷新，所以这里返回可选值，调用方必须做空判断。
    public func dataSourceForkind(_ kind: Int) -> BAXCTableViewSubDataSource? {
        return self._subDataSource(for: kind)
    }
    
    public func refresh(_ completion: (() -> ())?) {
        BAXCLogger.info("Scan started, \(self._subDS.count) kind(s).")
        let startTime: Date = Date()
        let group = DispatchGroup.init()
        for subDSItem in self._subDS {
            group.enter()
            DispatchQueue.global().async{
                subDSItem.refresh()
                BAXCLogger.info("Scan finished: \(subDSItem.title()), rows: \(subDSItem.numberOfRows()), size: \(String.init(fromSize: subDSItem.size().0)).")
                group.leave()
            }
        }
        group.notify(queue: DispatchQueue.global()) {[weak self] in
            guard let strongSelf = self else {
                return
            }
            strongSelf._rebuildVisibleSubDS()
            BAXCLogger.info(String.init(format: "Scan all done in %.2fs, visible kind(s): %d, total size: %@.",
                                        Date().timeIntervalSince(startTime),
                                        strongSelf.numberOfKinds(),
                                        String.init(fromSize: strongSelf.size().0)))
            // 先让界面刷新到最新数据，再通知扫描结束，避免 loading 消失后还闪一下旧内容或空页面
            strongSelf._callDelegateDatasChangedFunc()
            if completion != nil {
                completion!()
            }
        }
    }
    
    public func isAllChecked() -> Bool {
        var allSelected: Bool = true
        for subDSItem in self._subDS {
            if subDSItem.isAllChecked() == false {
                allSelected = false
                break
            }
        }
        return allSelected
    }
    
    public func isNoneChecked() -> Bool {
        var noneSelected: Bool = true
        for subDSItem in self._subDS {
            if subDSItem.isNoneChecked() == false {
                noneSelected = false
                break
            }
        }
        return noneSelected
    }
    
    public func onCheckEventForSection(_ row: Int) {
        let subDS = self._subDataSource(for: row)
        if subDS == nil {
            return
        }
        subDS!.onCheckEventForSection()
        self._callDelegateDatasChangedFunc()
    }
    
    public func onCheckEventForRow(row: Int, innerRow: Int) -> BAXCTPCheckBox.State {
        let subDS = self._subDataSource(for: row)
        if subDS == nil {
            return .Uncheck
        }
        let res = subDS!.onCheckEventForRow(innerRow)
        self._callDelegateDatasChangedFunc()
        return res
    }
    
    public func checkAll() {
        for subDSItem in self._subDS {
            subDSItem.checkAll()
        }
        self._callDelegateDatasChangedFunc()
    }
    
    public func uncheckAll() {
        for subDSItem in self._subDS {
            subDSItem.uncheckAll()
        }
        self._callDelegateDatasChangedFunc()
    }
    
    public func clean(_ completion: ((_: Bool, _: String?) -> ())?) {
        let (cleanEnable, errorMsg) = self._cleanCheck()
        if cleanEnable == false {
            BAXCLogger.warn("Clean rejected by pre-check: \(errorMsg ?? "unknown reason").")
            if completion != nil {
                completion!(false, errorMsg)
            }
            return
        }
        let (_, selectedSize) = self.size()
        BAXCLogger.info("Clean started, selected size: \(String.init(fromSize: selectedSize)).")
        let startTime: Date = Date()
        let group = DispatchGroup.init()
        for subDSItem in self._subDS {
            group.enter()
            DispatchQueue.global().async{
                let (_, subSelectedSize) = subDSItem.size()
                if subSelectedSize > 0 || subDSItem.isNoneChecked() == false {
                    BAXCLogger.info("Clean kind: \(subDSItem.title()), selected size: \(String.init(fromSize: subSelectedSize)).")
                }
                subDSItem.clean()
                group.leave()
            }
        }
        group.notify(queue: DispatchQueue.global()) {[weak self] in
            guard let strongSelf = self else {
                return
            }
            BAXCLogger.info(String.init(format: "Clean all done in %.2fs.", Date().timeIntervalSince(startTime)))
            if completion != nil {
                completion!(true, nil)
            }
            strongSelf._callDelegateDatasChangedFunc()
        }
    }
    
    public func contentForCopy(at row: Int, innerRow: Int) -> String? {
        let subDS = self._subDataSource(for: row)
        if subDS != nil {
            return subDS!.contentForCopy(at: innerRow)
        } else {
            return nil
        }
    }
    
    public func pathForOpen(at row: Int, innerRow: Int) -> String? {
        let subDS = self._subDataSource(for: row)
        if subDS != nil {
            return subDS!.pathForOpen(at: innerRow)
        } else {
            return nil
        }
    }
    
    public func size() -> (Int, Int) {
        var total = 0
        var selected = 0
        for subDSItem in self._subDS {
            let (totalTmp, selectedTmp) = subDSItem.size()
            total = total + totalTmp
            selected = selected + selectedTmp
        }
        return (total, selected)
    }
    
    public func tipsForHelp(_ row: Int) -> (String?, String?) {
        let subDS = self._subDataSource(for: row)
        if subDS != nil {
            return subDS!.tipsForHelp()
        } else {
            return (nil, nil)
        }
    }
}

// MARK: - private methods
extension BAXCTableViewDataSource {
    private func _callDelegateDatasChangedFunc() {
        if self.delegate != nil {
            self.delegate!.onDatasChanged()
        }
    }
    
    private func _subDataSource(for row: Int) -> BAXCTableViewSubDataSource? {
        self._visibleLock.lock()
        defer {
            self._visibleLock.unlock()
        }
        if row < 0 || row >= self._visibleSubDS.count {
            return nil
        }
        return self._visibleSubDS[row]
    }
    
    /// 扫描结束后重算可见列表：没有任何行的分组不占位，避免页面上出现一堆空表格。
    private func _rebuildVisibleSubDS() {
        var newVisible: [BAXCTableViewSubDataSource] = []
        var hiddenTitles: [String] = []
        for subDSItem in self._subDS {
            if subDSItem.numberOfRows() > 0 {
                newVisible.append(subDSItem)
            } else {
                hiddenTitles.append(subDSItem.title())
            }
        }
        self._visibleLock.lock()
        self._visibleSubDS = newVisible
        self._visibleLock.unlock()
        if hiddenTitles.isEmpty == false {
            BAXCLogger.info("Empty kind(s) hidden: \(hiddenTitles.joined(separator: ", ")).")
        }
    }
    
    public func _cleanCheck() -> (Bool, String?) {
        for subDSItem in self._subDS {
            let (valid, errorMsg) = subDSItem.cleanCheck()
            if valid == false {
                return (false, errorMsg)
            }
        }
        return (true, nil)
    }
    
    private func _onSubDSRowCheckBtnSelected(cell: NSTableCellView, innerRow: Int) -> BAXCTPCheckBox.State {
        if self.delegate != nil {
            return self.delegate!.onRowCheckBtnSelected(cell: cell, innerRow: innerRow)
        } else {
            return .Uncheck
        }
    }
    
    private func _onSubDSSectionCheckBtnSelected(cell: NSTableCellView) {
        if self.delegate != nil {
            self.delegate!.onSectionCheckBtnSelected(cell: cell)
        }
    }
    
    private func _onSubDSFoldBtnSelected(cell: NSTableCellView) {
        if self.delegate != nil {
            self.delegate!.onFoldBtnSelected(cell: cell)
        }
    }
    
    private func _onSubDStipsBtnSelected(cell: NSTableCellView) {
        if self.delegate != nil {
            self.delegate!.onTipsBtnSelected(cell: cell)
        }
    }
    
    private func _onSubDSCopyMenuItemSelected(cell: NSTableCellView, innerRow: Int) {
        if self.delegate != nil {
            self.delegate!.onCopyMenuItemSelected(cell: cell, innerRow: innerRow)
        }
    }
    
    private func _onSubDSShowInFinderMenuItemSelected(cell: NSTableCellView, innerRow: Int) {
        if self.delegate != nil {
            self.delegate!.onShowInFinderMenuItemSelected(cell: cell, innerRow: innerRow)
        }
    }
}
