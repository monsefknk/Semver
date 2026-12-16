import ArgumentParser
import Foundation
import SemverKit

@main
struct Semver: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Parse, compare, sort and bump semantic versions.",
        subcommands: [Check.self, Sort.self, Bump.self, Satisfies.self, Compare.self])

    struct Check: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Validate versions and show their parts.")
        @Argument var versions: [String]
        func run() throws {
            var bad = false
            for text in versions {
                if let v = Version(text) {
                    print("✓ \(v)  major \(v.major) · minor \(v.minor) · patch \(v.patch)"
                          + (v.isPrerelease ? " · prerelease \(v.prerelease.map(\.description).joined(separator: "."))" : "")
                          + (v.build.isEmpty ? "" : " · build \(v.build.joined(separator: "."))"))
                } else { print("✗ \(text)  not a valid semantic version"); bad = true }
            }
            if bad { throw ExitCode.failure }
        }
    }

    struct Sort: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Sort versions by precedence (reads stdin when none are given).")
        @Argument var versions: [String] = []
        @Flag(name: .shortAndLong) var reverse = false
        func run() throws {
            let input = versions.isEmpty ? String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self).split(whereSeparator: \.isWhitespace).map(String.init) : versions
            let parsed = input.compactMap(Version.init)
            for v in reverse ? parsed.sorted(by: >) : parsed.sorted() { print(v) }
        }
    }

    struct Bump: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Print the next version.")
        @Argument(help: "major, minor, patch or prerelease") var part: String
        @Argument var version: String
        @Option(help: "Prerelease label for a new prerelease.") var preid = "rc"
        func run() throws {
            guard let p = Version.Part(rawValue: part) else { throw ValidationError("Part must be major, minor, patch or prerelease") }
            guard let v = Version(version) else { throw ValidationError("“\(version)” is not a valid semantic version") }
            print(v.bumped(p, preid: preid))
        }
    }

    struct Satisfies: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Check versions against an npm-style range; prints the ones that match.")
        @Argument var range: String
        @Argument var versions: [String]
        @Flag(help: "Print only the highest matching version.") var max = false
        func run() throws {
            guard let r = VersionRange(range) else { throw ValidationError("Can't parse range “\(range)”") }
            let matching = versions.compactMap(Version.init).filter(r.contains)
            if max { if let m = matching.max() { print(m) } } else { matching.forEach { print($0) } }
            FileHandle.standardError.write(Data("range \(range) means \(r)\n".utf8))
            if matching.isEmpty { throw ExitCode.failure }
        }
    }

    struct Compare: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Compare two versions.")
        @Argument var a: String
        @Argument var b: String
        func run() throws {
            guard let x = Version(a), let y = Version(b) else { throw ValidationError("Both arguments must be valid versions") }
            print(x < y ? "\(x) < \(y)" : x > y ? "\(x) > \(y)" : "\(x) = \(y)")
        }
    }
}
