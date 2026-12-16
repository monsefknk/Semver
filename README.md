# Semver 🏷️ — semantic versions, done by the spec

[![CI](https://github.com/monsefknk/Semver/actions/workflows/ci.yml/badge.svg)](https://github.com/monsefknk/Semver/actions/workflows/ci.yml)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)
![SemVer 2.0.0](https://img.shields.io/badge/SemVer-2.0.0-3F4551)
![License](https://img.shields.io/badge/license-MIT-lightgrey)

A strict [Semantic Versioning 2.0.0](https://semver.org) library for Swift (`SemverKit`) plus a small CLI.
It parses, sorts by precedence, bumps like `npm version`, and checks npm-style ranges.

```console
$ semver sort 1.10.0 1.2.0 1.2.0-rc.1 1.2.0-beta.11 1.2.0-beta.2 0.9.9
0.9.9
1.2.0-beta.2
1.2.0-beta.11
1.2.0-rc.1
1.2.0
1.10.0

$ semver satisfies ^1.2 1.0.0 1.4.2 1.5.0-rc.1 2.0.0 1.4.10 --max
range ^1.2 means >=1.2.0 <2.0.0-0
1.4.10

$ semver bump prerelease 2.0.0 --preid beta
2.0.1-beta.0

$ semver check v1.2.3-alpha.1+build.7 01.2.3
✓ 1.2.3-alpha.1+build.7  major 1 · minor 2 · patch 3 · prerelease alpha.1 · build build.7
✗ 01.2.3  not a valid semantic version

```

## In code

```swift
import SemverKit

let tags = ["1.0.0", "1.4.2", "1.5.0-rc.1", "2.0.0"].compactMap(Version.init)
VersionRange("^1.2")!.maxSatisfying(tags)      // 1.4.2
Version("1.2.3-rc.1")!.bumped(.patch)          // 1.2.3
Version("1.0.0-alpha")! < Version("1.0.0")!    // true
```

## The details it gets right

- **Precedence** exactly per spec §11: numeric identifiers compare as numbers (`beta.2 < beta.11`), numeric before alphanumeric, a shorter prerelease sorts first, build metadata ignored
- **Strict parsing**: no leading zeros, no empty identifiers, ASCII only; a `v` prefix is accepted for git tags
- **Ranges**: `^`, `~`, `1.x`, `1.2.3 - 2.3`, comparators, `||` unions, with npm's rule that prereleases match only when the range names the same `major.minor.patch` with a prerelease, so `^1.0.0` never resolves to `2.0.0-beta`
- **Bumping** like `npm version`: `1.3.0-rc.1` + minor → `1.3.0`, `1.2.3` + prerelease → `1.2.4-rc.0`

```bash
swift test      # every example from the spec, plus range and bump tables
```

## License

MIT — see [LICENSE](LICENSE).
