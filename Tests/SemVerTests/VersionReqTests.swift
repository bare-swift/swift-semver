// SPDX-License-Identifier: Apache-2.0
// Port of semver tests/test_version_req.rs.

import Testing
@testable import SemVer

@Suite("VersionReq (semver tests/test_version_req.rs)")
struct VersionReqTests {
    @Test func basic() {
        let r = req("1.0.0")
        #expect(r.description == "^1.0.0")
        assertMatchAll(r, ["1.0.0", "1.1.0", "1.0.1"])
        assertMatchNone(r, ["0.9.9", "0.10.0", "0.1.0", "1.0.0-pre", "1.0.1-pre"])
    }

    @Test func defaultIsStar() {
        #expect(VersionReq() == VersionReq.star)
    }

    @Test func exact() {
        var r = req("=1.0.0")
        #expect(r.description == "=1.0.0")
        assertMatchAll(r, ["1.0.0"])
        assertMatchNone(r, ["1.0.1", "0.9.9", "0.10.0", "0.1.0", "1.0.0-pre"])

        r = req("=0.9.0")
        #expect(r.description == "=0.9.0")
        assertMatchAll(r, ["0.9.0"])
        assertMatchNone(r, ["0.9.1", "1.9.0", "0.0.9", "0.9.0-pre"])

        r = req("=0.0.2")
        #expect(r.description == "=0.0.2")
        assertMatchAll(r, ["0.0.2"])
        assertMatchNone(r, ["0.0.1", "0.0.3", "0.0.2-pre"])

        r = req("=0.1.0-beta2.a")
        #expect(r.description == "=0.1.0-beta2.a")
        assertMatchAll(r, ["0.1.0-beta2.a"])
        assertMatchNone(r, ["0.9.1", "0.1.0", "0.1.1-beta2.a", "0.1.0-beta2"])

        r = req("=0.1.0+meta")
        #expect(r.description == "=0.1.0")
        assertMatchAll(r, ["0.1.0", "0.1.0+meta", "0.1.0+any"])
    }

    @Test func greaterThan() {
        var r = req(">= 1.0.0")
        #expect(r.description == ">=1.0.0")
        assertMatchAll(r, ["1.0.0", "2.0.0"])
        assertMatchNone(r, ["0.1.0", "0.0.1", "1.0.0-pre", "2.0.0-pre"])

        r = req(">= 2.1.0-alpha2")
        #expect(r.description == ">=2.1.0-alpha2")
        assertMatchAll(r, ["2.1.0-alpha2", "2.1.0-alpha3", "2.1.0", "3.0.0"])
        assertMatchNone(r, ["2.0.0", "2.1.0-alpha1", "2.0.0-alpha2", "3.0.0-alpha2"])
    }

    @Test func lessThan() {
        var r = req("< 1.0.0")
        #expect(r.description == "<1.0.0")
        assertMatchAll(r, ["0.1.0", "0.0.1"])
        assertMatchNone(r, ["1.0.0", "1.0.0-beta", "1.0.1", "0.9.9-alpha"])

        r = req("<= 2.1.0-alpha2")
        assertMatchAll(r, ["2.1.0-alpha2", "2.1.0-alpha1", "2.0.0", "1.0.0"])
        assertMatchNone(r, ["2.1.0", "2.2.0-alpha1", "2.0.0-alpha2", "1.0.0-alpha2"])

        assertMatchAll(req(">1.0.0-alpha, <1.0.0"), ["1.0.0-beta"])
        assertMatchNone(req(">1.0.0-alpha, <1.0"), ["1.0.0-beta"])
        assertMatchNone(req(">1.0.0-alpha, <1"), ["1.0.0-beta"])
    }

    @Test func multiple() {
        var r = req("> 0.0.9, <= 2.5.3")
        #expect(r.description == ">0.0.9, <=2.5.3")
        assertMatchAll(r, ["0.0.10", "1.0.0", "2.5.3"])
        assertMatchNone(r, ["0.0.8", "2.5.4"])

        r = req("0.3.0, 0.4.0")
        #expect(r.description == "^0.3.0, ^0.4.0")
        assertMatchNone(r, ["0.0.8", "0.3.0", "0.4.0"])

        r = req("<= 0.2.0, >= 0.5.0")
        #expect(r.description == "<=0.2.0, >=0.5.0")
        assertMatchNone(r, ["0.0.8", "0.3.0", "0.5.1"])

        r = req("0.1.0, 0.1.4, 0.1.6")
        #expect(r.description == "^0.1.0, ^0.1.4, ^0.1.6")
        assertMatchAll(r, ["0.1.6", "0.1.9"])
        assertMatchNone(r, ["0.1.0", "0.1.4", "0.2.0"])

        #expect(reqErr("> 0.1.0,") == "unexpected end of input while parsing major version number")
        #expect(reqErr("> 0.3.0, ,") == "unexpected character ',' while parsing major version number")

        r = req(">=0.5.1-alpha3, <0.6")
        #expect(r.description == ">=0.5.1-alpha3, <0.6")
        assertMatchAll(r, ["0.5.1-alpha3", "0.5.1-alpha4", "0.5.1-beta", "0.5.1", "0.5.5"])
        assertMatchNone(r, ["0.5.1-alpha1", "0.5.2-alpha3", "0.5.5-pre", "0.5.0-pre"])
        assertMatchNone(r, ["0.6.0", "0.6.0-pre"])

        #expect(reqErr("1.2.3 - 2.3.4") == "expected comma after patch version number, found '-'")
        let many = (1...33).map { ">\($0)" }.joined(separator: ", ")
        #expect(reqErr(many) == "excessive number of version comparators")
    }

    @Test func whitespaceDelimitedComparatorSets() {
        #expect(reqErr("> 0.0.9 <= 2.5.3") == "expected comma after patch version number, found '<'")
    }

    @Test func tilde() {
        var r = req("~1")
        assertMatchAll(r, ["1.0.0", "1.0.1", "1.1.1"])
        assertMatchNone(r, ["0.9.1", "2.9.0", "0.0.9"])

        r = req("~1.2")
        assertMatchAll(r, ["1.2.0", "1.2.1"])
        assertMatchNone(r, ["1.1.1", "1.3.0", "0.0.9"])

        r = req("~1.2.2")
        assertMatchAll(r, ["1.2.2", "1.2.4"])
        assertMatchNone(r, ["1.2.1", "1.9.0", "1.0.9", "2.0.1", "0.1.3"])

        r = req("~1.2.3-beta.2")
        assertMatchAll(r, ["1.2.3", "1.2.4", "1.2.3-beta.2", "1.2.3-beta.4"])
        assertMatchNone(r, ["1.3.3", "1.1.4", "1.2.3-beta.1", "1.2.4-beta.2"])
    }

    @Test func caret() {
        var r = req("^1")
        assertMatchAll(r, ["1.1.2", "1.1.0", "1.2.1", "1.0.1"])
        assertMatchNone(r, ["0.9.1", "2.9.0", "0.1.4"])
        assertMatchNone(r, ["1.0.0-beta1", "0.1.0-alpha", "1.0.1-pre"])

        r = req("^1.1")
        assertMatchAll(r, ["1.1.2", "1.1.0", "1.2.1"])
        assertMatchNone(r, ["0.9.1", "2.9.0", "1.0.1", "0.1.4"])

        r = req("^1.1.2")
        assertMatchAll(r, ["1.1.2", "1.1.4", "1.2.1"])
        assertMatchNone(r, ["0.9.1", "2.9.0", "1.1.1", "0.0.1"])
        assertMatchNone(r, ["1.1.2-alpha1", "1.1.3-alpha1", "2.9.0-alpha1"])

        r = req("^0.1.2")
        assertMatchAll(r, ["0.1.2", "0.1.4"])
        assertMatchNone(r, ["0.9.1", "2.9.0", "1.1.1", "0.0.1"])
        assertMatchNone(r, ["0.1.2-beta", "0.1.3-alpha", "0.2.0-pre"])

        r = req("^0.5.1-alpha3")
        assertMatchAll(r, ["0.5.1-alpha3", "0.5.1-alpha4", "0.5.1-beta", "0.5.1", "0.5.5"])
        assertMatchNone(r, ["0.5.1-alpha1", "0.5.2-alpha3", "0.5.5-pre", "0.5.0-pre", "0.6.0"])

        r = req("^0.0.2")
        assertMatchAll(r, ["0.0.2"])
        assertMatchNone(r, ["0.9.1", "2.9.0", "1.1.1", "0.0.1", "0.1.4"])

        r = req("^0.0")
        assertMatchAll(r, ["0.0.2", "0.0.0"])
        assertMatchNone(r, ["0.9.1", "2.9.0", "1.1.1", "0.1.4"])

        r = req("^0")
        assertMatchAll(r, ["0.9.1", "0.0.2", "0.0.0"])
        assertMatchNone(r, ["2.9.0", "1.1.1"])

        r = req("^1.4.2-beta.5")
        assertMatchAll(r, ["1.4.2", "1.4.3", "1.4.2-beta.5", "1.4.2-beta.6", "1.4.2-c"])
        assertMatchNone(r, ["0.9.9", "2.0.0", "1.4.2-alpha", "1.4.2-beta.4", "1.4.3-beta.5"])
    }

    @Test func wildcard() {
        #expect(reqErr("") == "unexpected end of input while parsing major version number")

        var r = req("*")
        assertMatchAll(r, ["0.9.1", "2.9.0", "0.0.9", "1.0.1", "1.1.1"])
        assertMatchNone(r, ["1.0.0-pre"])
        for s in ["x", "X"] { #expect(r == req(s)) }

        r = req("1.*")
        assertMatchAll(r, ["1.2.0", "1.2.1", "1.1.1", "1.3.0"])
        assertMatchNone(r, ["0.0.9", "1.2.0-pre"])
        for s in ["1.x", "1.X", "1.*.*"] { #expect(r == req(s)) }

        r = req("1.2.*")
        assertMatchAll(r, ["1.2.0", "1.2.2", "1.2.4"])
        assertMatchNone(r, ["1.9.0", "1.0.9", "2.0.1", "0.1.3", "1.2.2-pre"])
        for s in ["1.2.x", "1.2.X"] { #expect(r == req(s)) }
    }

    @Test func logicalOr() {
        #expect(reqErr("=1.2.3 || =2.3.4") == "expected comma after patch version number, found '|'")
        #expect(reqErr("1.1 || =1.2.3") == "expected comma after minor version number, found '|'")
        #expect(reqErr("6.* || 8.* || >= 10.*") == "expected comma after minor version number, found '|'")
    }

    @Test func any() {
        assertMatchAll(VersionReq.star, ["0.0.1", "0.1.0", "1.0.0"])
    }

    @Test func pre() {
        assertMatchAll(req("=2.1.1-really.0"), ["2.1.1-really.0"])
    }

    @Test func parse() {
        #expect(reqErr("\0") == "unexpected character '\\0' while parsing major version number")
        #expect(reqErr(">= >= 0.0.2") == "unexpected character '>' while parsing major version number")
        #expect(reqErr(">== 0.0.2") == "unexpected character '=' while parsing major version number")
        #expect(reqErr("a.0.0") == "unexpected character 'a' while parsing major version number")
        #expect(reqErr("1.0.0-") == "empty identifier segment in pre-release identifier")
        #expect(reqErr(">=") == "unexpected end of input while parsing major version number")
    }

    @Test func comparatorParse() {
        #expect(comparator("1.2.3-alpha").description == "^1.2.3-alpha")
        #expect(comparator("2.X").description == "2.*")
        #expect(comparator("2").description == "^2")
        #expect(comparator("2.x.x").description == "2.*")
        #expect(comparatorErr("1.2.3-01") == "invalid leading zero in pre-release identifier")
        #expect(comparatorErr("1.2.3+4.") == "empty identifier segment in build metadata")
        #expect(comparatorErr(">") == "unexpected end of input while parsing major version number")
        #expect(comparatorErr("1.") == "unexpected end of input while parsing minor version number")
        #expect(comparatorErr("1.*.") == "unexpected character after wildcard in version req")
        #expect(comparatorErr("1.2.3+4ÿ") == "unexpected character 'ÿ' after build metadata")
    }

    @Test func cargo3202() {
        let r = req("0.*.*")
        #expect(r.description == "0.*")
        assertMatchAll(r, ["0.5.0"])
        #expect(req("0.0.*").description == "0.0.*")
    }

    @Test func digitAfterWildcard() {
        #expect(reqErr("*.1") == "unexpected character after wildcard in version req")
        #expect(reqErr("1.*.1") == "unexpected character after wildcard in version req")
        #expect(reqErr(">=1.*.1") == "unexpected character after wildcard in version req")
    }

    @Test func eqHash() {
        #expect(req("^1") == req("^1"))
        #expect(req("^1").hashValue == req("^1").hashValue)
        #expect(req("^1") != req("^2"))
    }

    @Test(arguments: ["=", ">", ">=", "<", "<=", "~", "^"])
    func leadingDigitInPreAndBuild(_ op: String) {
        for tail in ["1.2.3-1a", "1.2.3+1a", "1.2.3-01a", "1.2.3+01", "1.2.3-1+1",
                     "1.2.3-1-1+1-1-1", "1.2.3-1a+1a", "1.2.3-1a-1a+1a-1a-1a"] {
            _ = req("\(op) \(tail)")
        }
    }

    @Test func wildcardAndAnother() {
        let message = "wildcard req (*) must be the only comparator in the version req"
        #expect(reqErr("*, 0.20.0-any") == message)
        #expect(reqErr("0.20.0-any, *") == message)
        #expect(reqErr("0.20.0-any, *, 1.0") == message)
    }
}
