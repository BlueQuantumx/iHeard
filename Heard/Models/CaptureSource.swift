import Foundation

enum CaptureSourceType: String, CaseIterable, Codable {
    case systemWide
    case specificApp
}

struct CaptureSource: Identifiable, Equatable, Hashable {
    let id: String
    let displayName: String
    let bundleIdentifier: String?
    let type: CaptureSourceType

    static let systemWide = CaptureSource(
        id: "system",
        displayName: "All System Audio",
        bundleIdentifier: nil,
        type: .systemWide
    )
}
