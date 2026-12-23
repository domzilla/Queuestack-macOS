//
//  CLIRunner.swift
//  Queuestack
//
//  Created by Dominic Rodemer on 31/01/2026.
//  Copyright © 2026 Dominic Rodemer. All rights reserved.
//

import DZFoundation
import Foundation

actor CLIRunner {
    private let binaryPath: String

    struct Result {
        let stdout: String
        let stderr: String
        let exitCode: Int32

        var isSuccess: Bool {
            self.exitCode == 0
        }

        var lines: [String] {
            self.stdout
                .components(separatedBy: .newlines)
                .filter { !$0.isEmpty }
        }

        var error: Error? {
            guard !self.isSuccess else { return nil }
            return Error(
                message: self.stderr.isEmpty
                    ? String(
                        localized: "Command failed with exit code \(self.exitCode)",
                        comment: "Error when qs fails"
                    )
                    : String(self.stderr.trimmingPrefix("error: "))
            )
        }

        /// The CLI reports an empty search result as an error
        var isNoMatchesResult: Bool {
            self.exitCode == CLIConstants.Search.ExitCode.noMatches && self.stderr
                .contains(CLIConstants.Search.noMatchesMessage)
        }

        var isRemoteUnsupportedResult: Bool {
            !self.isSuccess && self.stderr.contains(CLIConstants.unsupportedRemoteMessage)
        }
    }

    struct Error: LocalizedError {
        let message: String
        var errorDescription: String? {
            self.message
        }
    }

    init(binaryPath: String) {
        self.binaryPath = binaryPath
    }

    // MARK: Public

    func run(
        arguments: [String],
        workingDirectory: URL
    ) async throws
        -> Result
    {
        guard FileManager.default.fileExists(atPath: self.binaryPath) else {
            throw Error(message: String(
                localized: "The queuestack CLI was not found at \(self.binaryPath)",
                comment: "Error when the qs command line tool is not installed"
            ))
        }

        let process = Process()
        process.executableURL = URL(filePath: self.binaryPath)
        process.arguments = arguments
        process.currentDirectoryURL = workingDirectory

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe
        process.standardInput = FileHandle.nullDevice

        // Not waitUntilExit(): it can miss the exit when called from a concurrency thread
        let exit = DispatchGroup()
        exit.enter()
        process.terminationHandler = { _ in exit.leave() }

        DZLog("Running: qs \(arguments.joined(separator: " "))")

        try Task.checkCancellation()
        try process.run()

        let (stdout, stderr) = await withTaskCancellationHandler {
            // Read while the process is running: it blocks once a pipe's buffer (64 KB) is full
            async let stdoutText = Self.readToEnd(of: stdoutPipe)
            async let stderrText = Self.readToEnd(of: stderrPipe)
            let texts = await (stdoutText, stderrText)
            // Has to wait even if the task was cancelled: a running process has no termination status
            await withCheckedContinuation { continuation in
                exit.notify(queue: .global()) { continuation.resume() }
            }
            return texts
        } onCancel: {
            // A running fetch ends along with the CLI, including its git and ssh
            process.terminate()
        }
        try Task.checkCancellation()

        let result = Result(
            stdout: stdout.trimmingCharacters(in: .whitespacesAndNewlines),
            stderr: stderr.trimmingCharacters(in: .whitespacesAndNewlines),
            exitCode: process.terminationStatus
        )

        if !result.isSuccess {
            DZLog("CLI failed: \(result.stderr)")
        }

        return result
    }

    // MARK: Private

    private static func readToEnd(of pipe: Pipe) async -> String {
        await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                // The CLI colors its messages even if they are piped
                let text = String(decoding: data, as: UTF8.self).replacing(#/\u{1B}\[[0-9;]*m/#, with: "")
                continuation.resume(returning: text)
            }
        }
    }
}
