// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// A SemVer 2.0.0 version: `major.minor.patch[-pre][+build]`.
///
/// Ordering compares major, minor, patch, pre-release and then build
/// metadata, so it is a total order consistent with `==`. Use
/// ``comparePrecedence(_:)`` for SemVer precedence, which ignores build
/// metadata.
public struct Version: Sendable, Hashable, Comparable, CustomStringConvertible, LosslessStringConvertible {
    public var major: UInt64
    public var minor: UInt64
    public var patch: UInt64
    public var pre: Prerelease
    public var build: BuildMetadata

    /// Creates `major.minor.patch` with no pre-release or build metadata.
    public init(_ major: UInt64, _ minor: UInt64, _ patch: UInt64) {
        self.init(major: major, minor: minor, patch: patch)
    }

    public init(
        major: UInt64,
        minor: UInt64,
        patch: UInt64,
        pre: Prerelease = .empty,
        build: BuildMetadata = .empty
    ) {
        self.major = major
        self.minor = minor
        self.patch = patch
        self.pre = pre
        self.build = build
    }

    /// Parses a version such as `1.2.3-rc.1+build.5`.
    public static func parse(_ text: String) throws(SemVerError) -> Version {
        try Parser.version(Array(text.utf8))
    }

    /// Parses a version, returning `nil` on failure.
    public init?(_ description: String) {
        guard let v = try? Version.parse(description) else { return nil }
        self = v
    }

    public var description: String {
        var s = "\(major).\(minor).\(patch)"
        if !pre.isEmpty { s += "-\(pre)" }
        if !build.isEmpty { s += "+\(build)" }
        return s
    }

    /// SemVer precedence: like `<` but ignoring build metadata.
    /// Returns a negative number, zero, or a positive number.
    public func comparePrecedence(_ other: Version) -> Int {
        if major != other.major { return major < other.major ? -1 : 1 }
        if minor != other.minor { return minor < other.minor ? -1 : 1 }
        if patch != other.patch { return patch < other.patch ? -1 : 1 }
        return Prerelease.compare(pre, other.pre)
    }

    public static func < (lhs: Version, rhs: Version) -> Bool {
        let c = lhs.comparePrecedence(rhs)
        if c != 0 { return c < 0 }
        return BuildMetadata.compare(lhs.build, rhs.build) < 0
    }
}

/// A pre-release identifier such as `alpha.1`. Empty means "release".
public struct Prerelease: Sendable, Hashable, Comparable, CustomStringConvertible {
    /// The dot-separated identifier text, without the leading `-`.
    public let string: String

    /// No pre-release.
    public static let empty = Prerelease(unchecked: "")

    /// Validates and wraps a pre-release identifier.
    public init(_ text: String) throws(SemVerError) {
        let bytes = Array(text.utf8)
        var i = 0
        let s = try Parser.identifier(bytes, &i, .pre)
        guard i == bytes.count else { throw .illegalCharacter(.pre) }
        self.string = s
    }

    init(unchecked string: String) { self.string = string }

    public var isEmpty: Bool { string.isEmpty }
    public var description: String { string }

    public static func < (lhs: Prerelease, rhs: Prerelease) -> Bool { compare(lhs, rhs) < 0 }

    /// SemVer § 11 pre-release precedence. A release (empty) sorts after
    /// every pre-release.
    static func compare(_ lhs: Prerelease, _ rhs: Prerelease) -> Int {
        if lhs.string == rhs.string { return 0 }
        if lhs.isEmpty { return 1 }
        if rhs.isEmpty { return -1 }
        return compareDotted(lhs.string, rhs.string) { l, r in
            // Numeric identifiers compare numerically (no leading zeros are
            // possible here, so length then lexical order is enough).
            l.count != r.count ? (l.count < r.count ? -1 : 1) : lexical(l, r)
        }
    }
}

/// Build metadata such as `build.5`. Empty means none.
public struct BuildMetadata: Sendable, Hashable, Comparable, CustomStringConvertible {
    /// The dot-separated identifier text, without the leading `+`.
    public let string: String

    /// No build metadata.
    public static let empty = BuildMetadata(unchecked: "")

    /// Validates and wraps build metadata.
    public init(_ text: String) throws(SemVerError) {
        let bytes = Array(text.utf8)
        var i = 0
        let s = try Parser.identifier(bytes, &i, .build)
        guard i == bytes.count else { throw .illegalCharacter(.build) }
        self.string = s
    }

    init(unchecked string: String) { self.string = string }

    public var isEmpty: Bool { string.isEmpty }
    public var description: String { string }

    public static func < (lhs: BuildMetadata, rhs: BuildMetadata) -> Bool { compare(lhs, rhs) < 0 }

    /// Total order on build metadata, matching the semver crate:
    /// `0 < 00 < 1 < 01 < 001 < 2 < … < 10`.
    static func compare(_ lhs: BuildMetadata, _ rhs: BuildMetadata) -> Int {
        if lhs.string == rhs.string { return 0 }
        return compareDotted(lhs.string, rhs.string) { l, r in
            let lv = l.drop(while: { $0 == UInt8(ascii: "0") })
            let rv = r.drop(while: { $0 == UInt8(ascii: "0") })
            if lv.count != rv.count { return lv.count < rv.count ? -1 : 1 }
            let c = lexical(lv, rv)
            if c != 0 { return c }
            return l.count == r.count ? 0 : (l.count < r.count ? -1 : 1)
        }
    }
}

/// Compares two dot-separated identifier lists field by field.
/// All-digit fields sort before others, all-digit pairs use `numeric`, and
/// a longer list wins when every shared field is equal.
private func compareDotted(
    _ lhs: String,
    _ rhs: String,
    numeric: (ArraySlice<UInt8>, ArraySlice<UInt8>) -> Int
) -> Int {
    let l = Array(lhs.utf8).split(separator: UInt8(ascii: "."), omittingEmptySubsequences: false)
    let r = Array(rhs.utf8).split(separator: UInt8(ascii: "."), omittingEmptySubsequences: false)
    for (index, lf) in l.enumerated() {
        guard index < r.count else { return 1 }
        let rf = r[index]
        let lDigits = lf.allSatisfy(isDigit)
        let rDigits = rf.allSatisfy(isDigit)
        let c: Int
        switch (lDigits, rDigits) {
        case (true, true): c = numeric(lf, rf)
        case (true, false): return -1
        case (false, true): return 1
        case (false, false): c = lexical(lf, rf)
        }
        if c != 0 { return c }
    }
    return l.count == r.count ? 0 : -1
}

private func lexical(_ l: ArraySlice<UInt8>, _ r: ArraySlice<UInt8>) -> Int {
    for (a, b) in zip(l, r) where a != b { return a < b ? -1 : 1 }
    return l.count == r.count ? 0 : (l.count < r.count ? -1 : 1)
}

@inline(__always)
func isDigit(_ b: UInt8) -> Bool { b >= UInt8(ascii: "0") && b <= UInt8(ascii: "9") }
