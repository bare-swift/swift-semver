// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// One comparator of a requirement, such as `>=1.2`, `~1.2.3-beta` or `1.*`.
public struct Comparator: Sendable, Hashable, CustomStringConvertible {
    /// The comparison operator. A bare version means ``Op/caret``.
    public enum Op: Sendable, Hashable {
        /// `=I.J.K`: exactly this version (partial versions match the prefix).
        case exact
        /// `>I.J.K`
        case greater
        /// `>=I.J.K`
        case greaterEq
        /// `<I.J.K`
        case less
        /// `<=I.J.K`
        case lessEq
        /// `~I.J.K`: patch updates (minor updates if only the major is given).
        case tilde
        /// `^I.J.K`: updates that keep the leftmost non-zero component.
        case caret
        /// `I.J.*`: any version with this prefix.
        case wildcard
    }

    public var op: Op
    public var major: UInt64
    public var minor: UInt64?
    /// Present only when `minor` is present.
    public var patch: UInt64?
    /// Present only when `patch` is present.
    public var pre: Prerelease

    public init(op: Op, major: UInt64, minor: UInt64? = nil, patch: UInt64? = nil, pre: Prerelease = .empty) {
        self.op = op
        self.major = major
        self.minor = minor
        self.patch = patch
        self.pre = pre
    }

    /// Parses a single comparator.
    public static func parse(_ text: String) throws(SemVerError) -> Comparator {
        let bytes = Array(text.utf8)
        var i = 0
        Parser.skipSpaces(bytes, &i)
        let (comparator, pos) = try Parser.comparator(bytes, &i)
        if i < bytes.count { throw .unexpectedCharAfter(pos, Parser.scalar(bytes, at: i)) }
        return comparator
    }

    /// Whether `version` satisfies this comparator on its own.
    public func matches(_ version: Version) -> Bool {
        matchesImpl(version) && (version.pre.isEmpty || preIsCompatible(version))
    }

    public var description: String {
        var s: String
        switch op {
        case .exact: s = "="
        case .greater: s = ">"
        case .greaterEq: s = ">="
        case .less: s = "<"
        case .lessEq: s = "<="
        case .tilde: s = "~"
        case .caret: s = "^"
        case .wildcard: s = ""
        }
        s += String(major)
        if let minor {
            s += ".\(minor)"
            if let patch {
                s += ".\(patch)"
                if !pre.isEmpty { s += "-\(pre)" }
            } else if op == .wildcard {
                s += ".*"
            }
        } else if op == .wildcard {
            s += ".*"
        }
        return s
    }

    // MARK: Evaluation (semver src/eval.rs)

    func matchesImpl(_ v: Version) -> Bool {
        switch op {
        case .exact, .wildcard: matchesExact(v)
        case .greater: matchesGreater(v)
        case .greaterEq: matchesExact(v) || matchesGreater(v)
        case .less: matchesLess(v)
        case .lessEq: matchesExact(v) || matchesLess(v)
        case .tilde: matchesTilde(v)
        case .caret: matchesCaret(v)
        }
    }

    func preIsCompatible(_ v: Version) -> Bool {
        major == v.major && minor == v.minor && patch == v.patch && !pre.isEmpty
    }

    private func matchesExact(_ v: Version) -> Bool {
        if v.major != major { return false }
        if let minor, v.minor != minor { return false }
        if let patch, v.patch != patch { return false }
        return v.pre == pre
    }

    private func matchesGreater(_ v: Version) -> Bool {
        if v.major != major { return v.major > major }
        guard let minor else { return false }
        if v.minor != minor { return v.minor > minor }
        guard let patch else { return false }
        if v.patch != patch { return v.patch > patch }
        return v.pre > pre
    }

    private func matchesLess(_ v: Version) -> Bool {
        if v.major != major { return v.major < major }
        guard let minor else { return false }
        if v.minor != minor { return v.minor < minor }
        guard let patch else { return false }
        if v.patch != patch { return v.patch < patch }
        return v.pre < pre
    }

    private func matchesTilde(_ v: Version) -> Bool {
        if v.major != major { return false }
        if let minor, v.minor != minor { return false }
        if let patch, v.patch != patch { return v.patch > patch }
        return v.pre >= pre
    }

    private func matchesCaret(_ v: Version) -> Bool {
        if v.major != major { return false }
        guard let minor else { return true }
        guard let patch else {
            return major > 0 ? v.minor >= minor : v.minor == minor
        }
        if major > 0 {
            if v.minor != minor { return v.minor > minor }
            if v.patch != patch { return v.patch > patch }
        } else if minor > 0 {
            if v.minor != minor { return false }
            if v.patch != patch { return v.patch > patch }
        } else if v.minor != minor || v.patch != patch {
            return false
        }
        return v.pre >= pre
    }
}

/// A Cargo-style version requirement: comma-separated comparators that must
/// all match, such as `>=1.2, <2` or `^0.4.1`.
///
/// A pre-release version only matches when some comparator names the same
/// `major.minor.patch` with a pre-release of its own, so `^1.0.0` does not
/// match `1.1.0-beta`.
public struct VersionReq: Sendable, Hashable, CustomStringConvertible, LosslessStringConvertible {
    public var comparators: [Comparator]

    /// No constraint (`*`). Matches every version without a pre-release.
    public static let star = VersionReq(comparators: [])

    /// The most comparators a requirement may have.
    public static let maxComparators = 32

    public init(comparators: [Comparator] = []) {
        self.comparators = comparators
    }

    /// Parses a requirement.
    public static func parse(_ text: String) throws(SemVerError) -> VersionReq {
        try Parser.versionReq(Array(text.utf8))
    }

    /// Parses a requirement, returning `nil` on failure.
    public init?(_ description: String) {
        guard let r = try? VersionReq.parse(description) else { return nil }
        self = r
    }

    /// Whether `version` satisfies every comparator.
    public func matches(_ version: Version) -> Bool {
        for c in comparators where !c.matchesImpl(version) { return false }
        if version.pre.isEmpty { return true }
        return comparators.contains { $0.preIsCompatible(version) }
    }

    public var description: String {
        comparators.isEmpty ? "*" : comparators.map(\.description).joined(separator: ", ")
    }
}

// MARK: - Parser (semver src/parse.rs)

enum Parser {
    static func scalar(_ b: [UInt8], at i: Int) -> Unicode.Scalar {
        String(decoding: b[i...], as: UTF8.self).unicodeScalars.first!
    }

    static func skipSpaces(_ b: [UInt8], _ i: inout Int) {
        while i < b.count, b[i] == UInt8(ascii: " ") { i += 1 }
    }

    static func version(_ b: [UInt8]) throws(SemVerError) -> Version {
        if b.isEmpty { throw .empty }
        var i = 0
        var pos = SemVerError.Position.major
        let major = try numeric(b, &i, pos)
        try dot(b, &i, pos)
        pos = .minor
        let minor = try numeric(b, &i, pos)
        try dot(b, &i, pos)
        pos = .patch
        let patch = try numeric(b, &i, pos)

        var pre = Prerelease.empty
        if i < b.count, b[i] == UInt8(ascii: "-") {
            i += 1
            pos = .pre
            pre = Prerelease(unchecked: try identifier(b, &i, .pre))
            if pre.isEmpty { throw .emptySegment(.pre) }
        }
        var build = BuildMetadata.empty
        if i < b.count, b[i] == UInt8(ascii: "+") {
            i += 1
            pos = .build
            build = BuildMetadata(unchecked: try identifier(b, &i, .build))
            if build.isEmpty { throw .emptySegment(.build) }
        }
        if i < b.count { throw .unexpectedCharAfter(pos, scalar(b, at: i)) }
        return Version(major: major, minor: minor, patch: patch, pre: pre, build: build)
    }

    static func numeric(_ b: [UInt8], _ i: inout Int, _ pos: SemVerError.Position) throws(SemVerError) -> UInt64 {
        var len = 0
        var value: UInt64 = 0
        while i + len < b.count, isDigit(b[i + len]) {
            if value == 0 && len > 0 { throw .leadingZero(pos) }
            let (m, o1) = value.multipliedReportingOverflow(by: 10)
            let (s, o2) = m.addingReportingOverflow(UInt64(b[i + len] - UInt8(ascii: "0")))
            if o1 || o2 { throw .overflow(pos) }
            value = s
            len += 1
        }
        if len > 0 {
            i += len
            return value
        }
        if i < b.count { throw .unexpectedChar(pos, scalar(b, at: i)) }
        throw .unexpectedEnd(pos)
    }

    static func dot(_ b: [UInt8], _ i: inout Int, _ pos: SemVerError.Position) throws(SemVerError) {
        if i < b.count, b[i] == UInt8(ascii: ".") {
            i += 1
        } else if i < b.count {
            throw .unexpectedCharAfter(pos, scalar(b, at: i))
        } else {
            throw .unexpectedEnd(pos)
        }
    }

    /// Dot-separated `[0-9A-Za-z-]+` segments. Returns "" (consuming nothing)
    /// if the input does not start with an identifier byte or `.`.
    static func identifier(_ b: [UInt8], _ i: inout Int, _ pos: SemVerError.Position) throws(SemVerError) -> String {
        let start = i
        var accumulated = 0
        var segment = 0
        var segmentHasNonDigit = false
        while true {
            let index = start + accumulated + segment
            let c: UInt8? = index < b.count ? b[index] : nil
            switch c {
            case .some(UInt8(ascii: "A")...UInt8(ascii: "Z")),
                 .some(UInt8(ascii: "a")...UInt8(ascii: "z")),
                 .some(UInt8(ascii: "-")):
                segment += 1
                segmentHasNonDigit = true
            case .some(UInt8(ascii: "0")...UInt8(ascii: "9")):
                segment += 1
            default:
                if segment == 0 {
                    if accumulated == 0 && c != UInt8(ascii: ".") { return "" }
                    throw .emptySegment(pos)
                }
                if pos == .pre && segment > 1 && !segmentHasNonDigit && b[start + accumulated] == UInt8(ascii: "0") {
                    throw .leadingZero(pos)
                }
                accumulated += segment
                if c == UInt8(ascii: ".") {
                    accumulated += 1
                    segment = 0
                    segmentHasNonDigit = false
                } else {
                    i = start + accumulated
                    return String(decoding: b[start..<i], as: UTF8.self)
                }
            }
        }
    }

    static func wildcard(_ b: [UInt8], at i: Int) -> Unicode.Scalar? {
        guard i < b.count else { return nil }
        switch b[i] {
        case UInt8(ascii: "*"): return "*"
        case UInt8(ascii: "x"): return "x"
        case UInt8(ascii: "X"): return "X"
        default: return nil
        }
    }

    static func parseOp(_ b: [UInt8], _ i: inout Int) -> Comparator.Op {
        func at(_ k: Int) -> UInt8? { i + k < b.count ? b[i + k] : nil }
        switch at(0) {
        case .some(UInt8(ascii: "=")):
            i += 1; return .exact
        case .some(UInt8(ascii: ">")):
            if at(1) == UInt8(ascii: "=") { i += 2; return .greaterEq }
            i += 1; return .greater
        case .some(UInt8(ascii: "<")):
            if at(1) == UInt8(ascii: "=") { i += 2; return .lessEq }
            i += 1; return .less
        case .some(UInt8(ascii: "~")):
            i += 1; return .tilde
        case .some(UInt8(ascii: "^")):
            i += 1; return .caret
        default:
            return .caret
        }
    }

    static func comparator(_ b: [UInt8], _ i: inout Int) throws(SemVerError) -> (Comparator, SemVerError.Position) {
        let opStart = i
        var op = parseOp(b, &i)
        let defaultOp = i == opStart
        skipSpaces(b, &i)

        var pos = SemVerError.Position.major
        let major = try numeric(b, &i, pos)
        var hasWildcard = false

        var minor: UInt64?
        if i < b.count, b[i] == UInt8(ascii: ".") {
            i += 1
            pos = .minor
            if wildcard(b, at: i) != nil {
                i += 1
                hasWildcard = true
                if defaultOp { op = .wildcard }
            } else {
                minor = try numeric(b, &i, pos)
            }
        }

        var patch: UInt64?
        if i < b.count, b[i] == UInt8(ascii: ".") {
            i += 1
            pos = .patch
            if wildcard(b, at: i) != nil {
                i += 1
                if defaultOp { op = .wildcard }
            } else if hasWildcard {
                throw .unexpectedAfterWildcard
            } else {
                patch = try numeric(b, &i, pos)
            }
        }

        var pre = Prerelease.empty
        if patch != nil, i < b.count, b[i] == UInt8(ascii: "-") {
            i += 1
            pos = .pre
            pre = Prerelease(unchecked: try identifier(b, &i, .pre))
            if pre.isEmpty { throw .emptySegment(pos) }
        }

        if patch != nil, i < b.count, b[i] == UInt8(ascii: "+") {
            i += 1
            pos = .build
            let build = try identifier(b, &i, .build)
            if build.isEmpty { throw .emptySegment(pos) }
        }

        skipSpaces(b, &i)
        return (Comparator(op: op, major: major, minor: minor, patch: patch, pre: pre), pos)
    }

    static func versionReq(_ b: [UInt8]) throws(SemVerError) -> VersionReq {
        var i = 0
        skipSpaces(b, &i)
        if let ch = wildcard(b, at: i) {
            var rest = i + 1
            skipSpaces(b, &rest)
            if rest == b.count { return .star }
            if b[rest] == UInt8(ascii: ",") { throw .wildcardNotTheOnlyComparator(ch) }
            throw .unexpectedAfterWildcard
        }

        var comparators: [Comparator] = []
        while true {
            let start = i
            let parsed: (Comparator, SemVerError.Position)
            do {
                parsed = try comparator(b, &i)
            } catch {
                if let ch = wildcard(b, at: start) {
                    var rest = start + 1
                    skipSpaces(b, &rest)
                    if rest == b.count || b[rest] == UInt8(ascii: ",") {
                        throw .wildcardNotTheOnlyComparator(ch)
                    }
                }
                throw error
            }
            comparators.append(parsed.0)
            if i == b.count { return VersionReq(comparators: comparators) }
            guard b[i] == UInt8(ascii: ",") else {
                throw .expectedCommaFound(parsed.1, scalar(b, at: i))
            }
            i += 1
            skipSpaces(b, &i)
            if comparators.count == VersionReq.maxComparators { throw .excessiveComparators }
        }
    }
}
