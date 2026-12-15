//
//  ScriptRunner.swift
//  JotDown
//

import Foundation

enum ScriptError: Error, Equatable {
    case permissionDenied
    case failed(String)

    init(standardError: String) {
        // -1743: the user has not allowed JotDown to send Apple events
        if standardError.contains("(-1743)") {
            self = .permissionDenied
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
                continuation.resume(with: Result { try Self.execute(script, arguments: arguments, input: input) })
            }
        }
    }

    private static func execute(_ script: String, arguments: [String], input: String) throws -> String {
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

        DispatchQueue.global(qos: .userInitiated).async {
            try? inputPipe.fileHandleForWriting.write(contentsOf: Data(input.utf8))
            try? inputPipe.fileHandleForWriting.close()
        }

        // Output of these scripts is tiny, so reading the pipes one after the other cannot deadlock
        let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
        let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            throw ScriptError(standardError: String(decoding: errorData, as: UTF8.self))
        }

        var output = String(decoding: outputData, as: UTF8.self)
        if output.hasSuffix("\n") { output.removeLast() } // added by osascript
        return output
    }
}
