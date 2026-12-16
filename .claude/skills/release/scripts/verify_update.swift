// Checks that the appcast entry for a version matches its zip and the app's public update key.
// Uses only the public key, so it needs no Keychain access.
//
// Usage, from the repository root: swift verify_update.swift <version> <appcast.xml>

import CryptoKit
import Foundation

func fail(_ message: String) -> Never {
    print("FAILED: \(message)")
    exit(1)
}

let arguments = CommandLine.arguments
guard arguments.count == 3 else { fail("expected a version and an appcast path") }
let version = arguments[1]

let appcast = try XMLDocument(contentsOf: URL(fileURLWithPath: arguments[2]))
let items = try appcast.nodes(forXPath: "//item/enclosure").compactMap { $0 as? XMLElement }
let matches = items.filter { $0.attribute(forName: "sparkle:shortVersionString")?.stringValue == version }
guard matches.count == 1, let enclosure = matches.first else { fail("expected one entry for \(version), found \(matches.count)") }

func value(_ name: String) -> String {
    guard let value = enclosure.attribute(forName: name)?.stringValue else { fail("the entry has no \(name)") }
    return value
}

let fileName = "JotDown-\(version).zip"
guard value("url").hasSuffix("/updates/\(fileName)") else { fail("url does not end in /updates/\(fileName)") }
let data = try Data(contentsOf: URL(fileURLWithPath: "docs/updates/\(fileName)"))
guard value("length") == String(data.count) else { fail("length is \(value("length")), the zip is \(data.count)") }

let plist = NSDictionary(contentsOfFile: "JotDown/Info.plist")
guard let publicKey = plist?["SUPublicEDKey"] as? String,
      let keyData = Data(base64Encoded: publicKey),
      let signature = Data(base64Encoded: value("sparkle:edSignature"))
else { fail("cannot read the public key or the signature") }

let key = try Curve25519.Signing.PublicKey(rawRepresentation: keyData)
guard key.isValidSignature(signature, for: data) else { fail("the signature does not match the zip") }

print("OK: \(fileName), build \(value("sparkle:version")), \(data.count) bytes, signature valid")
