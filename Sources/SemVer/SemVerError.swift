// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// The single error type thrown when parsing versions and requirements.
///
/// `description` reproduces the Rust `semver` crate's messages exactly, for
/// example `unexpected character 'q' while parsing minor version number`.
public enum SemVerError: Error, Sendable, Hashable, CustomStringConvertible {
    /// Which part of a version was being parsed.
    public enum Position: Sendable, Hashable, CustomStringConvertible {
        case major, minor, patch, pre, build

        public var description: String {
            switch self {
            case .major: "major version number"
            case .minor: "minor version number"
            case .patch: "patch version number"
            case .pre: "pre-release identifier"
            case .build: "build metadata"
            }
        }
    }

    case empty
    case unexpectedEnd(Position)
    case unexpectedChar(Position, Unicode.Scalar)
    case unexpectedCharAfter(Position, Unicode.Scalar)
    case expectedCommaFound(Position, Unicode.Scalar)
    case leadingZero(Position)
    case overflow(Position)
    case emptySegment(Position)
    case illegalCharacter(Position)
    case wildcardNotTheOnlyComparator(Unicode.Scalar)
    case unexpectedAfterWildcard
    case excessiveComparators

    public var description: String {
        switch self {
        case .empty:
            "empty string, expected a semver version"
        case .unexpectedEnd(let pos):
            "unexpected end of input while parsing \(pos)"
        case .unexpectedChar(let pos, let ch):
            "unexpected character \(quoted(ch)) while parsing \(pos)"
        case .unexpectedCharAfter(let pos, let ch):
            "unexpected character \(quoted(ch)) after \(pos)"
        case .expectedCommaFound(let pos, let ch):
            "expected comma after \(pos), found \(quoted(ch))"
        case .leadingZero(let pos):
            "invalid leading zero in \(pos)"
        case .overflow(let pos):
            "value of \(pos) exceeds u64::MAX"
        case .emptySegment(let pos):
            "empty identifier segment in \(pos)"
        case .illegalCharacter(let pos):
            "unexpected character in \(pos)"
        case .wildcardNotTheOnlyComparator(let ch):
            "wildcard req (\(Character(ch))) must be the only comparator in the version req"
        case .unexpectedAfterWildcard:
            "unexpected character after wildcard in version req"
        case .excessiveComparators:
            "excessive number of version comparators"
        }
    }
}

/// Quotes a character the way Rust's `{:?}` does for `char` (with `'\0'`
/// for NUL, as the semver crate special-cases).
private func quoted(_ ch: Unicode.Scalar) -> String {
    switch ch {
    case "\0": return "'\\0'"
    case "\t": return "'\\t'"
    case "\r": return "'\\r'"
    case "\n": return "'\\n'"
    case "'": return "'\\''"
    case "\\": return "'\\\\'"
    default:
        if ch.value < 0x20 || ch.value == 0x7F {
            return "'\\u{\(String(ch.value, radix: 16))}'"
        }
        return "'\(Character(ch))'"
    }
}
