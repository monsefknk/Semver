import Testing
@testable import SemverKit

private func v(_ s: String) -> Version { Version(s)! }

@Suite struct VersionTests {
    @Test(arguments: ["1.0.0", "0.0.0", "1.2.3-alpha.1", "1.0.0-0.3.7", "1.0.0-x.7.z.92", "1.0.0+20130313144700", "1.0.0-beta+exp.sha.5114f85", "1.0.0-x-y-z.--"])
    func validFromTheSpec(text: String) {
        #expect(Version(text)?.description == text)
    }

    @Test(arguments: ["1", "1.2", "01.2.3", "1.02.3", "1.2.3-01", "1.2.3-", "1.2.3+", "1.2.3-a..b", "1.2.3.4", "a.b.c", "1.2.3-ünicode"])
    func invalid(text: String) {
        #expect(Version(text) == nil)
    }

    @Test func acceptsTagPrefix() { #expect(Version("v2.1.0") == Version(2, 1, 0)) }

    @Test func precedenceExampleFromSpec() {
        // Spec §11.4: 1.0.0-alpha < 1.0.0-alpha.1 < 1.0.0-alpha.beta < 1.0.0-beta < 1.0.0-beta.2 < 1.0.0-beta.11 < 1.0.0-rc.1 < 1.0.0
        let ordered = ["1.0.0-alpha", "1.0.0-alpha.1", "1.0.0-alpha.beta", "1.0.0-beta", "1.0.0-beta.2", "1.0.0-beta.11", "1.0.0-rc.1", "1.0.0"].map(v)
        #expect(ordered.shuffled().sorted() == ordered)
        for (a, b) in zip(ordered, ordered.dropFirst()) { #expect(a < b) }
    }

    @Test func buildMetadataIsIgnoredForPrecedence() {
        #expect(v("1.0.0+a") == v("1.0.0+b"))
        #expect(Set([v("1.0.0+a"), v("1.0.0+b")]).count == 1)
    }

    @Test(arguments: [
        ("1.2.3", Version.Part.patch, "1.2.4"), ("1.2.3", .minor, "1.3.0"), ("1.2.3", .major, "2.0.0"),
        ("1.2.3-rc.1", .patch, "1.2.3"), ("1.3.0-rc.1", .minor, "1.3.0"), ("2.0.0-beta", .major, "2.0.0"),
        ("1.2.3", .prerelease, "1.2.4-rc.0"), ("1.2.4-rc.0", .prerelease, "1.2.4-rc.1"), ("1.2.4-beta", .prerelease, "1.2.4-beta.0"),
    ])
    func bumping(from: String, part: Version.Part, to: String) {
        #expect(v(from).bumped(part).description == to)
    }
}

@Suite struct RangeTests {
    private func check(_ range: String, _ yes: [String], _ no: [String]) {
        let r = VersionRange(range)!
        for s in yes { #expect(r.contains(v(s)), "\(range) should contain \(s)") }
        for s in no { #expect(!r.contains(v(s)), "\(range) should not contain \(s)") }
    }

    @Test func caret() {
        check("^1.2.3", ["1.2.3", "1.9.9"], ["1.2.2", "2.0.0", "2.0.0-beta"])
        check("^0.2.3", ["0.2.3", "0.2.9"], ["0.3.0"])
        check("^0.0.3", ["0.0.3"], ["0.0.4"])
        check("^1.2", ["1.2.0", "1.99.0"], ["2.0.0"])
    }

    @Test func tilde() {
        check("~1.2.3", ["1.2.3", "1.2.9"], ["1.3.0"])
        check("~1", ["1.0.0", "1.9.0"], ["2.0.0"])
    }

    @Test func xRangesHyphensAndUnions() {
        check("1.x", ["1.0.0", "1.5.2"], ["2.0.0", "0.9.0"])
        check("1.2.3 - 2.3", ["1.2.3", "2.3.9"], ["2.4.0", "1.2.2"])
        check(">=1.0.0 <1.5.0 || >=2.0.0", ["1.4.9", "3.0.0"], ["1.5.0", "0.1.0"])
        check("*", ["0.0.1", "99.0.0"], ["1.0.0-alpha"])
    }

    @Test func prereleasesOnlyWhenAskedFor() {
        check(">=1.2.3-alpha.3", ["1.2.3-alpha.7", "1.2.3", "3.0.0"], ["3.4.5-alpha.9", "1.2.3-alpha.2"])
    }

    @Test func maxSatisfying() {
        let tags = ["1.0.0", "1.4.2", "1.5.0-rc.1", "2.0.0", "1.4.10"].map(v)
        #expect(VersionRange("^1.2")!.maxSatisfying(tags) == v("1.4.10"))
        #expect(VersionRange("~3")!.maxSatisfying(tags) == nil)
    }

    @Test func badRanges() {
        #expect(VersionRange("^banana") == nil)
        #expect(VersionRange("1.x.3") == nil)
    }
}
