//
//  BAXCShell.swift
//  BAXcodeCleaner
//
//  Created by BenArvin on 2026/6/24.
//  Copyright © 2026 BenArvin. All rights reserved.
//

import Foundation

public class BAXCShell {
    @discardableResult
    public class func run(_ launchPath: String, arguments: [String], timeout: TimeInterval = 60) -> (Int32, String) {
        let process = Process()
        process.launchPath = launchPath
        process.arguments = arguments

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        let commandDesc: String = "\(launchPath) \(arguments.joined(separator: " "))"
        BAXCLogger.debug("Shell run: \(commandDesc)")

        do {
            try BAXCShell._launch(process)
        } catch {
            BAXCLogger.error("Shell launch failed: \(commandDesc), error: \(error.localizedDescription)")
            return (-1, "launch failed: \(error.localizedDescription)")
        }

        if timeout > 0 {
            let deadline = Date().addingTimeInterval(timeout)
            while process.isRunning {
                if Date() > deadline {
                    process.terminate()
                    BAXCLogger.error("Shell timeout(\(Int(timeout))s): \(commandDesc)")
                    return (-1, "timeout")
                }
                Thread.sleep(forTimeInterval: 0.05)
            }
        } else {
            process.waitUntilExit()
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let output = String(data: data, encoding: .utf8) ?? ""
        let status = process.terminationStatus
        if status != 0 {
            // 退出码非 0 往往就是清理没生效的根因，连同输出一起记下来。
            BAXCLogger.warn("Shell exit \(status): \(commandDesc), output: \(output.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines))")
        }
        return (status, output)
    }

    private class func _launch(_ process: Process) throws {
        if #available(macOS 10.13, *) {
            try process.run()
        } else {
            process.launch()
        }
    }
}
