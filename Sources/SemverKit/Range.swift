import Foundation

/// An npm-style version range: `^1.2.3`, `~1.4`, `>=1.0 <2.0`, `1.x`, `1.0.0 - 2.3`, joined with `||`.
public struct VersionRange: Sendable, CustomStringConvertible {
    struct Comparator: Sendable {
        enum Op: String, Sendable { case lt = "<", le = "<=", gt = ">", ge = ">=", eq = "=" }
        var op: Op
        var version: Version
        func test(_ v: Version) -> Bool {
            switch op {
            case .lt: v < version
            case .le: v <= version
            case .gt: v > version
            case .ge: v >= version
            case .eq: v == version
            }
        }
    }

    /// OR of ANDs.
    let sets: [[Comparator]]
    public let source: String

    public init?(_ text: String) {
        source = text
        var sets: [[Comparator]] = []
        for alternative in text.components(separatedBy: "||") {
            let trimmed = alternative.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed == "*" || trimmed.lowercased() == "x" { sets.append([]); continue }
            let tokens = trimmed.split(separator: " ").map(String.init)
            var set: [Comparator] = []
            if tokens.count == 3, tokens[1] == "-" {
                guard let lo = Partial(tokens[0]), let hi = Partial(tokens[2]) else { return nil }
                set.append(Comparator(op: .ge, version: lo.floor))
                set.append(hi.isFull ? Comparator(op: .le, version: hi.floor) : Comparator(op: .lt, version: hi.ceiling))
            } else {
                for token in tokens {
                    guard let parsed = Self.comparators(token) else { return nil }
                    set += parsed
                }
            }
            sets.append(set)
        }
        self.sets = sets
    }

    static func comparators(_ token: String) -> [Comparator]? {
        for op in ["<=", ">=", "<", ">", "="] where token.hasPrefix(op) {
            guard let p = Partial(String(token.dropFirst(op.count))) else { return nil }
            switch op {
            case ">=": return [Comparator(op: .ge, version: p.floor)]
            case ">": return p.isFull ? [Comparator(op: .gt, version: p.floor)] : [Comparator(op: .ge, version: p.ceiling)]
            case "<": return [Comparator(op: .lt, version: p.floor)]
            case "<=": return p.isFull ? [Comparator(op: .le, version: p.floor)] : [Comparator(op: .lt, version: p.ceiling)]
            default: return p.isFull ? [Comparator(op: .eq, version: p.floor)] : [Comparator(op: .ge, version: p.floor), Comparator(op: .lt, version: p.ceiling)]
            }
        }
        if token.hasPrefix("^") {
            guard let p = Partial(String(token.dropFirst())) else { return nil }
            // Caret allows changes that don't modify the left-most non-zero part.
            let upper: Version
            if p.major > 0 || p.minor == nil { upper = Version(p.major + 1, 0, 0, prerelease: [.numeric(0)]) }
            else if p.minor! > 0 || p.patch == nil { upper = Version(0, p.minor! + 1, 0, prerelease: [.numeric(0)]) }
            else { upper = Version(0, 0, p.patch! + 1, prerelease: [.numeric(0)]) }
            return [Comparator(op: .ge, version: p.floor), Comparator(op: .lt, version: upper)]
        }
        if token.hasPrefix("~") {
            guard let p = Partial(String(token.dropFirst())) else { return nil }
            let upper = p.minor == nil ? Version(p.major + 1, 0, 0, prerelease: [.numeric(0)]) : Version(p.major, p.minor! + 1, 0, prerelease: [.numeric(0)])
            return [Comparator(op: .ge, version: p.floor), Comparator(op: .lt, version: upper)]
        }
        guard let p = Partial(token) else { return nil }
        return p.isFull ? [Comparator(op: .eq, version: p.floor)] : [Comparator(op: .ge, version: p.floor), Comparator(op: .lt, version: p.ceiling)]
    }

    /// Prereleases only satisfy a range if some comparator in the same set names the same
    /// major.minor.patch with a prerelease (npm's rule), so `^1.0.0` doesn't pull in `2.0.0-beta`.
    public func contains(_ v: Version) -> Bool {
        sets.contains { set in
            guard set.allSatisfy({ $0.test(v) }) else { return false }
            guard v.isPrerelease else { return true }
            return set.contains { c in
                c.version.isPrerelease && c.version.prerelease != [.numeric(0)] &&
                (c.version.major, c.version.minor, c.version.patch) == (v.major, v.minor, v.patch)
            }
        }
    }

    /// The highest version in `versions` that the range allows.
    public func maxSatisfying(_ versions: [Version]) -> Version? { versions.filter(contains).max() }

    public var description: String {
        sets.map { set in set.isEmpty ? "*" : set.map { "\($0.op.rawValue)\($0.version)" }.joined(separator: " ") }.joined(separator: " || ")
    }
}

/// A possibly incomplete version like `1`, `1.2`, `1.x` or a full `1.2.3-beta.1`.
struct Partial {
    var major: Int, minor: Int?, patch: Int?
    var full: Version?

    init?(_ text: String) {
        let t = text.hasPrefix("v") ? String(text.dropFirst()) : text
        if let v = Version(t) { major = v.major; minor = v.minor; patch = v.patch; full = v; return }
        let parts = t.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard (1...3).contains(parts.count), let m = Version.number(parts[0]) else { return nil }
        func part(_ i: Int) -> Int?? {
            guard i < parts.count else { return .some(nil) }
            if ["x", "X", "*"].contains(parts[i]) { return .some(nil) }
            return Version.number(parts[i]).map { .some($0) }
        }
        guard let mi = part(1), let pa = part(2) else { return nil }
        if mi == nil && pa != nil { return nil }
        major = m; minor = mi; patch = pa; full = nil
    }

    var isFull: Bool { full != nil }
    var floor: Version { full ?? Version(major, minor ?? 0, patch ?? 0) }
    /// The first version *above* the partial (with -0 so prereleases of it are excluded too).
    var ceiling: Version {
        if minor == nil { return Version(major + 1, 0, 0, prerelease: [.numeric(0)]) }
        if patch == nil { return Version(major, minor! + 1, 0, prerelease: [.numeric(0)]) }
        return Version(major, minor!, patch! + 1, prerelease: [.numeric(0)])
    }
}
