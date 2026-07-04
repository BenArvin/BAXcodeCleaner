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

        do {
            try BAXCShell._launch(process)
        } catch {
            return (-1, "launch failed: \(error.localizedDescription)")
        }

        if timeout > 0 {
            let deadline = Date().addingTimeInterval(timeout)
            while process.isRunning {
                if Date() > deadline {
                    process.terminate()
                    return (-1, "timeout")
                }
                Thread.sleep(forTimeInterval: 0.05)
            }
        } else {
            process.waitUntilExit()
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let output = String(data: data, encoding: .utf8) ?? ""
        return (process.terminationStatus, output)
    }

    private class func _launch(_ process: Process) throws {
        if #available(macOS 10.13, *) {
            try process.run()
        } else {
            process.launch()
        }
    }
}
