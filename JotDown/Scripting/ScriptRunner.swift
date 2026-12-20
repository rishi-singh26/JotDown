//
//  ScriptRunner.swift
//  JotDown
//

import Foundation

enum ScriptError: Error, Equatable {
    case permissionDenied
    /// The script was stopped because it did not finish in time
    case timedOut
    /// Shortcuts Events has no shortcut of that name
    case shortcutNotFound
    case failed(String)

    init(standardError: String) {
        // -1743: the user has not allowed JotDown to send Apple events
        if standardError.contains("(-1743)") {
            self = .permissionDenied
        } else if standardError.contains("(-1728)") && standardError.localizedCaseInsensitiveContains("shortcut") {
            // -1728: "Can't get shortcut …"
            self = .shortcutNotFound
        } else {
            self = .failed(standardError.trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }
}

protocol ScriptRunning: Sendable {
    /// Runs a constant AppleScript. User data must only be passed through `input`, never built into `script`.
    /// `arguments` are only for ASCII constants: `Process` decomposes accented characters in them.
    @discardableResult
    func run(_ script: String, arguments: [String], input: String) async throws -> String
}

/// Runs AppleScript in an `osascript` child process, off the main thread
struct OSAScriptRunner: ScriptRunning {
    /// Long enough to answer the permission prompt macOS shows on first use
    var timeout: TimeInterval = 60

    /// Handler which scripts can prepend to read `input` byte for byte
    static let readInputHandler = """
    use framework "Foundation"
    use scripting additions

    on readInput()
        set inputData to current application's NSFileHandle's fileHandleWithStandardInput()'s readDataToEndOfFile()
        return (current application's NSString's alloc()'s initWithData:inputData encoding:(current application's NSUTF8StringEncoding)) as text
    end readInput

    """

    @discardableResult
    func run(_ script: String, arguments: [String], input: String) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(with: Result { try Self.execute(script, arguments: arguments, input: input, timeout: timeout) })
            }
        }
    }

    private static func execute(_ script: String, arguments: [String], input: String, timeout: TimeInterval) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script] + arguments

        let inputPipe = Pipe()
        let outputPipe = Pipe()
        let errorPipe = Pipe()
        process.standardInput = inputPipe
        process.standardOutput = outputPipe
        process.standardError = errorPipe

        // Writing to a script which has already exited must not kill the app with SIGPIPE
        _ = fcntl(inputPipe.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)

        try process.run()

        // Stopping the process closes its pipes, which ends the reads below
        let watchdog = DispatchWorkItem { process.terminate() }
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + timeout, execute: watchdog)
        defer { watchdog.cancel() }

        DispatchQueue.global(qos: .userInitiated).async {
            try? inputPipe.fileHandleForWriting.write(contentsOf: Data(input.utf8))
            try? inputPipe.fileHandleForWriting.close()
        }

        // Both pipes are drained at once, so a script with a lot of output cannot block
        let errorOutput = PipeOutput(errorPipe)
        let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
        let errorData = errorOutput.wait()
        process.waitUntilExit()

        // osascript never ends with SIGTERM on its own, so this was the watchdog
        if process.terminationReason == .uncaughtSignal && process.terminationStatus == SIGTERM {
            throw ScriptError.timedOut
        }

        guard process.terminationStatus == 0 else {
            throw ScriptError(standardError: String(decoding: errorData, as: UTF8.self))
        }

        var output = String(decoding: outputData, as: UTF8.self)
        if output.hasSuffix("\n") { output.removeLast() } // added by osascript
        return output
    }
}

/// Reads a pipe to its end on another queue
private final class PipeOutput: @unchecked Sendable {
    private let finished = DispatchSemaphore(value: 0)
    private var data = Data()

    init(_ pipe: Pipe) {
        let handle = pipe.fileHandleForReading
        DispatchQueue.global(qos: .userInitiated).async {
            self.data = handle.readDataToEndOfFile()
            self.finished.signal()
        }
    }

    func wait() -> Data {
        finished.wait()
        return data
    }
}
