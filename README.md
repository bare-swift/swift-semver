# swift-semver

Semantic versions and Cargo-style version requirements, translated from the Rust [`semver`](https://crates.io/crates/semver) crate. It's Sendable and Foundation-free.

Part of the [bare-swift](https://github.com/bare-swift) ecosystem.

## Install

```swift
.package(url: "https://github.com/bare-swift/swift-semver.git", from: "0.1.0")
```

```swift
.product(name: "SemVer", package: "swift-semver")
```

## Usage

```swift
import SemVer

let v = try Version.parse("1.4.2-beta.6+build.7")
v.major          // 1
v.pre.string     // "beta.6"

let req = try VersionReq.parse(">=1.2, <2")
req.matches(try Version.parse("1.9.0"))   // true
req.matches(try Version.parse("2.0.0"))   // false

// Pre-releases only match when the requirement opts in for that exact version:
try VersionReq.parse("^1.4.2-beta.5").matches(v)   // true
try VersionReq.parse("^1.0").matches(v)            // false

// Versions sort by SemVer precedence, then build metadata:
["1.0.0", "1.0.0-alpha", "0.9.0"].compactMap(Version.init).sorted()
```

Requirement syntax and matching follow Cargo: a bare `1.2.3` means `^1.2.3`, and `||` is not supported.

## License

Apache 2.0 with LLVM exception. See [LICENSE](./LICENSE) and [NOTICE](./NOTICE).
