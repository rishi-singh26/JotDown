//
//  ShortcutLookup.swift
//  JotDown
//

import Foundation

/// Finds out whether a shortcut exists, without running it
protocol ShortcutLooking: Sendable {
    /// True or false when the shortcuts could be listed; nil when they could not, so nothing is known
    func isInstalled(named name: String) async -> Bool?
}

/// Asks the `shortcuts` command, which lists the names of the user's shortcuts
struct SystemShortcutLookup: ShortcutLooking {
    var timeout: TimeInterval = 10

    /// One name per line. A name is only found whole, never as a part of another
    static func contains(_ output: String, name: String) -> Bool {
        output.split(whereSeparator: \.isNewline).contains { $0.trimmingCharacters(in: .whitespaces) == name }
    }

    func isInstalled(named name: String) async -> Bool? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: Self.list(timeout: timeout).map { Self.contains($0, name: name) })
            }
        }
    }

    private static func list(timeout: TimeInterval) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
        process.arguments = ["list"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }

        let watchdog = DispatchWorkItem { process.terminate() }
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + timeout, execute: watchdog)
        defer { watchdog.cancel() }

        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        return String(decoding: data, as: UTF8.self)
    }
}
