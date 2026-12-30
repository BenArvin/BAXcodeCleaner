//
//  BABugReporterVC.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2020/1/15.
//  Copyright © 2020 BenArvin. All rights reserved.
//

import Cocoa

public struct BABugReporterTableCellConstants {
    static let identifier: String = "BABugReporterTableCell"
}

public class BABugReporterTableCell: NSTableCellView {
    public var text: String? {
        set {
            self._titleTextField.stringValue = newValue == nil ? "" : newValue!
        }
        get {
            return self._titleTextField.stringValue
        }
    }
    
    private lazy var _titleTextField: NSTextField = {
        let result: NSTextField = NSTextField.init()
        result.isEditable = false
        result.isBordered = false
        result.isSelectable = false
        result.backgroundColor = NSColor.clear
        result.textColor = BAXCTheme.primaryText
        result.alignment = NSTextAlignment.left
        result.maximumNumberOfLines = 1
        result.lineBreakMode = NSLineBreakMode.byTruncatingMiddle
        result.font = BAXCTheme.bodyFont()
        return result
    }()
    
    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        self.wantsLayer = true
        self.layer!.backgroundColor = NSColor.clear.cgColor
        self.addSubview(self._titleTextField)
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
        self._titleTextField.frame = CGRect.init(x: padding, y: 0, width: max(self.bounds.width - padding * 2, 0), height: self.bounds.height)
    }
    
    public override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        self._titleTextField.textColor = BAXCTheme.primaryText
    }
}

private class BABugReporterTableView: NSTableView {
    override public func keyDown(with event: NSEvent) {}
    override public func keyUp(with event: NSEvent) {}
}

/// Bug 反馈窗口。
///
/// 以前这里只列系统生成的 crash report，遇到「不崩溃但功能不对」的问题就没有任何线索。
/// 现在把 `BAXCLogger` 落盘的业务日志一起列出来，并提供一键打包，
/// 用户建 issue 时直接把 zip 拖上去即可。
public class BABugReporterVC: NSViewController, NSTextViewDelegate {
    private enum LogKind: String {
        case crash = "Crash"
        case app   = "App"
    }
    
    /// (种类, 完整路径, 文件名, 时间)
    private var _datas: [(LogKind, String, String, Date)]? = nil
    
    private static let _introText: String = "Something went wrong? Please create an issue on this repository's GitHub page. Click \"Export All Logs\" below to pack both the app logs and the crash reports into a single zip, and attach it to the issue — that makes the problem far easier to locate."
    
    private lazy var _introTextView: NSTextView = {
        let result: NSTextView = NSTextView.init()
        result.isEditable = false
        result.isSelectable = true
        result.backgroundColor = NSColor.clear
        result.alignment = NSTextAlignment.left
        result.textStorage?.setAttributedString(BABugReporterVC._introAttributedText())
        return result
    }()
    
    private lazy var _tableTipsTextField: NSTextField = {
        let result: NSTextField = NSTextField.init()
        result.isEditable = false
        result.isBordered = false
        result.isSelectable = false
        result.backgroundColor = NSColor.clear
        result.textColor = BAXCTheme.secondaryText
        result.alignment = NSTextAlignment.left
        result.maximumNumberOfLines = 1
        result.lineBreakMode = NSLineBreakMode.byTruncatingTail
        result.font = BAXCTheme.bodyFont()
        result.stringValue = "Collected logs:"
        return result
    }()
    
    private lazy var _exportBtn: BAXCButton = {
        let result: BAXCButton = BAXCButton.init(text: "Export All Logs", style: BAXCButton.Style.primary, target: self, action: #selector(_onExportBtnSelected(_:)))
        return result
    }()
    
    private lazy var _revealBtn: BAXCButton = {
        let result: BAXCButton = BAXCButton.init(text: "Open Log Folder", style: BAXCButton.Style.secondary, target: self, action: #selector(_onRevealBtnSelected(_:)))
        return result
    }()
    
    private lazy var _tableView: BABugReporterTableView = {
        let result: BABugReporterTableView = BABugReporterTableView.init()
        result.delegate = self
        result.dataSource = self
        result.menu = self._tableViewMenu
        result.backgroundColor = BAXCTheme.cardBackground
        result.headerView = BAXCTableHeaderView.init()
        result.gridColor = BAXCTheme.gridLine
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
    
    private var _columnsSetted: Bool = false
    
    // 表头文字缩进由自绘的 BAXCTableHeaderCell 统一处理，标题里不再手工加空格
    private lazy var _tableViewColumn0: NSTableColumn = {
        let result: NSTableColumn = NSTableColumn.init(identifier: NSUserInterfaceItemIdentifier.init("0"))
        result.headerCell = BAXCTableHeaderCell.init()
        result.title = "Kind"
        result.minWidth = 50
        return result
    }()
    
    private lazy var _tableViewColumn1: NSTableColumn = {
        let result: NSTableColumn = NSTableColumn.init(identifier: NSUserInterfaceItemIdentifier.init("1"))
        result.headerCell = BAXCTableHeaderCell.init()
        result.title = "Time"
        result.minWidth = 50
        return result
    }()
    
    private lazy var _tableViewColumn2: NSTableColumn = {
        let result: NSTableColumn = NSTableColumn.init(identifier: NSUserInterfaceItemIdentifier.init("2"))
        result.headerCell = BAXCTableHeaderCell.init()
        result.title = "Log file path"
        result.minWidth = 50
        return result
    }()
    
    private lazy var _tableContainerView: NSScrollView = {
        let result: NSScrollView = NSScrollView.init()
        result.documentView = self._tableView
        result.drawsBackground = false
        result.hasVerticalScroller = true
        result.hasHorizontalScroller = true
        result.autohidesScrollers = true
        // 和清理页的分组卡片保持同一种容器观感
        result.wantsLayer = true
        result.layer?.borderColor = BAXCTheme.border.cgColor
        result.layer?.borderWidth = 1
        result.layer?.cornerRadius = BAXCTheme.Metrics.cornerRadius
        result.layer?.masksToBounds = true
        return result
    }()
    
    private lazy var _indicator: NSProgressIndicator = {
        let result: NSProgressIndicator = NSProgressIndicator()
        result.style = NSProgressIndicator.Style.spinning
        return result
    }()
    
    deinit {
        self._indicator.stopAnimation(self)
    }
    
    override public func loadView() {
        let darkView = BADarkView()
        self.view = darkView
        self.view.wantsLayer = true
        self.view.layer!.backgroundColor = BAXCTheme.windowBackground.cgColor
        darkView.onAppearanceChanged = { [weak self] in
            guard let strongSelf = self else { return }
            strongSelf.view.layer?.backgroundColor = BAXCTheme.windowBackground.cgColor
            strongSelf._tableTipsTextField.textColor = BAXCTheme.secondaryText
            strongSelf._tableView.backgroundColor = BAXCTheme.cardBackground
            strongSelf._tableView.gridColor = BAXCTheme.gridLine
            strongSelf._tableContainerView.layer?.borderColor = BAXCTheme.border.cgColor
            strongSelf._refreshIntroAttributedTextOnAppearanceChange()
        }
    }
    
    override public func viewWillAppear() {
        super.viewWillAppear()
        if self._tableContainerView.superview != self.view {
            self.view.addSubview(self._introTextView)
            self.view.addSubview(self._tableTipsTextField)
            self.view.addSubview(self._exportBtn)
            self.view.addSubview(self._revealBtn)
            self.view.addSubview(self._tableContainerView)
            self.view.addSubview(self._indicator)
            
            self._settingTableView()
            
            self._refresh()
        }
    }
    
    override public func viewDidAppear() {
        super.viewDidAppear()
    }
    
    override public func viewWillLayout() {
        super.viewWillLayout()
        self._setElementsFrame()
    }
}

extension BABugReporterVC: NSTableViewDelegate {
    public func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        return BAXCTheme.Metrics.rowHeight
    }
    
    public func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool {
        return true
    }
    
    public func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        return BAXCTableRowView.init()
    }
}

extension BABugReporterVC: NSTableViewDataSource {
    public func numberOfRows(in tableView: NSTableView) -> Int {
        if self._datas == nil {
            return 0
        }
        return self._datas!.count
    }
    
    public func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let columnID: String = tableColumn!.identifier.rawValue
        var cell: NSTableCellView? = tableView.makeView(withIdentifier: NSUserInterfaceItemIdentifier.init(columnID), owner: self) as? NSTableCellView
        if cell == nil {
            cell = BABugReporterTableCell.init()
            (cell as! BABugReporterTableCell).identifier = NSUserInterfaceItemIdentifier.init(BABugReporterTableCellConstants.identifier)
        }
        let cellTmp: BABugReporterTableCell? = cell as? BABugReporterTableCell ?? nil
        if cellTmp != nil {
            let dataItem = self._dataAtIndex(row)
            if dataItem != nil {
                let (kind, path, _, date) = dataItem!
                if columnID == "0" {
                    cellTmp!.text = kind.rawValue
                } else if columnID == "1" {
                    let dateformatter = DateFormatter()
                    dateformatter.dateFormat="yyyy-MM-dd HH:mm:ss"
                    cellTmp!.text = dateformatter.string(from: date)
                } else if columnID == "2" {
                    cellTmp!.text = path
                }
            }
        }
        return cell
    }
}

extension BABugReporterVC {
    private func _setElementsFrame() {
        let bounds = self.view.bounds
        let margin: CGFloat = BAXCTheme.Metrics.pageMargin
        let contentWidth: CGFloat = max(bounds.width - margin * 2, 0)
        let introHeight: CGFloat = 70
        let barHeight: CGFloat = 28
        self._introTextView.frame = CGRect.init(x: margin, y: bounds.height - margin - introHeight, width: contentWidth, height: introHeight)
        
        let btnWidth: CGFloat = 130
        let barY: CGFloat = self._introTextView.frame.minY - 8 - barHeight
        self._exportBtn.frame = CGRect.init(x: bounds.width - margin - btnWidth, y: barY, width: btnWidth, height: barHeight)
        self._revealBtn.frame = CGRect.init(x: self._exportBtn.frame.minX - 8 - btnWidth, y: barY, width: btnWidth, height: barHeight)
        self._tableTipsTextField.frame = CGRect.init(x: margin, y: barY + floor((barHeight - 18) / 2), width: max(self._revealBtn.frame.minX - margin - 10, 0), height: 18)
        
        self._tableContainerView.frame = CGRect.init(x: margin, y: margin, width: contentWidth, height: max(barY - margin * 2, 0))
        self._indicator.sizeToFit()
        let size: CGFloat = self._indicator.frame.width
        self._indicator.frame = CGRect.init(x: floor((bounds.width - size) / 2),
                                            y: floor((bounds.height - size) / 2),
                                            width: size,
                                            height: size)
        if self._columnsSetted == false && bounds.width > 10 {
            self._columnsSetted = true
            self._tableViewColumn0.width = 60
            self._tableViewColumn1.width = 160
            self._tableViewColumn2.width = 1000
        }
    }
    
    private func _settingTableView() {
        self._tableView.addTableColumn(self._tableViewColumn0)
        self._tableView.addTableColumn(self._tableViewColumn1)
        self._tableView.addTableColumn(self._tableViewColumn2)
        self._tableView.gridStyleMask = [NSTableView.GridLineStyle.solidHorizontalGridLineMask]
    }
    
    fileprivate class func _introAttributedText() -> NSAttributedString {
        let attrStr: NSMutableAttributedString = NSMutableAttributedString.init()
        attrStr.append(NSAttributedString.init(string: BABugReporterVC._introText,
                                               attributes: [NSAttributedString.Key.foregroundColor: BAXCTheme.secondaryText,
                                                            NSAttributedString.Key.font: BAXCTheme.bodyFont()]))
        return attrStr
    }
    
    fileprivate func _refreshIntroAttributedTextOnAppearanceChange() {
        self._introTextView.textStorage?.setAttributedString(BABugReporterVC._introAttributedText())
    }
}

extension BABugReporterVC {
    @objc private func _onCopyMenuItemSelected() {
        let row = self._tableView.clickedRow
        DispatchQueue.global().async{[weak self] in
            guard let strongSelf = self else {
                return
            }
            let path: String? = strongSelf._pathOfDataAtIndex(row)
            if path == nil {
                return
            }
            DispatchQueue.main.async{
                NSPasteboard.general.clearContents()
                NSPasteboard.general.writeObjects([path! as NSString])
            }
        }
    }
    
    @objc private func _onShowInFinderMenuItemSelected() {
        let row = self._tableView.clickedRow
        DispatchQueue.global().async{[weak self] in
            guard let strongSelf = self else {
                return
            }
            let path: String? = strongSelf._pathOfDataAtIndex(row)
            if path == nil {
                return
            }
            DispatchQueue.main.async{
                NSWorkspace.shared.selectFile(path, inFileViewerRootedAtPath: "")
            }
        }
    }
    
    @objc private func _onRevealBtnSelected(_ sender: NSButton?) {
        let dirPath: String = BAXCLogger.logDirPath()
        let (existed, _) = BAXCFileUtil.isPathExisted(dirPath)
        if existed == false {
            self._showAlert(style: NSAlert.Style.informational, message: "No app log yet.", info: "Log folder has not been created: \(dirPath)")
            return
        }
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: dirPath)
    }
    
    @objc private func _onExportBtnSelected(_ sender: NSButton?) {
        if self._datas == nil || self._datas!.isEmpty {
            self._showAlert(style: NSAlert.Style.informational, message: "Nothing to export.", info: "No app log or crash report was found.")
            return
        }
        let dateformatter = DateFormatter()
        dateformatter.dateFormat = "yyyyMMdd-HHmmss"
        let panel: NSSavePanel = NSSavePanel.init()
        panel.title = "Export logs"
        panel.nameFieldStringValue = String.init(format: "BAXcodeCleaner-logs-%@.zip", dateformatter.string(from: Date()))
        panel.allowedFileTypes = ["zip"]
        panel.canCreateDirectories = true
        // 窗口本身是 runModal 起来的，这里再开一层模态会话即可，不需要 sheet。
        let response: NSApplication.ModalResponse = panel.runModal()
        if response != NSApplication.ModalResponse.OK {
            return
        }
        guard let destURL = panel.url else {
            return
        }
        BAXCLogger.info("Exporting logs to: \(destURL.path)")
        self._exportBtn.isEnabled = false
        DispatchQueue.global().async {[weak self] in
            let (successed, errorMsg) = BABugReporterVC._package(to: destURL)
            DispatchQueue.main.async {[weak self] in
                guard let strongSelf = self else {
                    return
                }
                strongSelf._exportBtn.isEnabled = true
                if successed == true {
                    BAXCLogger.info("Export logs succeeded.")
                    NSWorkspace.shared.activateFileViewerSelecting([destURL])
                } else {
                    BAXCLogger.error("Export logs failed: \(errorMsg ?? "unknown")")
                    strongSelf._showAlert(style: NSAlert.Style.critical, message: "Export failed.", info: errorMsg ?? "Unknown error.")
                }
            }
        }
    }
    
    private func _showAlert(style: NSAlert.Style, message: String, info: String) {
        let alert: NSAlert = NSAlert.init()
        alert.alertStyle = style
        alert.messageText = message
        alert.informativeText = info
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}

// MARK: - 打包
extension BABugReporterVC {
    /// 把业务日志与 crash report 收到一个临时目录里再压成 zip。
    /// 用 `ditto` 而不是自己实现压缩：它是系统自带的，能正确处理资源分叉与符号链接。
    private class func _package(to destURL: URL) -> (Bool, String?) {
        let dateformatter = DateFormatter()
        dateformatter.dateFormat = "yyyyMMdd-HHmmss-SSS"
        let stageName: String = String.init(format: "BAXcodeCleaner-logs-%@", dateformatter.string(from: Date()))
        guard let stagePath = BAXCFileUtil.assemblePath(NSTemporaryDirectory(), stageName),
              let appLogDir = BAXCFileUtil.assemblePath(stagePath, "app-logs"),
              let crashLogDir = BAXCFileUtil.assemblePath(stagePath, "crash-logs") else {
            return (false, "Can not create staging directory.")
        }
        defer {
            try? FileManager.default.removeItem(atPath: stagePath)
        }
        do {
            try FileManager.default.createDirectory(atPath: appLogDir, withIntermediateDirectories: true, attributes: nil)
            try FileManager.default.createDirectory(atPath: crashLogDir, withIntermediateDirectories: true, attributes: nil)
        } catch {
            return (false, error.localizedDescription)
        }
        
        var appLogCount: Int = 0
        for (filePath, fileName, _) in BAXCLogger.logFiles() {
            guard let targetPath = BAXCFileUtil.assemblePath(appLogDir, fileName) else {
                continue
            }
            do {
                try FileManager.default.copyItem(atPath: filePath, toPath: targetPath)
                appLogCount = appLogCount + 1
            } catch {
                BAXCFileUtil.logFileError("Copy app log failed", path: filePath, error: error)
            }
        }
        
        var crashLogCount: Int = 0
        for (filePath, fileName, _) in BACrashLogAnalyzer.searchCrashLogs() ?? [] {
            guard let targetPath = BAXCFileUtil.assemblePath(crashLogDir, fileName) else {
                continue
            }
            do {
                try FileManager.default.copyItem(atPath: filePath, toPath: targetPath)
                crashLogCount = crashLogCount + 1
            } catch {
                BAXCFileUtil.logFileError("Copy crash log failed", path: filePath, error: error)
            }
        }
        
        if let summaryPath = BAXCFileUtil.assemblePath(stagePath, "summary.txt") {
            let summary: String = self._summary(appLogCount: appLogCount, crashLogCount: crashLogCount)
            try? summary.write(toFile: summaryPath, atomically: true, encoding: String.Encoding.utf8)
        }
        
        try? FileManager.default.removeItem(at: destURL)
        let (status, output) = BAXCShell.run("/usr/bin/ditto",
                                             // 不加 --sequesterRsrc：日志文件没有资源分叉，加了只会多出一个 __MACOSX 噪声目录。
                                             arguments: ["-c", "-k", "--keepParent", stagePath, destURL.path],
                                             timeout: 120)
        if status != 0 {
            return (false, output.isEmpty ? "ditto exited with \(status)." : output)
        }
        return (true, nil)
    }
    
    private class func _summary(appLogCount: Int, crashLogCount: Int) -> String {
        let dateformatter = DateFormatter()
        dateformatter.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
        var lines: [String] = []
        lines.append("BAXcodeCleaner log package")
        lines.append("exported at : \(dateformatter.string(from: Date()))")
        lines.append("app version : \(Bundle.main.mc_releaseVersion())(\(Bundle.main.mc_buildVersion()))")
        lines.append("system      : \(ProcessInfo.processInfo.operatingSystemVersionString)")
        lines.append("app logs    : \(appLogCount) file(s) in app-logs/")
        lines.append("crash logs  : \(crashLogCount) file(s) in crash-logs/")
        lines.append("log folder  : \(BAXCLogger.logDirPath())")
        return lines.joined(separator: "\n").appending("\n")
    }
}

extension BABugReporterVC {
    private func _refresh() {
        self._tableContainerView.isHidden = true
        self._indicator.isHidden = false
        self._indicator.startAnimation(self)
        DispatchQueue.global().async{[weak self] in
            guard let strongSelf = self else {
                return
            }
            var newDatas: [(LogKind, String, String, Date)] = []
            for (path, name, date) in BACrashLogAnalyzer.searchCrashLogs() ?? [] {
                newDatas.append((LogKind.crash, path, name, date))
            }
            for (path, name, date) in BAXCLogger.logFiles() {
                newDatas.append((LogKind.app, path, name, date))
            }
            newDatas.sort { (arg0, arg1) -> Bool in
                return arg0.3.compare(arg1.3) != ComparisonResult.orderedAscending
            }
            strongSelf._datas = newDatas
            DispatchQueue.main.async{[weak strongSelf] in
                guard let strongSelf2 = strongSelf else {
                    return
                }
                strongSelf2._tableContainerView.isHidden = false
                strongSelf2._indicator.isHidden = true
                strongSelf2._indicator.stopAnimation(self)
                strongSelf2._tableTipsTextField.stringValue = String.init(format: "Collected logs: %d", newDatas.count)
                strongSelf2._tableView.reloadData()
            }
        }
    }
    
    private func _dataAtIndex(_ index: Int) -> (LogKind, String, String, Date)? {
        if self._datas == nil {
            return nil
        }
        if index < 0 || index >= self._datas!.count {
            return nil
        }
        return self._datas![index]
    }
    
    private func _pathOfDataAtIndex(_ index: Int) -> String? {
        let dataItem = self._dataAtIndex(index)
        if dataItem == nil {
            return nil
        }
        let (_, path, _, _) = dataItem!
        return path
    }
}
