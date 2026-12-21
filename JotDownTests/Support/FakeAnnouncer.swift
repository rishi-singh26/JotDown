import Foundation
@testable import JotDown

/// Records what would have been said to VoiceOver
@MainActor
final class FakeAnnouncer: Announcing {
    private(set) var spoken: [String] = []

    func announce(_ text: String) {
        spoken.append(text)
    }

    func reset() { spoken = [] }
}
