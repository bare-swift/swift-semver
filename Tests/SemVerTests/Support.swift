// SPDX-License-Identifier: Apache-2.0
// Port of semver tests/util/mod.rs.

import Testing
@testable import SemVer

func version(_ text: String) -> Version {
    do { return try Version.parse(text) } catch {
        Issue.record("Version.parse(\(text)) failed: \(error)")
        return Version(0, 0, 0)
    }
}

func versionErr(_ text: String) -> String {
    do {
        let v = try Version.parse(text)
        Issue.record("expected error for \(text), got \(v)")
        return ""
    } catch { return error.description }
}

func req(_ text: String) -> VersionReq {
    do { return try VersionReq.parse(text) } catch {
        Issue.record("VersionReq.parse(\(text)) failed: \(error)")
        return .star
    }
}

func reqErr(_ text: String) -> String {
    do {
        let r = try VersionReq.parse(text)
        Issue.record("expected error for \(text), got \(r)")
        return ""
    } catch { return error.description }
}

func comparator(_ text: String) -> Comparator {
    do { return try Comparator.parse(text) } catch {
        Issue.record("Comparator.parse(\(text)) failed: \(error)")
        return Comparator(op: .exact, major: 0)
    }
}

func comparatorErr(_ text: String) -> String {
    do {
        let c = try Comparator.parse(text)
        Issue.record("expected error for \(text), got \(c)")
        return ""
    } catch { return error.description }
}

func prerelease(_ text: String) -> Prerelease {
    do { return try Prerelease(text) } catch {
        Issue.record("Prerelease(\(text)) failed: \(error)")
        return .empty
    }
}

func prereleaseErr(_ text: String) -> String {
    do {
        _ = try Prerelease(text)
        Issue.record("expected error for \(text)")
        return ""
    } catch { return error.description }
}

func buildMetadata(_ text: String) -> BuildMetadata {
    do { return try BuildMetadata(text) } catch {
        Issue.record("BuildMetadata(\(text)) failed: \(error)")
        return .empty
    }
}

func assertMatchAll(_ r: VersionReq, _ versions: [String], sourceLocation: SourceLocation = #_sourceLocation) {
    for s in versions {
        #expect(r.matches(version(s)), "did not match \(s)", sourceLocation: sourceLocation)
    }
}

func assertMatchNone(_ r: VersionReq, _ versions: [String], sourceLocation: SourceLocation = #_sourceLocation) {
    for s in versions {
        #expect(!r.matches(version(s)), "matched \(s)", sourceLocation: sourceLocation)
    }
}
