# ``SemVer``

Semantic versions and Cargo-style version requirements, translated from the Rust `semver` crate. It's Sendable and Foundation-free.

## Overview

```swift
import SemVer

let req = try VersionReq.parse(">=1.2, <2")
req.matches(try Version.parse("1.9.0"))   // true
```

## Topics

### Versions

- ``Version``
- ``Prerelease``
- ``BuildMetadata``

### Requirements

- ``VersionReq``
- ``Comparator``

### Errors

- ``SemVerError``
