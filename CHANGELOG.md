# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.0] - 2026-12-18

### Added
- `Version` is a SemVer 2.0.0 version. It is `Comparable` (a total order that includes build metadata) and `LosslessStringConvertible`, and `comparePrecedence(_:)` gives spec precedence.
- `Prerelease` and `BuildMetadata` are validated identifiers with the semver crate's ordering rules.
- `VersionReq` and `Comparator` implement Cargo-style requirements: `=`, `>`, `>=`, `<`, `<=`, `~`, `^`, wildcards (`*`, `x`, `X`), comma-separated sets of at most 32 comparators, and pre-release opt-in matching.
- `SemVerError` is the single error enum. Its `description` matches the semver crate's messages exactly.
- The tests port semver's `test_version.rs`, `test_version_req.rs` and `test_identifier.rs`.
