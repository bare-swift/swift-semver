// SPDX-License-Identifier: Apache-2.0
// Port of semver tests/test_version.rs and tests/test_identifier.rs.

import Testing
@testable import SemVer

@Suite("Version (semver tests/test_version.rs)")
struct VersionTests {
    @Test func parse() throws {
        #expect(versionErr("") == "empty string, expected a semver version")
        #expect(versionErr("  ") == "unexpected character ' ' while parsing major version number")
        #expect(versionErr("1") == "unexpected end of input while parsing major version number")
        #expect(versionErr("1.2") == "unexpected end of input while parsing minor version number")
        #expect(versionErr("1.2.3-") == "empty identifier segment in pre-release identifier")
        #expect(versionErr("a.b.c") == "unexpected character 'a' while parsing major version number")
        #expect(versionErr("1.2.3 abc") == "unexpected character ' ' after patch version number")
        #expect(versionErr("1.2.3-01") == "invalid leading zero in pre-release identifier")
        #expect(versionErr("1.2.3++") == "empty identifier segment in build metadata")
        #expect(versionErr("07") == "invalid leading zero in major version number")
        #expect(versionErr("111111111111111111111.0.0") == "value of major version number exceeds u64::MAX")
        #expect(versionErr("8\0") == "unexpected character '\\0' after major version number")

        #expect(version("1.2.3") == Version(1, 2, 3))
        #expect(version("1.2.3") == Version(major: 1, minor: 2, patch: 3, pre: .empty, build: .empty))
        #expect(version("1.2.3-alpha1") == Version(major: 1, minor: 2, patch: 3, pre: prerelease("alpha1")))
        #expect(version("1.2.3+build5") == Version(major: 1, minor: 2, patch: 3, build: buildMetadata("build5")))
        #expect(version("1.2.3+5build") == Version(major: 1, minor: 2, patch: 3, build: buildMetadata("5build")))
        #expect(version("1.2.3-alpha1+build5") == Version(major: 1, minor: 2, patch: 3, pre: prerelease("alpha1"), build: buildMetadata("build5")))
        #expect(version("1.2.3-1.alpha1.9+build5.7.3aedf") == Version(major: 1, minor: 2, patch: 3, pre: prerelease("1.alpha1.9"), build: buildMetadata("build5.7.3aedf")))
        #expect(version("1.2.3-0a.alpha1.9+05build.7.3aedf") == Version(major: 1, minor: 2, patch: 3, pre: prerelease("0a.alpha1.9"), build: buildMetadata("05build.7.3aedf")))
        #expect(version("0.4.0-beta.1+0851523") == Version(major: 0, minor: 4, patch: 0, pre: prerelease("beta.1"), build: buildMetadata("0851523")))
        #expect(version("1.1.0-beta-10") == Version(major: 1, minor: 1, patch: 0, pre: prerelease("beta-10")))
    }

    @Test func eq() {
        #expect(version("1.2.3") == version("1.2.3"))
        #expect(version("1.2.3-alpha1") == version("1.2.3-alpha1"))
        #expect(version("1.2.3+build.42") == version("1.2.3+build.42"))
        #expect(version("1.2.3-alpha1+42") == version("1.2.3-alpha1+42"))
    }

    @Test func ne() {
        #expect(version("0.0.0") != version("0.0.1"))
        #expect(version("0.0.0") != version("0.1.0"))
        #expect(version("0.0.0") != version("1.0.0"))
        #expect(version("1.2.3-alpha") != version("1.2.3-beta"))
        #expect(version("1.2.3+23") != version("1.2.3+42"))
    }

    @Test func display() {
        for s in ["1.2.3", "1.2.3-alpha1", "1.2.3+build.42", "1.2.3-alpha1+42"] {
            #expect(version(s).description == s)
        }
    }

    @Test func lt() {
        #expect(version("0.0.0") < version("1.2.3-alpha2"))
        #expect(version("1.0.0") < version("1.2.3-alpha2"))
        #expect(version("1.2.0") < version("1.2.3-alpha2"))
        #expect(version("1.2.3-alpha1") < version("1.2.3"))
        #expect(version("1.2.3-alpha1") < version("1.2.3-alpha2"))
        #expect(!(version("1.2.3-alpha2") < version("1.2.3-alpha2")))
        #expect(version("1.2.3+23") < version("1.2.3+42"))
    }

    @Test func le() {
        #expect(version("0.0.0") <= version("1.2.3-alpha2"))
        #expect(version("1.0.0") <= version("1.2.3-alpha2"))
        #expect(version("1.2.0") <= version("1.2.3-alpha2"))
        #expect(version("1.2.3-alpha1") <= version("1.2.3-alpha2"))
        #expect(version("1.2.3-alpha2") <= version("1.2.3-alpha2"))
        #expect(version("1.2.3+23") <= version("1.2.3+42"))
    }

    @Test func gt() {
        #expect(version("1.2.3-alpha2") > version("0.0.0"))
        #expect(version("1.2.3-alpha2") > version("1.0.0"))
        #expect(version("1.2.3-alpha2") > version("1.2.0"))
        #expect(version("1.2.3-alpha2") > version("1.2.3-alpha1"))
        #expect(version("1.2.3") > version("1.2.3-alpha2"))
        #expect(!(version("1.2.3-alpha2") > version("1.2.3-alpha2")))
        #expect(!(version("1.2.3+23") > version("1.2.3+42")))
    }

    @Test func ge() {
        #expect(version("1.2.3-alpha2") >= version("0.0.0"))
        #expect(version("1.2.3-alpha2") >= version("1.0.0"))
        #expect(version("1.2.3-alpha2") >= version("1.2.0"))
        #expect(version("1.2.3-alpha2") >= version("1.2.3-alpha1"))
        #expect(version("1.2.3-alpha2") >= version("1.2.3-alpha2"))
        #expect(!(version("1.2.3+23") >= version("1.2.3+42")))
    }

    @Test func specOrder() {
        let vs = ["1.0.0-alpha", "1.0.0-alpha.1", "1.0.0-alpha.beta", "1.0.0-beta",
                  "1.0.0-beta.2", "1.0.0-beta.11", "1.0.0-rc.1", "1.0.0"]
        for i in 1..<vs.count {
            #expect(version(vs[i - 1]) < version(vs[i]), "\(vs[i - 1]) < \(vs[i])")
        }
    }

    @Test func cmpPrecedenceDocExample() {
        // From the Version::cmp_precedence doc comment.
        var versions = ["1.20.0+c144a98", "1.20.0", "1.0.0", "1.0.0-alpha", "1.20.0+bc17664"].map(version)
        versions.sort()
        #expect(versions.map(\.description) == ["1.0.0-alpha", "1.0.0", "1.20.0", "1.20.0+bc17664", "1.20.0+c144a98"])
        #expect(version("1.20.0+c144a98").comparePrecedence(version("1.20.0+bc17664")) == 0)
    }

    @Test func buildMetadataOrder() {
        // From the BuildMetadata Ord comment: 0 < 00 < 1 < 01 < 001 < 2 < 02 < 002 < 10
        let order = ["0", "00", "1", "01", "001", "2", "02", "002", "10"].map(buildMetadata)
        for i in 1..<order.count { #expect(order[i - 1] < order[i]) }
    }
}

@Suite("Identifiers (semver tests/test_identifier.rs)")
struct IdentifierTests {
    @Test func new() {
        var string = ""
        for _ in 0..<280 {
            let id = prerelease(string)
            #expect(id.isEmpty == string.isEmpty)
            #expect(id.string.utf8.count == string.utf8.count)
            #expect(id.string == string)
            #expect(id == id)
            string += "1"
        }
        let long = String(repeating: string, count: 20000)
        #expect(prerelease(long).string == long)
    }

    @Test func eq() {
        #expect(prerelease("-") == prerelease("-"))
        #expect(prerelease("a") != prerelease("aa"))
        #expect(prerelease("aa") != prerelease("a"))
        #expect(prerelease("aaaaaaaaa") != prerelease("a"))
        #expect(prerelease("a") != prerelease("aaaaaaaaa"))
        #expect(prerelease("aaaaaaaaa") != prerelease("bbbbbbbbb"))
        #expect(buildMetadata("1") != buildMetadata("001"))
    }

    @Test func prereleaseError() {
        #expect(prereleaseErr("1.b\0") == "unexpected character in pre-release identifier")
    }
}
