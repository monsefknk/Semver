import Foundation

/// A Semantic Versioning 2.0.0 version: MAJOR.MINOR.PATCH[-prerelease][+build].
public struct Version: Hashable, Sendable, Comparable, CustomStringConvertible, LosslessStringConvertible {
    public enum Identifier: Hashable, Sendable, Comparable, CustomStringConvertible {
        case numeric(Int), alphanumeric(String)

        // Spec §11.4: numeric identifiers sort before alphanumeric ones; numbers compare numerically.
        public static func < (a: Self, b: Self) -> Bool {
            switch (a, b) {
            case let (.numeric(x), .numeric(y)): x < y
            case let (.alphanumeric(x), .alphanumeric(y)): x < y
            case (.numeric, .alphanumeric): true
            case (.alphanumeric, .numeric): false
            }
        }

        public var description: String { switch self { case .numeric(let n): "\(n)"; case .alphanumeric(let s): s } }
    }

    public var major: Int, minor: Int, patch: Int
    public var prerelease: [Identifier]
    public var build: [String]

    public init(_ major: Int, _ minor: Int, _ patch: Int, prerelease: [Identifier] = [], build: [String] = []) {
        self.major = major; self.minor = minor; self.patch = patch; self.prerelease = prerelease; self.build = build
    }

    /// Strict parsing per the spec. A leading "v" is accepted, as tags usually have one.
    public init?(_ text: String) {
        var s = Substring(text.trimmingCharacters(in: .whitespaces))
        if s.first == "v" || s.first == "V" { s = s.dropFirst() }
        var build: [String] = []
        if let plus = s.firstIndex(of: "+") {
            build = s[s.index(after: plus)...].split(separator: ".", omittingEmptySubsequences: false).map(String.init)
            guard build.allSatisfy(Self.isValidIdentifier) else { return nil }
            s = s[..<plus]
        }
        var pre: [Identifier] = []
        if let dash = s.firstIndex(of: "-") {
            let parts = s[s.index(after: dash)...].split(separator: ".", omittingEmptySubsequences: false).map(String.init)
            for p in parts {
                guard Self.isValidIdentifier(p) else { return nil }
                if p.allSatisfy(\.isASCIIDigit) {
                    guard p == "0" || !p.hasPrefix("0"), let n = Int(p) else { return nil }   // no leading zeros
                    pre.append(.numeric(n))
                } else {
                    pre.append(.alphanumeric(p))
                }
            }
            s = s[..<dash]
        }
        let core = s.split(separator: ".", omittingEmptySubsequences: false)
        guard core.count == 3, let nums = Optional(core.compactMap { Self.number(String($0)) }), nums.count == 3 else { return nil }
        self.init(nums[0], nums[1], nums[2], prerelease: pre, build: build)
    }

    static func number(_ s: String) -> Int? {
        guard !s.isEmpty, s.allSatisfy(\.isASCIIDigit), s == "0" || !s.hasPrefix("0") else { return nil }
        return Int(s)
    }

    static func isValidIdentifier(_ s: String) -> Bool {
        !s.isEmpty && s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
    }

    public var isPrerelease: Bool { !prerelease.isEmpty }

    public var description: String {
        var out = "\(major).\(minor).\(patch)"
        if !prerelease.isEmpty { out += "-" + prerelease.map(\.description).joined(separator: ".") }
        if !build.isEmpty { out += "+" + build.joined(separator: ".") }
        return out
    }

    /// Precedence per spec §11. Build metadata is ignored.
    public static func < (a: Version, b: Version) -> Bool {
        if (a.major, a.minor, a.patch) != (b.major, b.minor, b.patch) { return (a.major, a.minor, a.patch) < (b.major, b.minor, b.patch) }
        switch (a.prerelease.isEmpty, b.prerelease.isEmpty) {
        case (true, true): return false
        case (true, false): return false       // 1.0.0 > 1.0.0-alpha
        case (false, true): return true
        case (false, false):
            for (x, y) in zip(a.prerelease, b.prerelease) where x != y { return x < y }
            return a.prerelease.count < b.prerelease.count
        }
    }

    /// Equality is precedence equality: build metadata doesn't count.
    public static func == (a: Version, b: Version) -> Bool {
        (a.major, a.minor, a.patch) == (b.major, b.minor, b.patch) && a.prerelease == b.prerelease
    }

    public func hash(into h: inout Hasher) { h.combine(major); h.combine(minor); h.combine(patch); h.combine(prerelease) }

    public enum Part: String, CaseIterable, Sendable { case major, minor, patch, prerelease }

    /// Bumps like `npm version`: a prerelease of the same core is "finished" by patch/minor/major when possible.
    public func bumped(_ part: Part, preid: String = "rc") -> Version {
        switch part {
        case .major: return minor == 0 && patch == 0 && isPrerelease ? Version(major, 0, 0) : Version(major + 1, 0, 0)
        case .minor: return patch == 0 && isPrerelease ? Version(major, minor, 0) : Version(major, minor + 1, 0)
        case .patch: return isPrerelease ? Version(major, minor, patch) : Version(major, minor, patch + 1)
        case .prerelease:
            guard isPrerelease else { return Version(major, minor, patch + 1, prerelease: [.alphanumeric(preid), .numeric(0)]) }
            var pre = prerelease
            if case .numeric(let n)? = pre.last { pre[pre.count - 1] = .numeric(n + 1) } else { pre.append(.numeric(0)) }
            return Version(major, minor, patch, prerelease: pre)
        }
    }
}

extension Character {
    var isASCIIDigit: Bool { isASCII && isNumber }
}
