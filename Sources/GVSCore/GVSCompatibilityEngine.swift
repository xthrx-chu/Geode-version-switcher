import Foundation

public enum GVSCompatibilityStatus: String, Codable, Sendable {
    case verified
    case reported
    case unknown
    case unsupported
}

public struct GVSCompatibilityRule: Codable, Equatable, Sendable {
    public let gameVersion: String
    public let geodeVersion: String
    public let status: GVSCompatibilityStatus
    public let evidence: String
    public let testedOn: String?

    public init(gameVersion: String, geodeVersion: String, status: GVSCompatibilityStatus, evidence: String, testedOn: String? = nil) {
        self.gameVersion = gameVersion
        self.geodeVersion = geodeVersion
        self.status = status
        self.evidence = evidence
        self.testedOn = testedOn
    }
}

public struct GVSCompatibilityResult: Sendable {
    public let status: GVSCompatibilityStatus
    public let rule: GVSCompatibilityRule?
    public var mayProceed: Bool { status == .verified || status == .reported }
}

public struct GVSCompatibilityEngine: Sendable {
    private let rules: [GVSCompatibilityRule]

    public init(rules: [GVSCompatibilityRule]) {
        self.rules = rules
    }

    public func evaluate(gameVersion: String, geodeVersion: String) -> GVSCompatibilityResult {
        guard let rule = rules.first(where: {
            $0.gameVersion == gameVersion && $0.geodeVersion == geodeVersion
        }) else {
            return GVSCompatibilityResult(status: .unknown, rule: nil)
        }
        return GVSCompatibilityResult(status: rule.status, rule: rule)
    }

    public static func load(from url: URL) throws -> GVSCompatibilityEngine {
        let data = try Data(contentsOf: url)
        let manifest = try JSONDecoder().decode(Manifest.self, from: data)
        return GVSCompatibilityEngine(rules: manifest.rules)
    }

    private struct Manifest: Decodable {
        let schemaVersion: Int
        let rules: [GVSCompatibilityRule]
    }
}
